# 2-screening-ranking/main/03_rerank_revised_rows.R
# Main run: re-scores selected table rows whose labels were revised after screening
# (data/screening/rows_ranking.csv), then rebuilds the candidate workbooks and the included-papers
# file. Scored pairs for all other rows are kept.
# Same ranking prompt (prompts/main/rank_<v>.md), model and settings as 02_rank.R; standard API.
#
# Steps, and where generative AI is used:
#   1. Choose the pool of papers to re-score              no new AI (row tags the AI assigned in
#                                                         01_screen.R, plus keyword matches)
#   2. Rate each (paper, row) pair                        GENERATIVE AI
#   3. Order papers and rebuild the outputs               no AI (fixed rules in rank_functions.R)
#   In step 2 the model, prompt, inputs and answer format are the same as in 02_rank.R (see its
#   header): Claude Sonnet 5.5; title, abstract, keywords, journal, year and publication type; no
#   full text.
#
# Pool for a re-ranked row: papers tagged to it at screening, plus papers matched by the run's
# keyword rule (screening tags came from the old labels). Every pool paper is scored for every
# re-ranked row in the run. Pairs rated 1 ("does not address this row") are dropped.
#
# Runs, in the order they were done (choose with HH_RERANK_RUN; each re-scores only its own rows):
#   earth_2026-10-12    T1_01 "Packed earth" -> "Unprocessed earth (earth, sand, dung)";
#                       T1_02 "Adobe / cob" -> "Adobe / cob / rammed earth".
#                       Extra pool: ST1_05 (Floors) papers whose materials name an earth/dirt/soil/
#                       mud/dung/sand floor; papers whose materials name rammed earth/pise/tapial/tulou.
#   plastic_2026-10-12  T1_20 "Plastic sheeting" -> "Plastic roofing and recycled-plastic products
#                       (uPVC sheets, plastic-sand tiles and bricks)". Emergency shelter out of scope.
#                       Extra pool: papers whose title, abstract or materials name plastic building
#                       products (PVC/uPVC, polycarbonate, recycled or waste plastic, PET bottles,
#                       plastic roofs/tiles/bricks/blocks/sheets). Excluded: insecticide-treated
#                       plastic sheeting and durable wall linings (vector-control products; they
#                       rank 4-5 in ST1_02 vector entry).
#
# Outputs (Box screening/): rank/scored_pairs_<run>.rds (previous copy kept as
#   rank/scored_pairs_<run>_before_<RUN>.rds), row_candidates_*.xlsx, included_papers_<run>.*
# Log (Box logs/): main_03_rerank_revised_rows_<date>.txt
# Run:  HH_RERANK_RUN=earth_2026-10-12   Rscript 2-screening-ranking/main/03_rerank_revised_rows.R
#       HH_RERANK_RUN=plastic_2026-10-12 Rscript 2-screening-ranking/main/03_rerank_revised_rows.R

source("0-config.R")
source("2-screening-ranking/screen_functions.R")
source("2-screening-ranking/rank_functions.R")

RUN <- Sys.getenv("HH_RERANK_RUN", "plastic_2026-10-12")

RUNS <- list(
  `earth_2026-10-12` = list(
    rows  = c("T1_01", "T1_02"),
    extra = \(d) (map_lgl(d$rows, \(x) "ST1_05" %in% x) &
                    str_detect(d$mf, "(earth|earthen|dirt|soil|mud|dung|sand)[^;]*floor|floor[^;]*(earth|dirt|soil|mud|dung)")) |
                 str_detect(d$mf, "rammed|\\bpis[eé]\\b|tapial|tulou")),
  `plastic_2026-10-12` = list(
    rows  = "T1_20",
    extra = \(d) str_detect(paste(d$mf, d$text),
                            "\\bu?pvc\\b|polyvinyl chloride|polycarbonate (roof|sheet|panel)|recycled plastic|plastic waste|waste plastic|pet bottle|plastic bottle|plastic[- ](sand|roof|tile|brick|block|sheet|panel|lumber)"),
    exclude = \(d) str_detect(paste(d$mf, d$text), "insecticide[- ](treated|incorporated)|durable (wall )?lining|zerofly|zerovector|\\bitps\\b|\\bitwl\\b"))
)
ROWS_REDO <- RUNS[[RUN]]$rows

