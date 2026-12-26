# 2-screening-ranking/rank_functions.R
# Ranking of screened records within each table row, and the per-row candidate workbook.
# Source after 0-config.R and 2-screening-ranking/screen_functions.R.
#
# For each (record, row) pair the AI rates directness (1-5, prompts/main/rank.md) and writes a
# one-sentence summary for that row. Candidates are ordered by:
#   1. directness (5 first)
#   2. evidence tier (1 SR/MA, 2 trial/quasi-experimental, 3 observational, 4 exposure/other)
#   3. setting (LMIC or review before unclear)
#   4. publication year (newer first)
# Top N per row go to the authors; records screened "uncertain" form a backup pool, used only
# when a row has too few candidates. Citation counts are not used.

RANK_PROMPT  <- "prompts/main/rank.md"
RANK_VERSION <- "v1"                     # label saved with the ratings; only one version was used
TOP_N        <- 10

rank_type <- type_object(
  directness = type_enum(c("1", "2", "3", "4", "5")),
  summary    = type_string("One sentence: what the record shows for this table row.")
)

# One row per (record_id, row_id) pair for the requested rows.
candidate_pairs <- function(screened, rows_wanted, recs = NULL) {
  if (!is.null(recs) && "duplicate_of" %in% names(recs))     # drop other versions of the same paper
    screened <- filter(screened, record_id %in% recs$record_id[is.na(recs$duplicate_of)])
  screened |>
    filter(decision %in% c("include", "uncertain")) |>
    mutate(row_id = str_split(table_rows, ";\\s*")) |>
    unnest(row_id) |>
    filter(row_id %in% rows_wanted) |>
    distinct(record_id, row_id, .keep_all = TRUE)
}

score_pairs <- function(pairs, recs) {
  sp <- read_file(RANK_PROMPT)
  d  <- pairs |> left_join(select(recs, record_id, title, abstract, keywords, journal, year, pub_type, record_type),
                           by = "record_id")
  prompts <- map(seq_len(nrow(d)), \(i) paste0("Table row: ", row_label(d$row_id[i]), "\n\n", record_text(d[i, ])))
  res <- run_structured(sp, prompts, rank_type)
  bind_cols(select(pairs, record_id, row_id), flatten_results(res)) |>
    mutate(directness = as.integer(directness), rank_prompt = RANK_VERSION)
}

order_candidates <- function(scored, screened, recs) {
  if ("duplicate_of" %in% names(recs))                       # drop other versions of the same paper
    scored <- filter(scored, record_id %in% recs$record_id[is.na(recs$duplicate_of)])
  scored |>
    select(record_id, row_id, directness, summary) |>
    left_join(select(screened, record_id, decision, evidence_tier, setting, countries, materials_features,
                     housing_role, rationale), by = "record_id") |>
    left_join(select(recs, record_id, title, abstract, journal, year, doi, pmid), by = "record_id") |>
    mutate(tier_n = suppressWarnings(as.integer(evidence_tier)),
           setting_ok = setting %in% c("lmic", "review"),
           pool = ifelse(decision == "include", "candidate", "backup (uncertain)")) |>
    arrange(row_id, pool, desc(directness), coalesce(tier_n, 9L), desc(setting_ok), desc(as.integer(year))) |>
    group_by(row_id, pool) |> mutate(rank = row_number()) |> ungroup()
}

# Every included/uncertain paper with all tags, per-row directness and summaries (filterable).
# table_rows comes from the ranked pairs (plus screening tags that are not table rows, e.g. OTHER),
# so rows re-scored after a relabel (2-screening-ranking/main/03_rerank_revised_rows.R) are reflected. Writes .csv and .xlsx.
write_included_papers <- function(ranked, screened, recs, dir, run_id) {
  suppressMessages(library(openxlsx))
  per_paper <- ranked |>
    group_by(record_id) |>
    summarise(ranked_rows     = list(row_id),
              rows_directness = paste0(row_id, ":", directness, collapse = "; "),
              row_summaries   = paste0("[", row_id, "] ", summary, collapse = " | "), .groups = "drop")
  inc <- screened |>
    filter(decision %in% c("include", "uncertain"), record_id %in% recs$record_id[is.na(recs$duplicate_of)]) |>
    left_join(select(recs, record_id, title, abstract, journal, year, doi, pmid), by = "record_id") |>
    left_join(per_paper, by = "record_id") |>
    mutate(table_rows = map2_chr(table_rows, ranked_rows, \(tags, rk) {
             other <- setdiff(str_split(coalesce(tags, ""), ";\\s*")[[1]], c(rows_tbl$row_id, ""))
             out <- c(intersect(rows_tbl$row_id, rk %||% character(0)), other)
             if (length(out)) paste(out, collapse = "; ") else NA_character_
           }),
           table1_materials = str_detect(coalesce(table_rows, ""), "(^|; )T1_"),
           supp1_features   = str_detect(coalesce(table_rows, ""), "ST1_"),
           supp2_design     = str_detect(coalesce(table_rows, ""), "ST2_"),
           link = ifelse(!is.na(doi), paste0("https://doi.org/", doi), ifelse(!is.na(pmid), paste0("https://pubmed.ncbi.nlm.nih.gov/", pmid), ""))) |>
    transmute(record_id, decision, title, year, journal, table1_materials, supp1_features, supp2_design,
              table_rows, rows_directness, materials_features, housing_role, evidence_tier, setting, countries,
              record_type, row_summaries, screening_rationale = rationale, link, abstract) |>
    arrange(desc(decision == "include"), desc(year))
  f_inc <- file.path(dir, paste0("included_papers_", run_id))
  write_csv(inc, paste0(f_inc, ".csv"), na = "")
  wb <- createWorkbook(); addWorksheet(wb, "included papers")
  writeData(wb, "included papers", inc, withFilter = TRUE, headerStyle = createStyle(textDecoration = "bold", fgFill = "#D9E2F3"))
  setColWidths(wb, "included papers", seq_along(inc), c(10, 9, 50, 6, 20, 9, 9, 9, 20, 20, 30, 10, 6, 8, 15, 12, 60, 40, 25, 60))
  freezePane(wb, "included papers", firstActiveRow = 2, firstActiveCol = 4)
  saveWorkbook(wb, paste0(f_inc, ".xlsx"), overwrite = TRUE)
  cat("Included papers:", nrow(inc), "| file:", paste0(f_inc, ".xlsx"), "\n")
  invisible(inc)
}

