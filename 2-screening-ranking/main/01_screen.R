# 2-screening-ranking/main/01_screen.R
# Main run: a generative AI model (large language model, LLM) screens every unique paper for
# eligibility from its title and abstract (prompts/main/screen.md).
#
# Steps, and where generative AI is used:
#   1. Screen all papers                                  GENERATIVE AI (Claude Sonnet 5.5)
#   2. Re-screen papers with no valid answer              GENERATIVE AI (Sonnet 5.5, then Opus 5.5)
#   3. Exclude the listed papers that still have none     no AI (screen_no_response.csv, checked by
#                                                         an author)
#   4. Combine, count and save                            no AI
#
# How the AI is used:
#   Model:   Claude Sonnet 5.5 (MODEL_SCREEN in 0-config.R) at low effort; Claude Opus 5.5
#            (MODEL_RETRY) at medium effort only for papers Sonnet gave no valid answer for.
#            Called through the Anthropic API with the ellmer package; each paper is a separate request.
#   Given:   the screening prompt (prompts/main/screen.md: eligibility criteria and the 61 table
#            rows) and the paper's title, abstract, keywords, journal, year, and publication type.
#            No full text.
#   Returns: a decision (include / exclude / uncertain), exclusion reason, short rationale, and tags
#            (e.g., table rows, setting, evidence tier), in a fixed format (screen_type in
#            screen_functions.R).
#   Output can differ between runs. The prompt was tested first against an author's blind screening
#   (2-screening-ranking/pilot/).
#
# How it runs: step 1 uses the Anthropic Batch API (50% price).
# Records exclude flagged other versions (duplicate_of). Papers are sent in chunks of CHUNK; each
# chunk is one batch whose state is saved in Box (screening/full/batch_<k>.json), so nothing is lost
# if R stops or the laptop sleeps: re-run this script to check status and collect finished batches.
#
#   HH_MAX_CHUNKS=1 Rscript 2-screening-ranking/main/01_screen.R   # submit only the first chunk (cost check)
#   Rscript 2-screening-ranking/main/01_screen.R                   # submit remaining chunks / collect finished ones
#
# When every chunk is collected: records that returned no valid answer are re-screened with the
# standard API (same model, then Opus 5.5), listed non-responders are excluded, and the combined
# results are saved (see the last section).
# Outputs (Box screening/full/): batch_<k>.json (batch state), chunk_<k>.rds (results per chunk),
#                                screening_full_<run>.csv/.rds (all papers), cost in the log
# Log (Box logs/): main_01_screen_<date>.txt

source("0-config.R")
source("2-screening-ranking/screen_functions.R")

PROMPT_VERSION <- FINAL_SCREEN_VERSION   # "v4", prompts/main/screen.md
CHUNK      <- 5000
MAX_CHUNKS <- as.integer(Sys.getenv("HH_MAX_CHUNKS", "999"))
DIR_FULL   <- file.path(DIR_SCREEN, "full"); dir.create(DIR_FULL, showWarnings = FALSE, recursive = TRUE)
BATCH_DISCOUNT <- 0.5

log_file <- log_path("main_01_screen")
sink(log_file, split = TRUE, append = TRUE)
cat("\n=== Full screening | prompt", PROMPT_VERSION, "| model", MODEL_SCREEN, "|", format(Sys.time()), "\n")

f_recs <- tail(sort(list.files(DIR_SEARCH, "^records_dedup_.*\\.rds$", full.names = TRUE)), 1)
RUN_ID <- str_extract(basename(f_recs), "\\d{4}-\\d{2}-\\d{2}")
recs <- readRDS(f_recs) |> filter(is.na(duplicate_of)) |> arrange(record_id)
chunks <- split(seq_len(nrow(recs)), ceiling(seq_len(nrow(recs)) / CHUNK))
cat("Records:", nrow(recs), "(from", basename(f_recs), ") | chunks:", length(chunks), "of up to", CHUNK, "\n")

sp <- build_screen_prompt(PROMPT_VERSION)
# --- Step 1. Screen all papers (GENERATIVE AI: Claude, Batch API) --------------------------------
status <- character(length(chunks))
for (k in seq_along(chunks)) {
  f_out <- file.path(DIR_FULL, sprintf("chunk_%02d.rds", k))
  if (file.exists(f_out)) { status[k] <- "collected"; next }
  f_state <- file.path(DIR_FULL, sprintf("batch_%02d.json", k))
  if (!file.exists(f_state) && sum(file.exists(file.path(DIR_FULL, sprintf("batch_%02d.json", seq_along(chunks))))) >= MAX_CHUNKS) {
    status[k] <- "not submitted"; next
  }
  idx <- chunks[[k]]
  prompts <- map(idx, \(i) record_text(recs[i, ]))
  res <- batch_chat_structured(new_chat(sp), prompts, path = f_state, type = screen_type,
                               wait = FALSE, include_tokens = TRUE)
  if (is.null(res)) { status[k] <- "processing"; next }
  out <- bind_cols(select(recs[idx, ], record_id), flatten_results(res)) |>
    mutate(model = MODEL_SCREEN, prompt = PROMPT_VERSION, effort = SCREEN_EFFORT, chunk = k,
           run = format(Sys.time()))
  saveRDS(out, f_out)
  status[k] <- "collected"
  cat(sprintf("Chunk %02d collected: %d records | cost $%.2f (batch price)\n", k, nrow(out),
              token_cost(out) * BATCH_DISCOUNT))
}
print(table(status))

