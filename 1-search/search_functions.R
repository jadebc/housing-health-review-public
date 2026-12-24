# 1-search/search_functions.R
# Helpers for building and counting the single PubMed / Scopus search.
# Sourced by 02_build_search.R, 03_search_pubmed.R, 04_search_scopus.R (after 0-config.R).
#
# Search structure (terms in data/search/single_search.csv):
#   (A housing OR B building elements/features) AND C health AND (D LMIC OR E review designs)
#   + publication date DATE_MIN–DATE_MAX + English
# D also includes the names of all World Bank LMICs (data/search/lmic_countries.csv).
#
# Both databases are called by POST through httr2: the queries are thousands of characters
# long, which is too long for GET requests.

# Retry on rate limits and transient server errors (PubMed returns 502s under load).
retry_transient <- function(req) {
  req_retry(req, max_tries = 5, backoff = \(i) 2^i,
            is_transient = \(resp) resp_status(resp) %in% c(429, 500, 502, 503, 504))
}

split_terms <- function(x) {
  t <- str_trim(str_split(x, ";", simplify = FALSE)[[1]])
  t[nzchar(t)]
}

read_search_terms <- function(dir = DATA_SEARCH) {
  rd <- \(f) read_csv(file.path(dir, f), show_col_types = FALSE, col_types = cols(.default = "c"))
  list(terms = rd("single_search.csv"), lmic = rd("lmic_countries.csv"))
}

# All terms for one concept (A–E). Concept D gets the country names appended.
concept_terms <- function(st, concept) {
  t <- unlist(map(st$terms$terms[st$terms$concept == concept], split_terms))
  if (concept == "D") t <- c(t, unlist(map(st$lmic$search_names, split_terms)))
  unique(t)
}

# --- Formatting ------------------------------------------------------------
fmt_pubmed <- function(terms) {
  paste0("(", paste0('"', terms, '"[tiab]', collapse = " OR "), ")")
}
fmt_scopus <- function(terms) {
  paste0("TITLE-ABS-KEY(", paste0('"', terms, '"', collapse = " OR "), ")")
}

limits_pubmed <- function() {
  sprintf(' AND ("%s"[dp] : "%s"[dp]) AND english[la]',
          format(DATE_MIN, "%Y/%m/%d"), format(DATE_MAX, "%Y/%m/%d"))
}
# Scopus filters by year only; records after DATE_MAX are dropped by cover date at retrieval.
limits_scopus <- function() {
  sprintf(" AND PUBYEAR > %d AND PUBYEAR < %d AND LANGUAGE(english)",
          as.integer(format(DATE_MIN, "%Y")) - 1, as.integer(format(DATE_MAX, "%Y")) + 1)
}

# Build the full query. `housing_terms` / `health_terms` replace the (A OR B) / C terms, for
# diagnostic counts.
build_search <- function(st, db = c("pubmed", "scopus"),
                         housing_terms = c(concept_terms(st, "A"), concept_terms(st, "B")),
                         health_terms  = concept_terms(st, "C")) {
  db  <- match.arg(db)
  fmt <- if (db == "pubmed") fmt_pubmed else fmt_scopus
  q <- paste(
    fmt(housing_terms),
    fmt(health_terms),
    fmt(c(concept_terms(st, "D"), concept_terms(st, "E"))),
    sep = " AND "
  )
  paste0(q, if (db == "pubmed") limits_pubmed() else limits_scopus())
}

# --- Validation ------------------------------------------------------------
# Returns a tibble of problems (empty = OK).
validate_terms <- function(st) {
  all_terms <- unlist(map(st$terms$terms, split_terms))
  probs <- list()
  add <- function(type, term, msg = "") probs[[length(probs) + 1]] <<- tibble(type, term, msg)
  for (t in unique(all_terms)) {
    if (str_detect(t, "\\*.")) add("wildcard not at end", t)
    if (str_detect(t, "\\*$") && nchar(str_extract(t, "[^ ]+(?=\\*$)")) < 4)
      add("wildcard stem < 4 chars", t, "PubMed ignores short-stem truncation")
    if (str_detect(t, '"')) add("term contains quote", t)
  }
  for (d in unique(all_terms[duplicated(str_to_lower(all_terms))])) add("duplicate term", d)
  bind_rows(probs)
}

