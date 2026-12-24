# 2-screening-ranking/pilot/01_pilot_screen.R
# Pilot: an author and a generative AI model (large language model, LLM) independently screen the
# same 100 records, to test the screening prompt before the main run.
#
# Steps, and where generative AI is used:
#   1. Draw the sample of 100 records                    no AI (random sampling, fixed seed)
#   2. Write the author's hand-screening workbook        no AI (contains no AI decisions)
#   3. Screen the same 100 records                       GENERATIVE AI
#   The author's and the AI's decisions are compared in 02_pilot_compare.R (no AI).
#
# How the AI is used in step 3:
#   Model:   Claude Sonnet 5.5 (MODEL_SCREEN in 0-config.R), low effort, called through the Anthropic
#            API with the ellmer package. Each record is a separate request.
#   Given:   the screening prompt (eligibility criteria and the 61 table rows) and the record's title,
#            abstract, keywords, journal, year, and publication type. No full text, and not the
#            author's decisions.
#   Returns: a decision (include / exclude / uncertain), exclusion reason, short rationale, and tags
#            (e.g., table rows, setting, evidence tier), in a fixed format (screen_type in
#            screen_functions.R).
#   Requests with no valid answer are retried up to twice. Output can differ between runs.
#
# Runs reported in Supplement S1:
#   Round 1, initial instructions:  HH_PROMPT=v1 HH_PILOT_SAMPLE=v1
#   Round 1, revised instructions:  HH_PROMPT=v2 HH_PILOT_SAMPLE=v1
#   Round 2 (independent sample):   HH_PROMPT=v3 HH_PILOT_SAMPLE=s2   (default)
# The main run used prompt v4, which adds the author's final pilot rulings.
#
# Sample v1: 15 known key papers, 20 records naming a material or element, 10 without an abstract,
#            55 random. Sample s2: 20 naming a material or element, 80 random, none from sample v1.
# HH_SKIP_AI=1 runs steps 1 and 2 only (no AI, no API cost).
#
# Prompt: prompts/pilot/screen_<v>.md, with the 61 table rows (data/screening/rows_screening.csv)
#         inserted at {{ROWS}}.
# Outputs (Box screening/pilot/): <s> = sample; <tag> = prompt version, plus sample if not v1 (v3_s2)
#   pilot_sample_<s>.csv            record_ids + sampling stratum (not opened before hand screening)
#   pilot_hand_screen_<s>.xlsx      blind workbook for the author (title/abstract + answer columns)
#   pilot_ai_screen_<tag>.csv/.rds  AI decisions (not opened before hand screening)
#   The script stops rather than replace existing AI decisions; delete them first to re-screen.
# Log (Box logs/): pilot_01_pilot_screen_<date>.txt (includes token use and cost)
# Run:  HH_PROMPT=v3 HH_PILOT_SAMPLE=s2 Rscript 2-screening-ranking/pilot/01_pilot_screen.R

source("0-config.R")
suppressMessages(library(openxlsx))

PROMPT_VERSION <- Sys.getenv("HH_PROMPT", "v3")        # prompts/pilot/screen_<version>.md
PILOT_SAMPLE   <- Sys.getenv("HH_PILOT_SAMPLE", "s2")  # v1 or s2; an existing sample file is reused
DIR_PILOT      <- file.path(DIR_SCREEN, "pilot")
dir.create(DIR_PILOT, showWarnings = FALSE, recursive = TRUE)
source("2-screening-ranking/screen_functions.R")     # prompt, schema, record formatting, screening with retries, cost
EFFORT <- SCREEN_EFFORT; rows <- rows_screen; table_name <- TABLE_NAME

log_file <- log_path("pilot_01_pilot_screen")
sink(log_file, split = TRUE, append = TRUE)
cat("\n=== Screening pilot | prompt", PROMPT_VERSION, "| model", MODEL_SCREEN, "| effort", EFFORT,
    "|", format(Sys.time()), "\n")