done <- list.files(DIR_FULL, "^chunk_\\d+\\.rds$", full.names = TRUE)
if (length(done)) {
  so_far <- bind_rows(map(done, readRDS))
  cost <- token_cost(so_far) * BATCH_DISCOUNT
  cat(sprintf("Collected so far: %d records | cost $%.2f | per record $%.5f | projected for all %d: $%.0f\n",
              nrow(so_far), cost, cost / nrow(so_far), nrow(recs), cost / nrow(so_far) * nrow(recs)))
}

# --- Steps 2-4. All chunks collected: retry failures (GENERATIVE AI), combine, summarise (no AI) ---
# Records with no valid answer in the batch are retried in two steps (chunk column records which):
#   chunk  0: standard API, same model and effort (screen_records() retries twice more itself)
#   chunk -1: standard API, MODEL_RETRY (Opus 5.5) at RESCUE_EFFORT, for records still failing
# Records that still return nothing are excluded only if listed, with a reason, in
# data/screening/screen_no_response.csv (checked by an author: laboratory, animal, cell-culture
# or pathogen studies). Any other remaining failure is left blank and reported.
# If screening_full_<run>.rds already exists, it is reused: no API calls, only the last step.
RESCUE_EFFORT <- "medium"
if (all(status == "collected")) {
  f_full <- file.path(DIR_FULL, paste0("screening_full_", RUN_ID))
  if (file.exists(paste0(f_full, ".rds"))) {
    cat("Using saved", basename(f_full), ".rds (no re-screening)\n")
    full <- readRDS(paste0(f_full, ".rds"))
  } else {
    full <- bind_rows(map(done, readRDS))
    failed <- full$record_id[is.na(full$decision)]
    if (length(failed)) {
      cat("Re-screening", length(failed), "records with no valid answer (standard API,", MODEL_SCREEN, ")\n")
      redo <- screen_records(filter(recs, record_id %in% failed), PROMPT_VERSION) |> mutate(chunk = 0L)
      full <- bind_rows(filter(full, !record_id %in% failed), redo)
    }
    failed <- full$record_id[is.na(full$decision)]
    if (length(failed)) {
      cat("Re-screening", length(failed), "records with", MODEL_RETRY, "effort", RESCUE_EFFORT, "\n")
      rescue <- screen_records(filter(recs, record_id %in% failed), PROMPT_VERSION,
                               model = MODEL_RETRY, effort = RESCUE_EFFORT) |>
        mutate(chunk = -1L) |> filter(!is.na(decision))
      full <- bind_rows(filter(full, !record_id %in% rescue$record_id), rescue)
      cat("  valid answers:", nrow(rescue), "of", length(failed), "\n")
    }
  }

  # Step 3. Listed no-response records -> exclude (no AI)
  nr <- read_csv(file.path(DATA_SCREEN, "screen_no_response.csv"), show_col_types = FALSE)
  fix <- is.na(full$decision) & full$record_id %in% nr$record_id
  full$exclusion_reason[fix] <- nr$exclusion_reason[match(full$record_id[fix], nr$record_id)]
  full$rationale[fix]        <- nr$note[match(full$record_id[fix], nr$record_id)]
  full$decision[fix]         <- "exclude"
  cat("No valid answer after all attempts, excluded from screen_no_response.csv:", sum(fix), "\n")
  still <- full$record_id[is.na(full$decision)]
  if (length(still)) cat("WARNING:", length(still), "records still have no decision (not in screen_no_response.csv):",
                         paste(head(still, 20), collapse = ", "), "\n")

  saveRDS(full, paste0(f_full, ".rds")); write_csv(full, paste0(f_full, ".csv"), na = "")
  cat("\nFULL SCREENING COMPLETE:", nrow(full), "records\n"); print(count(full, decision))
  cat("By model:\n"); print(count(full, model, effort, chunk = sign(chunk)))
  cat("Excluded by reason:\n"); print(count(filter(full, decision == "exclude"), exclusion_reason, sort = TRUE))
  cat(sprintf("Sonnet cost: $%.2f (Opus re-screen, chunk -1, not priced here)\n",
              token_cost(filter(full, chunk > 0)) * BATCH_DISCOUNT + token_cost(filter(full, chunk == 0))))
  cat("Saved:", paste0(f_full, ".csv"), "\n")
}
sink()
