# 1-search/03_search_pubmed.R
# Runs the final PubMed search and downloads every record.
# PubMed returns at most 10,000 IDs per search, so the search is split by publication year
# (each year is the full query AND that year). Records are fetched in batches of 200.
#
# Resumable: raw batches already on disk are skipped, so re-running after an interruption
# continues where it stopped. Set HH_RUN_ID=<YYYY-MM-DD> to resume a run started on another day.
#
# Outputs (Box):
#   raw/pubmed_<run>/ids_<year>.txt, batch_<year>_<n>.xml.gz   — PMIDs and raw XML
#   search/pubmed_records_<run>.csv / .rds                      — one row per record
#   search/search_log.csv                                       — appended
# Run:  Rscript 1-search/03_search_pubmed.R

source("0-config.R")
source("1-search/search_functions.R")

RUN_ID <- Sys.getenv("HH_RUN_ID", format(Sys.Date()))
BATCH  <- 200
raw_dir <- file.path(DIR_RAW, paste0("pubmed_", RUN_ID))
dir.create(raw_dir, showWarnings = FALSE, recursive = TRUE)

log_file <- log_path("03_search_pubmed")
sink(log_file, split = TRUE)
cat("PubMed retrieval, run", RUN_ID, "started", format(Sys.time()), "\n\n")

st    <- read_search_terms()
query <- build_search(st, "pubmed")
writeLines(query, file.path(raw_dir, "query.txt"))
total <- pubmed_count(query)
cat("Total hits:", total, "\n")

# --- 1. PMIDs by publication year ----------------------------------------------
years <- seq(as.integer(format(DATE_MIN, "%Y")), as.integer(format(DATE_MAX, "%Y")))
ids_by_year <- map(set_names(years), \(y) {
  f <- file.path(raw_dir, paste0("ids_", y, ".txt"))
  if (file.exists(f)) return(readLines(f))
  q <- sprintf('(%s) AND ("%d/01/01"[dp] : "%d/12/31"[dp])', query, y, y)
  r <- pubmed_search_ids(q)
  if (r$count >= 10000) stop("Year ", y, " has ", r$count, " records; split it further.")
  if (length(r$ids) != r$count) stop("Year ", y, ": expected ", r$count, " IDs, got ", length(r$ids))
  writeLines(r$ids, f)
  r$ids
})
n_year <- map_int(ids_by_year, length)
print(tibble(year = years, n = n_year), n = Inf)
all_ids <- unique(unlist(ids_by_year))
cat("PMIDs from year searches:", sum(n_year), "| unique:", length(all_ids), "| total hits:", total, "\n")
if (abs(length(all_ids) - total) > 0)
  cat("NOTE: year-split IDs differ from the total by", length(all_ids) - total,
      "(records whose publication date spans years); all unique IDs are kept.\n")

# --- 2. Fetch records in batches ----------------------------------------------
batches <- split(all_ids, ceiling(seq_along(all_ids) / BATCH))
cat("\nFetching", length(batches), "batches of up to", BATCH, "...\n")
for (i in seq_along(batches)) {
  f <- file.path(raw_dir, sprintf("batch_%04d.xml.gz", i))
  if (file.exists(f)) next
  xml <- pubmed_efetch_xml(batches[[i]])
  con <- gzfile(f, "w"); writeLines(xml, con); close(con)
  if (i %% 25 == 0) cat("  batch", i, "of", length(batches), format(Sys.time(), "%H:%M:%S"), "\n")
}

# --- 3. Parse ------------------------------------------------------------------
files <- list.files(raw_dir, "^batch_.*\\.xml\\.gz$", full.names = TRUE)
recs <- map_dfr(files, \(f) parse_pubmed_xml(paste(readLines(gzfile(f)), collapse = "\n"))) |>
  distinct(pmid, .keep_all = TRUE) |>
  mutate(source = "pubmed")
missing <- setdiff(all_ids, recs$pmid)
cat("\nParsed records:", nrow(recs), "(book records:", sum(recs$record_type != "journal article"), ")",
    "| PMIDs not parsed:", length(missing), if (length(missing)) "(listed in raw/.../not_parsed.txt)" else "", "\n")
if (length(missing)) writeLines(missing, file.path(raw_dir, "not_parsed.txt"))
cat("Records with abstract:", sum(!is.na(recs$abstract)), "| with DOI:", sum(!is.na(recs$doi)), "\n")

out <- file.path(DIR_SEARCH, paste0("pubmed_records_", RUN_ID))
write_csv(recs, paste0(out, ".csv"), na = "")
saveRDS(recs, paste0(out, ".rds"))
log_search("PubMed", file.path("raw", basename(raw_dir), "query.txt"), total, nrow(recs),
           notes = paste("split by publication year;", length(missing), "PMIDs not parsed"))
cat("Saved:", paste0(out, ".csv"), "\nFinished", format(Sys.time()), "\n")
sink()
