# 1-search/05_deduplicate.R
# Combines the PubMed and Scopus records and removes duplicates.
#   Within Scopus: same DOI, or same normalized title + year + first author.
#   Across databases, in order: (1) PMID that Scopus stores for the record, (2) DOI,
#   (3) normalized title with publication years within 1 (titles < 30 characters are not
#   title-matched, so generic titles such as "Editorial" are left alone).
# A matched pair becomes one record: PubMed title/abstract/metadata preferred, Scopus used to
# fill gaps (e.g., missing abstract). Every record keeps its PMID and/or Scopus EID.
#
# Inputs (Box search/):  pubmed_records_<run>.rds, scopus_records_<run>.rds
# Outputs (Box search/): records_dedup_<run>.csv / .rds, search_log.csv (appended)
# Run:  Rscript 1-search/05_deduplicate.R            (uses the newest PubMed and Scopus files)
#       HH_RUN_ID=2026-10-07 Rscript 1-search/05_deduplicate.R

source("0-config.R")
source("1-search/search_functions.R")

newest <- \(prefix) {
  run <- Sys.getenv("HH_RUN_ID")
  f <- if (nzchar(run)) file.path(DIR_SEARCH, paste0(prefix, run, ".rds")) else
    tail(sort(list.files(DIR_SEARCH, paste0("^", prefix, ".*\\.rds$"), full.names = TRUE)), 1)
  if (!length(f) || !file.exists(f)) stop("No ", prefix, " file found in ", DIR_SEARCH)
  f
}
f_pm <- newest("pubmed_records_"); f_sc <- newest("scopus_records_")
RUN_ID <- str_extract(basename(f_sc), "\\d{4}-\\d{2}-\\d{2}")

log_file <- log_path("05_deduplicate")
sink(log_file, split = TRUE)
cat("Deduplication", format(Sys.time()), "\nPubMed:", basename(f_pm), "\nScopus:", basename(f_sc), "\n\n")

norm_doi   <- \(x) str_trim(str_to_lower(str_remove(x, "^(https?://(dx\\.)?doi\\.org/|doi:)")))
norm_title <- \(x) x |> str_remove_all("<[^>]+>") |> str_to_lower() |>
  str_replace_all("[^a-z0-9]+", " ") |> str_squish()

pm <- readRDS(f_pm) |>
  mutate(doi_n = norm_doi(doi), title_n = norm_title(title), year_n = as.integer(year))
sc <- readRDS(f_sc) |>
  mutate(doi_n = norm_doi(doi), title_n = norm_title(title), year_n = as.integer(year),
         fa_n = str_to_lower(str_extract(first_author, "^[^ ,]+")))

# --- 1. Within-Scopus duplicates ------------------------------------------------------
n_sc0 <- nrow(sc)
sc <- sc |>
  arrange(is.na(abstract)) |>                                   # keep the copy with an abstract
  distinct(eid, .keep_all = TRUE) |>
  filter(is.na(doi_n) | !duplicated(doi_n) ) |>
  filter(nchar(coalesce(title_n, "")) < 30 | !duplicated(paste(title_n, year_n, fa_n)))
cat("Scopus within-database duplicates removed:", n_sc0 - nrow(sc), "\n")

# --- 2. Match Scopus records to PubMed ------------------------------------------------
sc$pm_match <- NA_character_; sc$match_method <- NA_character_
set_match <- function(idx, pmids, method) {
  ok <- is.na(sc$pm_match[idx]) & !is.na(pmids)
  sc$pm_match[idx[ok]] <<- pmids[ok]; sc$match_method[idx[ok]] <<- method
}
# (1) PMID stored by Scopus
set_match(seq_len(nrow(sc)), ifelse(sc$pmid %in% pm$pmid, sc$pmid, NA), "pmid")
# (2) DOI
doi_lookup <- with(filter(pm, !is.na(doi_n)), setNames(pmid, doi_n))
set_match(seq_len(nrow(sc)), unname(doi_lookup[sc$doi_n]), "doi")
# (3) Title + year within 1
title_pm <- pm |> filter(nchar(coalesce(title_n, "")) >= 30) |> select(pmid, title_n, year_pm = year_n)
cand <- sc |> mutate(i = row_number()) |>
  filter(is.na(pm_match), nchar(coalesce(title_n, "")) >= 30) |>
  select(i, title_n, year_n) |>
  inner_join(title_pm, by = "title_n", relationship = "many-to-many") |>
  filter(is.na(year_n) | is.na(year_pm) | abs(year_n - year_pm) <= 1) |>
  distinct(i, .keep_all = TRUE)
set_match(cand$i, cand$pmid, "title+year")
# A PubMed record matched by more than one Scopus record: keep the first match only.
dup_pm <- !is.na(sc$pm_match) & duplicated(sc$pm_match)
sc$pm_match[dup_pm] <- NA; sc$match_method[dup_pm] <- NA
cat("Scopus records matched to PubMed:", sum(!is.na(sc$pm_match)), "\n")
print(count(filter(sc, !is.na(match_method)), match_method))

