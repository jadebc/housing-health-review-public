# 1-search/04_search_scopus.R
# Runs the final Scopus search and downloads every record, with abstracts.
# **Run on an institutional network or VPN**: abstracts (COMPLETE view) need an institutional
# entitlement. The script stops early if abstracts are not being returned.
#
# Split by publication year (full query AND PUBYEAR = year); within a year, cursor paging at 25
# records per request (the COMPLETE-view maximum). A year is saved only when complete, so
# re-running skips finished years. Set HH_RUN_ID=<YYYY-MM-DD> to resume a run from another day.
# Scopus filters by year only: records with a cover date after DATE_MAX are dropped at parsing.
#
# Faster: download year ranges in parallel, then run once more with no range to parse:
#   HH_YEARS=2006:2013 Rscript 1-search/04_search_scopus.R &
#   HH_YEARS=2014:2020 Rscript 1-search/04_search_scopus.R &
#   HH_YEARS=2021:2026 Rscript 1-search/04_search_scopus.R &
#   Rscript 1-search/04_search_scopus.R          # after all finish: skips downloaded years, parses all
#
# Outputs (Box):
#   raw/scopus_<run>/query.txt, year_<year>.json.gz          — raw API pages per year
#   search/scopus_records_<run>.csv / .rds                    — one row per record
#   search/search_log.csv                                     — appended
# Run:  Rscript 1-search/04_search_scopus.R

source("0-config.R")
source("1-search/search_functions.R")

RUN_ID  <- Sys.getenv("HH_RUN_ID", format(Sys.Date()))
raw_dir <- file.path(DIR_RAW, paste0("scopus_", RUN_ID))
dir.create(raw_dir, showWarnings = FALSE, recursive = TRUE)

YEARS_ARG <- Sys.getenv("HH_YEARS")   # e.g. "2006:2013": download only these years, no parsing
log_file <- log_path(paste0("04_search_scopus", if (nzchar(YEARS_ARG)) paste0("_", sub(":", "-", YEARS_ARG))))
sink(log_file, split = TRUE)
cat("Scopus retrieval, run", RUN_ID, "started", format(Sys.time()), "\n\n")

st    <- read_search_terms()
query <- build_search(st, "scopus")
writeLines(query, file.path(raw_dir, "query.txt"))
total <- scopus_count(query)
cat("Total hits:", total, "\n")

# One page, returned as parsed JSON (list).
scopus_page <- function(q, cursor) {
  request("https://api.elsevier.com/content/search/scopus") |>
    req_headers(`X-ELS-APIKey` = Sys.getenv("Elsevier_API"), Accept = "application/json") |>
    req_body_form(query = q, count = 25, view = "COMPLETE", cursor = cursor) |>
    retry_transient() |> req_throttle(rate = 5) |> req_perform() |>
    resp_body_string() |> fromJSON(simplifyVector = FALSE)
}

# --- 0. Check abstracts are returned (VPN) --------------------------------------
probe <- scopus_page(query, "*")$`search-results`$entry
if (!any(map_lgl(probe, \(e) !is.null(e[["dc:description"]])))) {
  sink(); stop("Scopus is not returning abstracts. Connect to the institutional VPN and re-run.")
}

# --- 1. Download by year ----------------------------------------------------------
years <- seq(as.integer(format(DATE_MIN, "%Y")), as.integer(format(DATE_MAX, "%Y")))
if (nzchar(YEARS_ARG)) years <- intersect(years, eval(parse(text = YEARS_ARG)))
for (y in years) {
  f <- file.path(raw_dir, paste0("year_", y, ".json.gz"))
  if (file.exists(f)) next
  q <- paste0(query, " AND PUBYEAR = ", y)
  cursor <- "*"; pages <- list(); n_exp <- NA
  repeat {
    res <- scopus_page(q, cursor)$`search-results`
    if (is.na(n_exp)) n_exp <- as.integer(res$`opensearch:totalResults`)
    ent <- res$entry
    if (n_exp == 0 || length(ent) == 0 || !is.null(ent[[1]]$error)) break
    pages[[length(pages) + 1]] <- ent
    nxt <- res$cursor$`@next`
    if (is.null(nxt) || nxt == cursor || sum(lengths(pages)) >= n_exp) break
    cursor <- nxt
  }
  n_got <- sum(lengths(pages))
  if (n_got < n_exp) { sink(); stop("Year ", y, ": expected ", n_exp, " records, got ", n_got, ". Re-run to retry this year.") }
  con <- gzfile(f, "w"); writeLines(toJSON(unlist(pages, recursive = FALSE), auto_unbox = TRUE), con); close(con)
  cat(sprintf("  %d: %5d records  %s\n", y, n_got, format(Sys.time(), "%H:%M:%S")))
}

if (nzchar(YEARS_ARG)) { cat("Years", YEARS_ARG, "downloaded.", format(Sys.time()), "\n"); sink(); quit(save = "no") }
all_years <- seq(as.integer(format(DATE_MIN, "%Y")), as.integer(format(DATE_MAX, "%Y")))
todo <- all_years[!file.exists(file.path(raw_dir, paste0("year_", all_years, ".json.gz")))]
if (length(todo)) { sink(); stop("Years not yet downloaded: ", paste(todo, collapse = ", ")) }

# --- 2. Parse ----------------------------------------------------------------------
files <- list.files(raw_dir, "^year_.*\\.json\\.gz$", full.names = TRUE)
recs <- map_dfr(files, \(f) parse_scopus_entries(fromJSON(paste(readLines(gzfile(f)), collapse = ""), simplifyVector = FALSE))) |>
  distinct(eid, .keep_all = TRUE) |>
  mutate(year = substr(cover_date, 1, 4), source = "scopus")
n_all <- nrow(recs)
recs  <- filter(recs, is.na(cover_date) | as.Date(cover_date) <= DATE_MAX)
cat("\nParsed records:", n_all, "| dropped (cover date after", format(DATE_MAX), "):", n_all - nrow(recs),
    "| kept:", nrow(recs), "\n")
cat("Records with abstract:", sum(!is.na(recs$abstract)), "| with DOI:", sum(!is.na(recs$doi)),
    "| with PMID:", sum(!is.na(recs$pmid)), "\n")

out <- file.path(DIR_SEARCH, paste0("scopus_records_", RUN_ID))
write_csv(recs, paste0(out, ".csv"), na = "")
saveRDS(recs, paste0(out, ".rds"))
log_search("Scopus", file.path("raw", basename(raw_dir), "query.txt"), total, nrow(recs),
           notes = paste("split by PUBYEAR;", n_all - nrow(recs), "records after", format(DATE_MAX), "dropped"))
cat("Saved:", paste0(out, ".csv"), "\nFinished", format(Sys.time()), "\n")
sink()
