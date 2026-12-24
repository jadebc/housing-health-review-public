# 2-screening-ranking/main/02_rank.R
# Main run: a generative AI model (large language model, LLM) rates how directly each retained paper
# addresses each of the 61 table rows; the papers are then ordered within rows for the authors.
#
# Steps, and where generative AI is used:
#   1. Rate each (paper, row) pair                        GENERATIVE AI
#   2. Order papers within rows; candidate workbooks      no AI (fixed rules in rank_functions.R)
#   3. File of all included and uncertain papers          no AI
#   The authors, not the AI, chose which papers to read and cite.
#
# How the AI is used in step 1:
#   Model:   Claude Sonnet 5.5 (MODEL_SCREEN in 0-config.R) at low effort, called through the
#            Anthropic API with the ellmer package. Each (paper, row) pair is a separate request.
#   Given:   the ranking prompt (prompts/main/rank_v1.md), the row's label, and the paper's title,
#            abstract, keywords, journal, year, and publication type. No full text.
#   Returns: a directness rating from 1 (does not address the row) to 5 (the row's material or
#            feature is the main subject), and a one-sentence summary for that row.
#   Output can differ between runs.
#
# Every (paper, row) pair for papers screened "include" or "uncertain" is scored for directness
# (prompts/main/rank_v1.md) with the Batch API, in chunks whose state is saved in Box (resumable:
# re-run to check status and collect). Uncertain papers are shown only as backup for sparse rows.
#
# Outputs (Box screening/):
#   rank/batch_<k>.json, rank/chunk_<k>.rds        batch state and scored pairs
#   rank/scored_pairs_<run>.rds                    all scored (paper, row) pairs
#   row_candidates_<run>.xlsx                      overview + one tab per row: top 10 (+ backup)
#   included_papers_<run>.xlsx / .csv              every included/uncertain paper with all tags
#                                                  (tables, rows, materials/features, tier, setting,
#                                                  countries, per-row directness and summaries)
# Log (Box logs/): main_02_rank_<date>.txt
# Run:  Rscript 2-screening-ranking/main/02_rank.R      (after 01_screen.R has completed)

source("0-config.R")
source("2-screening-ranking/screen_functions.R")
source("2-screening-ranking/rank_functions.R")
suppressMessages(library(openxlsx))

CHUNK <- 10000
BATCH_DISCOUNT <- 0.5
DIR_RANK <- file.path(DIR_SCREEN, "rank"); dir.create(DIR_RANK, showWarnings = FALSE, recursive = TRUE)

log_file <- log_path("main_02_rank")
sink(log_file, split = TRUE, append = TRUE)
cat("\n=== Ranking | rank prompt", RANK_VERSION, "|", format(Sys.time()), "\n")

f_scr <- tail(sort(list.files(file.path(DIR_SCREEN, "full"), "^screening_full_.*\\.rds$", full.names = TRUE)), 1)
if (!length(f_scr)) { sink(); stop("Full screening not complete: run 2-screening-ranking/main/01_screen.R first.") }
RUN_ID   <- str_extract(basename(f_scr), "\\d{4}-\\d{2}-\\d{2}")
screened <- readRDS(f_scr)
recs     <- readRDS(file.path(DIR_SEARCH, paste0("records_dedup_", RUN_ID, ".rds")))

pairs <- candidate_pairs(screened, rows_tbl$row_id, recs) |> arrange(row_id, record_id)
cat("Pairs to score:", nrow(pairs), "(", n_distinct(pairs$record_id), "papers x rows )\n")

# --- 1. Score pairs (GENERATIVE AI: Claude, Batch API) ------------------------------------------
sp <- read_file(file.path("prompts/main", paste0("rank_", RANK_VERSION, ".md")))
d  <- pairs |> left_join(select(recs, record_id, title, abstract, keywords, journal, year, pub_type, record_type), by = "record_id")
chunks <- split(seq_len(nrow(d)), ceiling(seq_len(nrow(d)) / CHUNK))
status <- character(length(chunks))
for (k in seq_along(chunks)) {
  f_out <- file.path(DIR_RANK, sprintf("chunk_%02d.rds", k))
  if (file.exists(f_out)) { status[k] <- "collected"; next }
  idx <- chunks[[k]]
  prompts <- map(idx, \(i) paste0("Table row: ", row_label(d$row_id[i]), "\n\n", record_text(d[i, ])))
  res <- batch_chat_structured(new_chat(sp), prompts, path = file.path(DIR_RANK, sprintf("batch_%02d.json", k)),
                               type = rank_type, wait = FALSE, include_tokens = TRUE)
  if (is.null(res)) { status[k] <- "processing"; next }
  saveRDS(bind_cols(select(d[idx, ], record_id, row_id), flatten_results(res)) |>
            mutate(directness = as.integer(directness), rank_prompt = RANK_VERSION, chunk = k), f_out)
  status[k] <- "collected"
}
print(table(status))
if (!all(status == "collected")) { cat("Ranking batches still processing; re-run later.\n"); sink(); quit(save = "no") }

f_scored <- file.path(DIR_RANK, paste0("scored_pairs_", RUN_ID, ".rds"))
if (file.exists(f_scored)) {                     # keep later re-scores (2-screening-ranking/main/03_rerank_revised_rows.R)
  cat("Using saved", basename(f_scored), "\n")
  scored <- readRDS(f_scored)
} else {
  scored <- bind_rows(map(list.files(DIR_RANK, "^chunk_\\d+\\.rds$", full.names = TRUE), readRDS))
  failed <- which(is.na(scored$directness))
  if (length(failed)) {
    cat("Re-scoring", length(failed), "pairs with no valid answer (standard API)\n")
    redo <- score_pairs(select(scored[failed, ], record_id, row_id), recs) |> mutate(chunk = 0L)
    scored <- bind_rows(scored[-failed, ], redo)
  }
  saveRDS(scored, f_scored)
  cat(sprintf("Ranking cost: $%.2f\n", token_cost(filter(scored, chunk > 0)) * BATCH_DISCOUNT + token_cost(filter(scored, chunk == 0))))
}

# --- 2. Order papers and write per-row candidate workbooks (no AI) -------------------------------
ranked <- order_candidates(scored, screened, recs)
f_rows <- file.path(DIR_SCREEN, paste0("row_candidates_", RUN_ID, ".xlsx"))
write_row_workbook(ranked, f_rows)                                   # all 61 rows in one file
cat("Row workbook (all rows):", f_rows, "\n")
cat("Per-table workbooks:\n"); cat(paste0("  ", write_row_workbooks_by_table(ranked, DIR_SCREEN, RUN_ID)), sep = "\n")
print(ranked |> filter(pool == "candidate") |> group_by(row_id) |>
        summarise(candidates = n(), directness_3plus = sum(directness >= 3)) |> arrange(candidates), n = Inf)

# --- 3. All included papers, filterable (no AI) ----------------------------------------------------
write_included_papers(ranked, screened, recs, DIR_SCREEN, RUN_ID)
sink()
