# 2-screening-ranking/pilot/02_pilot_compare.R
# Pilot: compares the author's blind hand-screening decisions with the AI's.
# This script does not call generative AI. It reads the AI decisions saved by 01_pilot_screen.R; all
# adjudications of disagreements were made by the author.
# Compares decisions only (include / exclude / uncertain); exclusion reasons are not compared
# (several can apply, and obvious exclusions did not always fit the categories).
# Key error to watch: records the author kept (include or uncertain) that the AI excluded.
#
# Inputs  (Box screening/pilot/): pilot_hand_screen_<v>.xlsx (author), pilot_ai_screen_<v>.rds (AI),
#                                 pilot_sample_<v>.csv (sampling stratum)
# Outputs (Box screening/pilot/): pilot_compare_<v>.xlsx — all records + disagreements, side by side
# Log     (Box logs/):            pilot_02_pilot_compare_<date>.txt
# Runs reported in Supplement S1 (screening pilot):
#   Round 1, initial instructions:  HH_PROMPT=v1 HH_PILOT_SAMPLE=v1
#   Round 1, revised instructions:  HH_PROMPT=v2 HH_PILOT_SAMPLE=v1
#   Round 2 (independent sample):   HH_PROMPT=v3 HH_PILOT_SAMPLE=s2   (default)
# The main run used prompt v4, which adds the author's final pilot rulings.
# Run:  Rscript 2-screening-ranking/pilot/02_pilot_compare.R

source("0-config.R")
suppressMessages(library(openxlsx))

PROMPT_VERSION <- Sys.getenv("HH_PROMPT", "v3")      # AI results to compare
PILOT_SAMPLE   <- Sys.getenv("HH_PILOT_SAMPLE", "s2")  # author's hand-screened sample
DIR_PILOT <- file.path(DIR_SCREEN, "pilot")
f <- \(stem, ext, v = PILOT_SAMPLE) file.path(DIR_PILOT, paste0(stem, "_", v, ext))

log_file <- log_path("pilot_02_pilot_compare")
sink(log_file, split = TRUE)
cat("Pilot comparison | prompt", PROMPT_VERSION, "| sample", PILOT_SAMPLE, "|", format(Sys.time()), "\n\n")

human <- read.xlsx(f("pilot_hand_screen", ".xlsx"), sheet = "screen") |> as_tibble() |>
  transmute(record_id, title, abstract, human_decision = str_to_lower(str_trim(decision)),
            human_reason = exclusion_reason, human_notes = notes)
tag <- paste0(PROMPT_VERSION, if (PILOT_SAMPLE != "v1") paste0("_", PILOT_SAMPLE))   # e.g. v3_s2
ai <- readRDS(f("pilot_ai_screen", ".rds", tag)) |>
  transmute(record_id, ai_decision = as.character(decision), ai_reason = as.character(exclusion_reason),
            ai_setting = as.character(setting), ai_tier = as.character(evidence_tier),
            ai_rows = table_rows, ai_rationale = rationale)
strata <- read_csv(f("pilot_sample", ".csv"), show_col_types = FALSE)