# One workbook per table (T1 materials, ST1 features by pathway, ST2 design), so authors are not
# scrolling through 61 tabs. Returns the file paths written.
write_row_workbooks_by_table <- function(ranked, dir, run_id) {
  tabs <- c(T1 = "Table1_materials", ST1 = "SuppTable1_features", ST2 = "SuppTable2_design")
  out <- character(0)
  for (tb in names(tabs)) {
    r <- filter(ranked, row_id %in% rows_tbl$row_id[rows_tbl$table == tb]) |> arrange(row_id)
    if (!nrow(r)) next
    f <- file.path(dir, paste0("row_candidates_", tabs[[tb]], "_", run_id, ".xlsx"))
    write_row_workbook(r, f)
    out <- c(out, f)
  }
  out
}

# Workbook: one tab per row. Top N candidates, then the backup pool (shown in full only when the
# row has fewer than N candidates with directness >= 3).
write_row_workbook <- function(ranked, file) {
  suppressMessages(library(openxlsx))
  wb <- createWorkbook()
  hs <- createStyle(textDecoration = "bold", fgFill = "#D9E2F3", wrapText = TRUE)
  overview <- ranked |> group_by(row_id) |>
    summarise(row = row_label(first(row_id)),
              candidates = sum(pool == "candidate"),
              candidates_directness_3plus = sum(pool == "candidate" & directness >= 3),
              backup_uncertain = sum(pool != "candidate"),
              shown = min(TOP_N, candidates) + ifelse(candidates_directness_3plus < TOP_N, backup_uncertain, 0L))
  addWorksheet(wb, "overview"); writeData(wb, "overview", overview, headerStyle = hs)
  setColWidths(wb, "overview", 1:6, c(10, 60, 12, 16, 14, 8))
  for (rid in sort(unique(ranked$row_id))) {
    r  <- filter(ranked, row_id == rid)
    n3 <- sum(r$pool == "candidate" & r$directness >= 3)
    show <- bind_rows(filter(r, pool == "candidate", rank <= TOP_N),
                      if (n3 < TOP_N) filter(r, pool != "candidate"))
    sheet <- show |>
      transmute(pool, rank, select = "", author_notes = "", directness, evidence_tier, setting, year,
                title, summary_for_row = summary, countries, journal,
                link = ifelse(!is.na(doi), paste0("https://doi.org/", doi),
                              ifelse(!is.na(pmid), paste0("https://pubmed.ncbi.nlm.nih.gov/", pmid), "")),
                screening_rationale = rationale, abstract, record_id)
    nm <- substr(paste(rid, str_replace_all(rows_tbl$row_label[rows_tbl$row_id == rid], "[^A-Za-z ]", "")), 1, 31)
    addWorksheet(wb, nm)
    writeData(wb, nm, paste0(rid, ": ", row_label(rid)), startRow = 1)
    writeData(wb, nm, sheet, startRow = 2, headerStyle = hs)
    setColWidths(wb, nm, seq_along(sheet), c(12, 5, 8, 25, 9, 8, 8, 6, 45, 55, 14, 20, 30, 45, 80, 10))
    if (nrow(sheet)) {
      addStyle(wb, nm, createStyle(wrapText = TRUE, valign = "top"), rows = 3:(nrow(sheet) + 2), cols = seq_along(sheet), gridExpand = TRUE)
      dataValidation(wb, nm, cols = 3, rows = 3:(nrow(sheet) + 2), type = "list", value = '"yes,maybe,no"')
    }
    freezePane(wb, nm, firstActiveRow = 3, firstActiveCol = 3)
  }
  saveWorkbook(wb, file, overwrite = TRUE)
}