# --- 3. Combine ----------------------------------------------------------------------
both <- pm |>
  left_join(sc |> filter(!is.na(pm_match)) |>
              select(pm_match, eid, sc_abstract = abstract, sc_doi = doi, sc_keywords = keywords,
                     doc_type, match_method), by = c("pmid" = "pm_match")) |>
  transmute(pmid, eid, doi = coalesce(doi, sc_doi), title,
            abstract = coalesce(abstract, sc_abstract), journal, year, first_author,
            record_type, pub_type = coalesce(pub_types, doc_type), keywords = coalesce(keywords, sc_keywords),
            in_pubmed = TRUE, in_scopus = !is.na(eid),
            abstract_source = case_when(!is.na(abstract) ~ "pubmed", !is.na(sc_abstract) ~ "scopus", TRUE ~ NA_character_),
            match_method)
sc_only <- sc |> filter(is.na(pm_match)) |>
  transmute(pmid, eid, doi, title, abstract, journal, year, first_author,
            record_type = paste("Scopus:", coalesce(doc_type, "unknown")), pub_type = doc_type,
            keywords, in_pubmed = FALSE, in_scopus = TRUE,
            abstract_source = ifelse(is.na(abstract), NA, "scopus"), match_method = NA_character_)

recs <- bind_rows(both, sc_only) |> arrange(desc(year), title)

# Stable record IDs across search re-runs: a record keeps the ID it had in the previous
# deduplicated file (matched by PMID, then Scopus EID); new records get IDs after the highest
# previous ID. Keeps pilot samples and adjudications valid.
prev_f <- setdiff(sort(list.files(DIR_SEARCH, "^records_dedup_.*\\.rds$", full.names = TRUE)),
                  file.path(DIR_SEARCH, paste0("records_dedup_", RUN_ID, ".rds")))
if (length(prev_f)) {
  prev <- readRDS(tail(prev_f, 1))
  by_pmid <- with(filter(prev, !is.na(pmid)), setNames(record_id, pmid))
  by_eid  <- with(filter(prev, !is.na(eid)),  setNames(record_id, eid))
  recs$record_id <- coalesce(unname(by_pmid[recs$pmid]), unname(by_eid[recs$eid]))
  recs$record_id[duplicated(recs$record_id) & !is.na(recs$record_id)] <- NA
  n_new <- sum(is.na(recs$record_id)); start <- max(as.integer(sub("R", "", prev$record_id)))
  recs$record_id[is.na(recs$record_id)] <- sprintf("R%06d", start + seq_len(n_new))
  cat("IDs from", basename(tail(prev_f, 1)), ": kept", nrow(recs) - n_new, "| new", n_new,
      "| previous records not found now:", sum(!prev$record_id %in% recs$record_id), "\n")
} else {
  recs$record_id <- sprintf("R%06d", seq_len(nrow(recs)))
}
recs <- relocate(recs, record_id)

# --- 3b. Flag remaining versions of the same paper ---------------------------------------
# Preprints and their published versions (e.g., bioRxiv + journal) have different DOIs and can both
# be in PubMed. Records with the same normalized title (>= 30 characters) and years within 1 are
# treated as one paper: the kept version is a non-preprint, then one with an abstract, then one in
# both databases. Others get duplicate_of = kept record_id. Records are flagged, not removed, so
# record_ids stay stable for earlier pilot samples and adjudications.
is_preprint <- \(j) str_detect(coalesce(j, ""), regex("rxiv|preprint|research square|ssrn", ignore_case = TRUE))
grp <- recs |>
  mutate(t = norm_title(title), y = as.integer(year)) |>
  filter(nchar(coalesce(t, "")) >= 30) |>
  group_by(t) |> filter(n() > 1) |>
  arrange(is_preprint(journal), is.na(abstract), !(in_pubmed & in_scopus), record_id, .by_group = TRUE) |>
  mutate(keep_id = first(record_id), keep_y = first(y)) |>
  ungroup() |>
  filter(record_id != keep_id, is.na(y) | is.na(keep_y) | abs(y - keep_y) <= 1)
recs <- recs |> left_join(select(grp, record_id, duplicate_of = keep_id), by = "record_id")
cat("Other versions of the same paper flagged (duplicate_of):", sum(!is.na(recs$duplicate_of)), "\n")

# --- 4. Report ------------------------------------------------------------------------
cat("\nRecords:", nrow(recs), "| unique papers (excluding flagged versions):", sum(is.na(recs$duplicate_of)), "\n")
cat("  PubMed and Scopus:", sum(recs$in_pubmed & recs$in_scopus),
    "| PubMed only:", sum(recs$in_pubmed & !recs$in_scopus),
    "| Scopus only:", sum(!recs$in_pubmed & recs$in_scopus), "\n")
cat("  Without abstract:", sum(is.na(recs$abstract)), "(screened on title; flagged uncertain)\n")

out <- file.path(DIR_SEARCH, paste0("records_dedup_", RUN_ID))
write_csv(recs, paste0(out, ".csv"), na = "")
saveRDS(recs, paste0(out, ".rds"))
log_search("Combined (deduplicated)", paste(basename(f_pm), "+", basename(f_sc)), nrow(pm) + n_sc0, nrow(recs),
           notes = sprintf("both %d; PubMed only %d; Scopus only %d; no abstract %d",
                           sum(recs$in_pubmed & recs$in_scopus), sum(recs$in_pubmed & !recs$in_scopus),
                           sum(!recs$in_pubmed & recs$in_scopus), sum(is.na(recs$abstract))))
cat("Saved:", paste0(out, ".csv"), "\n")
sink()