# --- Counting --------------------------------------------------------------
# PubMed hit count by POST. PubMed sometimes returns a transient backend error inside a 200
# response; retry those.
pubmed_count <- function(query, tries = 4) {
  for (i in seq_len(tries)) {
    res <- request("https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi") |>
      req_body_form(db = "pubmed", term = query, retmax = 0, retmode = "json",
                    api_key = Sys.getenv("ENTREZ_KEY")) |>
      retry_transient() |>
      req_throttle(rate = 8) |>
      req_perform() |>
      resp_body_json()
    err <- res$esearchresult$ERROR
    if (is.null(err)) return(as.integer(res$esearchresult$count))
    if (i < tries) Sys.sleep(2 * i)
  }
  stop("PubMed error: ", err)
}

# Scopus Search API by POST. view = "COMPLETE" returns abstracts but needs an institutional network or VPN.
scopus_post <- function(query, count = 1, view = "STANDARD", cursor = NULL) {
  req <- request("https://api.elsevier.com/content/search/scopus") |>
    req_headers(`X-ELS-APIKey` = Sys.getenv("Elsevier_API"), Accept = "application/json") |>
    req_body_form(query = query, count = count, view = view, cursor = cursor) |>
    retry_transient() |>
    req_throttle(rate = 5)
  resp_body_json(req_perform(req))$`search-results`
}

scopus_count <- function(query) {
  as.integer(scopus_post(query)$`opensearch:totalResults`)
}

# --- Retrieval -------------------------------------------------------------
# All PMIDs for a query. PubMed returns at most 10,000 IDs per search, so callers split
# large searches (e.g., by publication year) and check that the count is below 10,000.
pubmed_search_ids <- function(query, retmax = 10000) {
  res <- request("https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi") |>
    req_body_form(db = "pubmed", term = query, retmax = retmax, retmode = "json",
                  api_key = Sys.getenv("ENTREZ_KEY")) |>
    retry_transient() |> req_throttle(rate = 8) |> req_perform() |> resp_body_json()
  if (!is.null(res$esearchresult$ERROR)) stop("PubMed error: ", res$esearchresult$ERROR)
  list(count = as.integer(res$esearchresult$count), ids = unlist(res$esearchresult$idlist))
}

# PubMed XML (as a string) for a batch of PMIDs.
pubmed_efetch_xml <- function(pmids) {
  request("https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi") |>
    req_body_form(db = "pubmed", id = paste(pmids, collapse = ","), retmode = "xml",
                  api_key = Sys.getenv("ENTREZ_KEY")) |>
    retry_transient() |> req_throttle(rate = 8) |> req_perform() |> resp_body_string()
}