# Author decisions revised after discussing the v1 comparison (scope clarified, not AI errors).
# Agreement is reported against these adjudicated decisions; the original sheet is unchanged.
ADJUDICATED <- tribble(
  ~record_id, ~adjudicated, ~why,
  "R067801",  "exclude",    "Non-structural in-home vector control (repellent plants) is not housing (author, 2026-10-07)",
  "R054381",  "exclude",    "Global pneumonia risk-factor estimates: housing/fuel only as covariates; excluded under v4 rule (author, 2026-10-08)",
  "R013293",  "exclude",    "Roof type only a covariate; excluded under v4 rule (author, 2026-10-08)",
  "R035459",  "exclude",    "Cooking fuel only one of several risk factors; excluded under v4 rule (author, 2026-10-08)",
  "R041745",  "exclude",    "Housing characteristics only among predictors; excluded under v4 rule (author, 2026-10-08)",
  "R016291",  "include",    "Confirmed include: street/building-envelope design could apply to apartment buildings (author, 2026-10-07)",
  "R068839",  "include",    "No abstract; cannot judge from title (asbestos and public health): keep for full text (author, 2026-10-07)",
  "R022484",  "exclude",    "Confirmed exclude: water-tank temperature comfort not health-relevant (author, 2026-10-07)"
)
# Adjudications entered by the author in Box (adjudicate_<tag>.xlsx, created by this script for
# keep/exclude disagreements). Non-blank final_decision values override the hand-screen decision.
# One adjudication sheet per pilot SAMPLE (adjudicate_<sample>.xlsx), so decisions carry across
# prompt versions; new disagreements are appended as blank rows for the author.
f_adj <- file.path(DIR_PILOT, paste0("adjudicate_", PILOT_SAMPLE, ".xlsx"))
if (file.exists(f_adj)) {
  adj_file <- read.xlsx(f_adj) |> as_tibble() |> filter(!is.na(final_decision), final_decision != "") |>
    transmute(record_id, adjudicated = str_to_lower(final_decision), why = coalesce(as.character(notes), "author adjudication"))
  ADJUDICATED <- bind_rows(filter(ADJUDICATED, !record_id %in% adj_file$record_id), adj_file)
}
human <- human |>
  left_join(ADJUDICATED, by = "record_id") |>
  mutate(original_decision = human_decision,
         human_decision = coalesce(adjudicated, human_decision)) |>
  select(-adjudicated)
cat("Adjudicated author decisions:", nrow(ADJUDICATED), "\n")

x <- human |> left_join(ai, by = "record_id") |> left_join(strata, by = "record_id") |>
  mutate(
    across(c(human_decision, ai_decision), \(d) factor(d, levels = c("include", "uncertain", "exclude"))),
    human_keep = human_decision != "exclude",
    ai_keep    = ai_decision != "exclude",
    disagreement = case_when(
      human_decision == ai_decision ~ "agree",
      human_keep & !ai_keep         ~ "AI EXCLUDED, author kept",
      !human_keep & ai_keep         ~ "AI kept, author excluded",
      TRUE                          ~ "include vs uncertain"
    )
  )
miss <- sum(is.na(x$human_decision))
if (miss) cat("NOTE:", miss, "records have no author decision and are left out of agreement figures\n\n")
x_ok <- filter(x, !is.na(human_decision), !is.na(ai_decision))

cat("Decisions (rows = author, columns = AI):\n")
print(table(author = x_ok$human_decision, AI = x_ok$ai_decision))
n <- nrow(x_ok)
agree3 <- mean(x_ok$human_decision == x_ok$ai_decision)
agree2 <- mean(x_ok$human_keep == x_ok$ai_keep)
cat(sprintf("\nExact agreement (3 categories): %.0f%% (%d/%d)\n", 100 * agree3, sum(x_ok$human_decision == x_ok$ai_decision), n))
cat(sprintf("Keep vs exclude agreement:      %.0f%% (%d/%d)\n", 100 * agree2, sum(x_ok$human_keep == x_ok$ai_keep), n))
kept <- filter(x_ok, human_keep)
cat(sprintf("Of %d records the author kept, AI excluded %d (sensitivity for keeping: %.0f%%)\n",
            nrow(kept), sum(!kept$ai_keep), 100 * mean(kept$ai_keep)))
excl <- filter(x_ok, !human_keep)
cat(sprintf("Of %d records the author excluded, AI kept %d (extra author review load)\n",
            nrow(excl), sum(excl$ai_keep)))
cat("\nBy sampling stratum (keep vs exclude agreement):\n")
print(x_ok |> group_by(stratum) |>
        summarise(n = n(), author_kept = sum(human_keep), ai_kept = sum(ai_keep),
                  agree = sum(human_keep == ai_keep), ai_excluded_author_kept = sum(human_keep & !ai_keep)))