recs <- readRDS(tail(sort(list.files(DIR_SEARCH, "^records_dedup_.*\\.rds$", full.names = TRUE)), 1))

# --- Step 1. Pilot sample: stratified, fixed seed (no AI) -------------------------------
f_sample <- file.path(DIR_PILOT, paste0("pilot_sample_", PILOT_SAMPLE, ".csv"))
if (file.exists(f_sample)) {
  sample_ids <- read_csv(f_sample, show_col_types = FALSE)
} else {
  set.seed(20261007)
  if (PILOT_SAMPLE != "v1") {
    # Fresh validation sample: 80 random + 20 naming a material/element, excluding earlier pilot records.
    prior <- unlist(map(list.files(DIR_PILOT, "^pilot_sample_.*\\.csv$", full.names = TRUE),
                        \(g) read_csv(g, show_col_types = FALSE)$record_id))
    set.seed(20261008)
    mat_rx <- regex("adobe|bamboo|thatch|mud (floor|wall|house|brick)|wattle|corrugated|asbestos|fired brick|roof tile|cement floor|concrete floor|earth(en)? floor|dirt floor|plastic sheet|jute|mycelium|eaves?\\b|tin roof|metal roof",
                    ignore_case = TRUE)
    pool  <- filter(recs, !record_id %in% prior)
    s_mat <- pool |> filter(str_detect(paste(title, abstract), mat_rx)) |> slice_sample(n = 20) |>
      mutate(stratum = "names a material/element")
    s_rand <- pool |> filter(!record_id %in% s_mat$record_id) |> slice_sample(n = 80) |> mutate(stratum = "random")
    sample_ids <- bind_rows(s_mat, s_rand) |> select(record_id, stratum) |>
      slice_sample(prop = 1) |> mutate(pilot_order = row_number())
    write_csv(sample_ids, f_sample)
  } else {
  known <- read_csv(file.path(DATA_SEARCH, "known_papers.csv"), show_col_types = FALSE,
                    col_types = cols(.default = "c")) |> filter(recall_test == "TRUE")
  k_pmid <- na.omit(known$pmid); k_doi <- str_to_lower(na.omit(known$doi))   # NA %in% NA is TRUE in R
  s_known <- recs |> filter((!is.na(pmid) & pmid %in% k_pmid) | (!is.na(doi) & str_to_lower(doi) %in% k_doi)) |>
    slice_sample(n = 15) |> mutate(stratum = "known key paper")
  cat("Known key papers found among records:", sum((!is.na(recs$pmid) & recs$pmid %in% k_pmid) |
                                                  (!is.na(recs$doi) & str_to_lower(recs$doi) %in% k_doi)), "\n")
  mat_rx <- regex("adobe|bamboo|thatch|mud (floor|wall|house|brick)|wattle|corrugated|asbestos|fired brick|roof tile|cement floor|concrete floor|earth(en)? floor|dirt floor|plastic sheet|jute|mycelium|eaves?\\b|tin roof|metal roof",
                  ignore_case = TRUE)
  s_mat <- recs |> filter(!record_id %in% s_known$record_id, str_detect(paste(title, abstract), mat_rx)) |>
    slice_sample(n = 20) |> mutate(stratum = "names a material/element")
  s_noabs <- recs |> filter(!record_id %in% c(s_known$record_id, s_mat$record_id), is.na(abstract)) |>
    slice_sample(n = 10) |> mutate(stratum = "no abstract")
  s_rand <- recs |> filter(!record_id %in% c(s_known$record_id, s_mat$record_id, s_noabs$record_id)) |>
    slice_sample(n = 100 - nrow(s_known) - nrow(s_mat) - nrow(s_noabs)) |> mutate(stratum = "random")
  sample_ids <- bind_rows(s_known, s_mat, s_noabs, s_rand) |> select(record_id, stratum) |>
    slice_sample(prop = 1) |> mutate(pilot_order = row_number())
  write_csv(sample_ids, f_sample)
  }
}
pilot <- sample_ids |> left_join(recs, by = "record_id") |> arrange(pilot_order)
cat("Pilot sample:", nrow(pilot), "records\n"); print(count(pilot, stratum))