# Parse PubMed XML into one row per record (journal articles and Bookshelf book records).
parse_pubmed_xml <- function(xml_string) {
  x   <- read_xml(xml_string)
  one <- \(a, path) { n <- xml_find_first(a, path); if (inherits(n, "xml_missing")) NA_character_ else str_squish(xml_text(n)) }
  all <- \(a, path, sep = "; ") { v <- str_squish(xml_text(xml_find_all(a, path))); if (length(v)) paste(v, collapse = sep) else NA_character_ }
  abstract <- \(a) {
    parts <- xml_find_all(a, ".//Abstract/AbstractText")
    if (!length(parts)) return(NA_character_)
    lab <- xml_attr(parts, "Label")
    txt <- str_squish(xml_text(parts))
    paste(ifelse(is.na(lab), txt, paste0(lab, ": ", txt)), collapse = " ")
  }
  arts <- xml_find_all(x, "//PubmedArticle")
  articles <- tibble(
    pmid      = map_chr(arts, \(a) one(a, ".//MedlineCitation/PMID")),
    doi       = map_chr(arts, \(a) coalesce(one(a, ".//PubmedData/ArticleIdList/ArticleId[@IdType='doi']"),
                                             one(a, ".//Article/ELocationID[@EIdType='doi']"))),
    title     = map_chr(arts, \(a) one(a, ".//Article/ArticleTitle")),
    abstract  = map_chr(arts, abstract),
    journal   = map_chr(arts, \(a) one(a, ".//Article/Journal/Title")),
    year      = map_chr(arts, \(a) coalesce(one(a, ".//Article/Journal/JournalIssue/PubDate/Year"),
                                             str_extract(one(a, ".//Article/Journal/JournalIssue/PubDate/MedlineDate"), "\\d{4}"))),
    first_author = map_chr(arts, \(a) one(a, ".//AuthorList/Author[1]/LastName")),
    pub_types = map_chr(arts, \(a) all(a, ".//PublicationTypeList/PublicationType")),
    keywords  = map_chr(arts, \(a) all(a, ".//KeywordList/Keyword")),
    language  = map_chr(arts, \(a) all(a, ".//Article/Language")),
    record_type = rep("journal article", length(arts))
  )
  books <- xml_find_all(x, "//PubmedBookArticle")
  book_rows <- tibble(
    pmid      = map_chr(books, \(a) one(a, ".//BookDocument/PMID")),
    doi       = map_chr(books, \(a) one(a, ".//PubmedBookData/ArticleIdList/ArticleId[@IdType='doi']")),
    title     = map_chr(books, \(a) coalesce(one(a, ".//BookDocument/ArticleTitle"), one(a, ".//BookDocument/Book/BookTitle"))),
    abstract  = map_chr(books, abstract),
    journal   = map_chr(books, \(a) coalesce(one(a, ".//BookDocument/Book/BookTitle"), one(a, ".//Book/Publisher/PublisherName"))),
    year      = map_chr(books, \(a) one(a, ".//BookDocument/Book/PubDate/Year")),
    first_author = map_chr(books, \(a) coalesce(one(a, ".//BookDocument/AuthorList/Author[1]/LastName"),
                                                 one(a, ".//BookDocument/AuthorList/Author[1]/CollectiveName"))),
    pub_types = map_chr(books, \(a) coalesce(all(a, ".//PublicationType"), "Book")),
    keywords  = map_chr(books, \(a) all(a, ".//KeywordList/Keyword")),
    language  = map_chr(books, \(a) all(a, ".//BookDocument/Language")),
    record_type = rep("book (NCBI Bookshelf)", length(books))
  )
  bind_rows(articles, book_rows)
}

# Parse one page of Scopus Search API entries (COMPLETE view) into one row per record.
parse_scopus_entries <- function(entries) {
  g <- \(e, f) { v <- e[[f]]; if (is.null(v) || length(v) == 0) NA_character_ else as.character(v[[1]]) }
  map_dfr(entries, \(e) tibble(
    eid          = g(e, "eid"),
    pmid         = g(e, "pubmed-id"),
    doi          = g(e, "prism:doi"),
    title        = g(e, "dc:title"),
    abstract     = g(e, "dc:description"),
    journal      = g(e, "prism:publicationName"),
    cover_date   = g(e, "prism:coverDate"),
    first_author = g(e, "dc:creator"),
    doc_type     = g(e, "subtypeDescription"),
    keywords     = g(e, "authkeywords")
  ))
}

# Append one row to the search log (Box search/search_log.csv).
log_search <- function(database, query_file, hits, retrieved, notes = "") {
  f <- file.path(DIR_SEARCH, "search_log.csv")
  row <- tibble(run_datetime = format(Sys.time()), database, query_file, hits, retrieved,
                date_limits = paste(DATE_MIN, "to", DATE_MAX), language = "English",
                run_by = paste0(Sys.getenv("USER"), " (R ", getRversion(), ")"), notes)
  write_csv(row, f, append = file.exists(f), na = "")
}
