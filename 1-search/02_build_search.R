# 1-search/02_build_search.R
# Checks search terms for for typing and formatting mistakes,
# builds the PubMed and Scopus queries, and reports
# hit counts, per-element counts, and the recall check against known key papers.
# Nothing is downloaded beyond counts.
#
# Inputs  (repo, edit these):  data/search/single_search.csv, lmic_countries.csv (from 01),
#                              known_papers.csv
# Outputs (repo):              data/search/single_search_queries.txt — full query strings
# Outputs (Box search/):       single_search_counts_<date>.csv   — totals + per-element counts
#                              single_search_recall_<date>.csv   — known-paper recall check
# Log     (Box logs/):         02_build_search_<date>.txt
# Run:  Rscript 1-search/02_build_search.R   (counts do not need the institutional VPN)

source("0-config.R")
source("1-search/search_functions.R")

log_file <- log_path("02_build_search")
sink(log_file, split = TRUE)
cat("Single search: build and counts", format(Sys.time()), "\n\n")

st <- read_search_terms()
cat("Terms per concept:\n")
print(map_int(set_names(c("A", "B", "C", "D", "E")), \(x) length(concept_terms(st, x))))

# --- 1. Check -------------------------------------------------------------
probs <- validate_terms(st)
if (nrow(probs) > 0) {
  cat("\nTERM PROBLEMS:\n"); print(probs, n = Inf); sink(); stop("Fix term problems above.")
}
cat("\nTerm validation: OK\n")

# --- 2. Build queries --------------------------------------------------------
q_pm <- build_search(st, "pubmed")
q_sc <- build_search(st, "scopus")
writeLines(c(paste("# Built", format(Sys.time())), "", "## PubMed", q_pm, "", "## Scopus", q_sc),
           file.path(DATA_SEARCH, "single_search_queries.txt"))
cat("Query length: PubMed", nchar(q_pm), "chars | Scopus", nchar(q_sc), "chars\n\n")

# --- 3. Hit counts -----------------------------------------------------------
n_pm <- pubmed_count(q_pm)
n_sc <- scopus_count(q_sc)
cat("TOTAL HITS (before deduplication): PubMed", n_pm, "| Scopus", n_sc, "\n\n")

# Per element (A and each B row): records retrieved by that element's terms, and records that
# ONLY that element retrieves (total minus the search with that element removed). High
# "only_this" counts show which elements drive volume.
elems <- st$terms |> filter(concept %in% c("A", "B"))
all_ab <- c(concept_terms(st, "A"), concept_terms(st, "B"))
counts <- elems |>
  mutate(
    pubmed_n = map_int(terms, \(t) pubmed_count(build_search(st, "pubmed", split_terms(t)))),
    scopus_n = map_int(terms, \(t) scopus_count(build_search(st, "scopus", split_terms(t)))),
    pubmed_only_this = map_int(terms, \(t) n_pm - pubmed_count(build_search(st, "pubmed", setdiff(all_ab, split_terms(t))))),
    scopus_only_this = map_int(terms, \(t) n_sc - scopus_count(build_search(st, "scopus", setdiff(all_ab, split_terms(t)))))
  ) |>
  select(concept, element, pubmed_n, scopus_n, pubmed_only_this, scopus_only_this) |>
  bind_rows(tibble(concept = "ALL", element = "Full search", pubmed_n = n_pm, scopus_n = n_sc)) |>
  mutate(run_date = format(Sys.Date()))
write_csv(counts, file.path(DIR_SEARCH, paste0("single_search_counts_", format(Sys.Date()), ".csv")), na = "")
cat("PER-ELEMENT COUNTS (each element AND health AND (LMIC OR review))\n")
print(select(counts, -run_date), n = Inf, width = 200)

# --- 4. Recall check ---------------------------------------------------------
blank <- \(x) is.na(x) | !nzchar(x)
known <- read_csv(file.path(DATA_SEARCH, "known_papers.csv"), show_col_types = FALSE,
                  col_types = cols(.default = "c"))
recall <- known |>
  mutate(
    found_pubmed = map_lgl(pmid, \(id) if (blank(id)) NA else pubmed_count(paste0("(", q_pm, ") AND ", id, "[uid]")) > 0),
    found_scopus = map_lgl(doi,  \(d)  if (blank(d))  NA else scopus_count(paste0("(", q_sc, ') AND DOI("', d, '")')) > 0),
    found = coalesce(found_pubmed, FALSE) | coalesce(found_scopus, FALSE)
  ) |>
  select(short_cite, recall_test, found, found_pubmed, found_scopus, note)
write_csv(recall, file.path(DIR_SEARCH, paste0("single_search_recall_", format(Sys.Date()), ".csv")), na = "")
cat("\nRECALL CHECK\n")
print(select(recall, short_cite, recall_test, found, found_pubmed, found_scopus), n = Inf)
tested <- recall$recall_test == "TRUE"
cat("\nRetrieved:", sum(recall$found[tested]), "/", sum(tested), "testable key papers",
    "(plus", sum(recall$found[!tested]), "/", sum(!tested), "of those marked recall_test = FALSE)\n")

sink()
cat("\nSaved log:", log_file, "\n")