# --- Step 2. Blind hand-screening workbook (no AI) ---------------------------------------
f_xlsx <- file.path(DIR_PILOT, paste0("pilot_hand_screen_", PILOT_SAMPLE, ".xlsx"))
if (!file.exists(f_xlsx)) {
  sheet <- pilot |>
    transmute(pilot_order, record_id, title, abstract = coalesce(abstract, "[no abstract]"),
              keywords, journal, year, pub_type = coalesce(pub_type, record_type),
              decision = "", exclusion_reason = "", housing_focus = "", health_or_exposure = "",
              setting = "", table_rows = "", notes = "")
  wb <- createWorkbook()
  addWorksheet(wb, "screen")
  writeData(wb, "screen", sheet, headerStyle = createStyle(textDecoration = "bold", fgFill = "#D9E2F3", wrapText = TRUE))
  setColWidths(wb, "screen", 1:ncol(sheet), c(6, 10, 40, 90, 25, 20, 6, 15, 12, 18, 12, 12, 12, 16, 30))
  addStyle(wb, "screen", createStyle(wrapText = TRUE, valign = "top"), rows = 2:(nrow(sheet) + 1),
           cols = 1:ncol(sheet), gridExpand = TRUE)
  freezePane(wb, "screen", firstActiveRow = 2, firstActiveCol = 4)
  dv <- \(col, opts) dataValidation(wb, "screen", cols = which(names(sheet) == col), rows = 2:(nrow(sheet) + 1),
                                    type = "list", value = paste0('"', paste(opts, collapse = ","), '"'))
  dv("decision", c("include", "exclude", "uncertain"))
  dv("exclusion_reason", c("not housing focus", "no health or exposure outcome", "record type", "not applicable"))
  dv("housing_focus", c("yes", "no", "uncertain"))
  dv("health_or_exposure", c("yes", "no", "uncertain"))
  dv("setting", c("lmic", "review", "hic_only", "unclear"))
  addWorksheet(wb, "table rows")
  writeData(wb, "table rows", rows |> mutate(table = table_name[table]))
  setColWidths(wb, "table rows", 1:4, c(10, 40, 35, 60))
  addWorksheet(wb, "criteria")
  writeData(wb, "criteria", tibble(screening_criteria = str_split(read_file(file.path("prompts/pilot", paste0("screen_", PROMPT_VERSION, ".md"))), "\n")[[1]]))
  setColWidths(wb, "criteria", 1, 160)
  saveWorkbook(wb, f_xlsx, overwrite = FALSE)
  cat("Hand-screening workbook:", f_xlsx, "\n")
}

if (Sys.getenv("HH_SKIP_AI") == "1") { cat("HH_SKIP_AI=1: sample and workbook only.\n"); sink(); quit(save = "no") }

# --- Step 3. AI screening of the same records (GENERATIVE AI: Claude, via screen_records()) ---
f_ai <- file.path(DIR_PILOT, paste0("pilot_ai_screen_", PROMPT_VERSION, if (PILOT_SAMPLE != "v1") paste0("_", PILOT_SAMPLE)))
if (file.exists(paste0(f_ai, ".rds"))) { sink(); stop("AI decisions already exist: ", f_ai, ".rds. Delete them to re-screen.") }
out <- bind_cols(select(pilot, pilot_order), screen_records(pilot, PROMPT_VERSION))
write_csv(out, paste0(f_ai, ".csv"), na = ""); saveRDS(out, paste0(f_ai, ".rds"))

# --- Tokens and cost -----------------------------------------------------------------
cost <- token_cost(out)
cat("AI decisions:\n"); print(count(out, decision))
cat(sprintf("Pilot cost: $%.3f | per record: $%.5f | projected for %d records: $%.0f (standard), $%.0f (Batch API)\n",
            cost, cost / nrow(out), nrow(recs), cost / nrow(out) * nrow(recs), cost / nrow(out) * nrow(recs) / 2))
sink()