sink(log_path("main_03_rerank_revised_rows"), split = TRUE, append = TRUE)
cat("\n=== Re-ranking run", RUN, "| rank prompt", RANK_VERSION, "|", format(Sys.time()), "\n")
for (r in ROWS_REDO) cat(" ", r, ":", row_label(r), "\n")

f_scr    <- tail(sort(list.files(file.path(DIR_SCREEN, "full"), "^screening_full_.*\\.rds$", full.names = TRUE)), 1)
RUN_ID   <- str_extract(basename(f_scr), "\\d{4}-\\d{2}-\\d{2}")
screened <- readRDS(f_scr)
recs     <- readRDS(file.path(DIR_SEARCH, paste0("records_dedup_", RUN_ID, ".rds")))
f_scored <- file.path(DIR_SCREEN, "rank", paste0("scored_pairs_", RUN_ID, ".rds"))
scored   <- readRDS(f_scored)

# --- 1. Pool (no AI) ---------------------------------------------------------------------------------------
tags <- screened |>
  filter(decision %in% c("include", "uncertain"), record_id %in% recs$record_id[is.na(recs$duplicate_of)]) |>
  left_join(select(recs, record_id, title, abstract), by = "record_id") |>
  transmute(record_id,
            rows = str_split(coalesce(table_rows, ""), ";\\s*"),
            mf   = str_to_lower(map_chr(materials_features, \(x) paste(x, collapse = "; "))),
            text = str_to_lower(paste(title, coalesce(abstract, ""))))
pool <- tags |> filter(map_lgl(rows, \(x) any(ROWS_REDO %in% x)) | RUNS[[RUN]]$extra(tags))
if (!is.null(RUNS[[RUN]]$exclude)) pool <- filter(pool, !RUNS[[RUN]]$exclude(pool))
pairs <- expand_grid(record_id = pool$record_id, row_id = ROWS_REDO)
cat("Pool:", nrow(pool), "papers (", sum(map_lgl(pool$rows, \(x) any(ROWS_REDO %in% x))), "tagged at screening ) |",
    nrow(pairs), "pairs to score\n")

# --- 2. Score these rows (GENERATIVE AI: Claude, standard API) and replace them ---------------------------------------------------
new <- score_pairs(pairs, recs) |> mutate(chunk = 0L)
cat(sprintf("Cost: $%.2f | no valid answer: %d\n", token_cost(new), sum(is.na(new$directness))))
print(count(new, row_id, directness))
new <- filter(new, !is.na(directness), directness >= 2)

file.copy(f_scored, sub("\\.rds$", paste0("_before_", RUN, ".rds"), f_scored))
scored <- bind_rows(filter(scored, !row_id %in% ROWS_REDO), new)
saveRDS(scored, f_scored)

# --- 3. Rebuild outputs (no AI) -------------------------------------------------------------------------------
ranked <- order_candidates(scored, screened, recs)
write_row_workbook(ranked, file.path(DIR_SCREEN, paste0("row_candidates_", RUN_ID, ".xlsx")))
cat(paste0("  ", basename(write_row_workbooks_by_table(ranked, DIR_SCREEN, RUN_ID))), sep = "\n")
write_included_papers(ranked, screened, recs, DIR_SCREEN, RUN_ID)
print(ranked |> filter(pool == "candidate", row_id %in% ROWS_REDO) |> group_by(row_id) |>
        summarise(candidates = n(), directness_3plus = sum(directness >= 3)))
sink()