cat("\nAI EXCLUDED, author kept:\n")
for (i in which(x_ok$disagreement == "AI EXCLUDED, author kept"))
  cat(sprintf("- %s [%s] author=%s\n    %s\n    AI: %s\n", x_ok$record_id[i], x_ok$stratum[i], x_ok$human_decision[i],
              substr(x_ok$title[i], 1, 120), x_ok$ai_rationale[i]))

# --- Workbook for review -------------------------------------------------------------
out <- f("pilot_compare", ".xlsx", tag)
wb <- createWorkbook()
disagree <- x |> filter(disagreement != "agree" | is.na(disagreement)) |>
  arrange(factor(disagreement, levels = c("AI EXCLUDED, author kept", "AI kept, author excluded", "include vs uncertain"))) |>
  select(disagreement, record_id, stratum, title, abstract, original_decision, human_decision, ai_decision, ai_rationale,
         human_reason, ai_reason, human_notes, ai_setting, ai_tier, ai_rows)
for (nm in c("disagreements", "all records")) {
  d <- if (nm == "disagreements") disagree else select(x, record_id, stratum, disagreement, title, abstract,
                                                       original_decision, human_decision, ai_decision, ai_rationale, human_reason,
                                                       ai_reason, human_notes, ai_setting, ai_tier, ai_rows)
  addWorksheet(wb, nm)
  writeData(wb, nm, d, headerStyle = createStyle(textDecoration = "bold", fgFill = "#D9E2F3"))
  setColWidths(wb, nm, seq_along(d), ifelse(names(d) %in% c("title", "ai_rationale"), 45,
                                       ifelse(names(d) == "abstract", 80, 14)))
  addStyle(wb, nm, createStyle(wrapText = TRUE, valign = "top"), rows = 2:(nrow(d) + 1), cols = seq_along(d), gridExpand = TRUE)
  freezePane(wb, nm, firstActiveRow = 2)
}
saveWorkbook(wb, out, overwrite = TRUE)
new_dis <- x |> filter(disagreement %in% c("AI EXCLUDED, author kept", "AI kept, author excluded")) |>
  transmute(record_id, disagreement, title, abstract, your_decision = as.character(human_decision),
            ai_decision = as.character(ai_decision), ai_rationale, final_decision = "", rule_issue = "",
            notes = "", prompt_version = PROMPT_VERSION)
old_adj <- if (file.exists(f_adj)) mutate(as_tibble(read.xlsx(f_adj)), across(everything(), as.character)) else NULL
if (!is.null(old_adj) && !"prompt_version" %in% names(old_adj)) old_adj$prompt_version <- "v3"
to_add <- filter(new_dis, !record_id %in% c(old_adj$record_id, ADJUDICATED$record_id))
if (nrow(to_add) > 0 || is.null(old_adj)) {
  adj <- bind_rows(old_adj, to_add) |> mutate(across(everything(), \(v) coalesce(as.character(v), "")))
  wa <- createWorkbook(); addWorksheet(wa, "adjudicate")
  writeData(wa, "adjudicate", adj, headerStyle = createStyle(textDecoration = "bold", fgFill = "#D9E2F3"))
  setColWidths(wa, "adjudicate", seq_along(adj), c(10, 22, 45, 80, 12, 12, 50, 14, 30, 30, 10))
  addStyle(wa, "adjudicate", createStyle(wrapText = TRUE, valign = "top"), rows = 2:(nrow(adj) + 1), cols = seq_along(adj), gridExpand = TRUE)
  freezePane(wa, "adjudicate", firstActiveRow = 2, firstActiveCol = 4)
  dataValidation(wa, "adjudicate", cols = which(names(adj) == "final_decision"), rows = 2:(nrow(adj) + 1),
                 type = "list", value = '"include,exclude"')
  saveWorkbook(wa, f_adj, overwrite = TRUE)
  cat("Adjudication sheet:", f_adj, "|", nrow(to_add), "new disagreement(s) to adjudicate\n")
}
cat("\nSaved:", out, "\n")
sink()
