# 2-screening-ranking/pilot/03_pilot_accuracy.R
# Pilot: diagnostic accuracy of AI title/abstract screening against the author's
# adjudicated hand-screening decisions (reference standard), reported as in Cao et al. 2025
# (Ann Intern Med, PMID 39993313): sensitivity, specificity, plus PPV, NPV and accuracy.
#
# This script does not call generative AI. It calculates accuracy from the decisions compared in
# 02_pilot_compare.R.
#
# Positive = record kept for full-text review. AI "uncertain" counts as kept (it goes to human
# review); a strict version treating AI "uncertain" as exclude is also reported.
# 95% CIs are exact (Clopper-Pearson). Results are given for all records and by sampling stratum;
# the random stratum is the less biased estimate for the full record set, because the
# "names a material/element" stratum was enriched and is easier to screen.
#
# Inputs  (Box screening/pilot/): pilot_compare_<tag>.xlsx, sheet "all records" (from 02, with
#                                 adjudicated author decisions already applied)
# Outputs (Box screening/pilot/): pilot_accuracy_<tag>.csv
# Log     (Box logs/):            pilot_03_pilot_accuracy_<date>.txt
# Defaults (v3, s2) are the round-2 pilot reported in Supplement S1 (sensitivity and specificity).
# Run after 2-screening-ranking/pilot/02_pilot_compare.R with the same settings.
# Run:  Rscript 2-screening-ranking/pilot/03_pilot_accuracy.R

source("0-config.R")
suppressMessages(library(openxlsx))

PROMPT_VERSION <- Sys.getenv("HH_PROMPT", "v3")
PILOT_SAMPLE   <- Sys.getenv("HH_PILOT_SAMPLE", "s2")
DIR_PILOT <- file.path(DIR_SCREEN, "pilot")
tag <- paste0(PROMPT_VERSION, if (PILOT_SAMPLE != "v1") paste0("_", PILOT_SAMPLE))   # e.g. v3_s2

log_file <- log_path("pilot_03_pilot_accuracy")
sink(log_file, split = TRUE)
cat("Pilot screening accuracy | prompt", PROMPT_VERSION, "| sample", PILOT_SAMPLE, "|", format(Sys.time()), "\n\n")

x <- read.xlsx(file.path(DIR_PILOT, paste0("pilot_compare_", tag, ".xlsx")), sheet = "all records") |>
  as_tibble() |>
  filter(!is.na(human_decision), !is.na(ai_decision)) |>
  mutate(human_keep = human_decision != "exclude",
         ai_keep    = ai_decision != "exclude",       # uncertain = keep
         ai_keep_strict = ai_decision == "include")   # uncertain = exclude

cat("Records:", nrow(x), "\n")
cat("Decisions (rows = author, columns = AI):\n")
print(table(author = factor(x$human_decision, c("include", "uncertain", "exclude")),
            AI     = factor(x$ai_decision,    c("include", "uncertain", "exclude"))))

# One metric with exact binomial CI
prop_ci <- function(k, n) {
  ci <- if (n > 0) binom.test(k, n)$conf.int else c(NA, NA)
  tibble(k = k, n = n, est = if (n > 0) k / n else NA_real_, lo = ci[1], hi = ci[2])
}

accuracy <- function(truth, pred) {
  tp <- sum(truth & pred); fn <- sum(truth & !pred)
  fp <- sum(!truth & pred); tn <- sum(!truth & !pred)
  bind_rows(
    sensitivity = prop_ci(tp, tp + fn),
    specificity = prop_ci(tn, tn + fp),
    ppv         = prop_ci(tp, tp + fp),
    npv         = prop_ci(tn, tn + fn),
    accuracy    = prop_ci(tp + tn, length(truth)),
    .id = "metric"
  ) |> mutate(tp = tp, fn = fn, fp = fp, tn = tn)
}

res <- bind_rows(
  accuracy(x$human_keep, x$ai_keep) |> mutate(subset = "all", rule = "uncertain = keep"),
  x |> group_by(subset = stratum) |>
    group_modify(\(d, k) accuracy(d$human_keep, d$ai_keep)) |> ungroup() |>
    mutate(rule = "uncertain = keep"),
  accuracy(x$human_keep, x$ai_keep_strict) |> mutate(subset = "all", rule = "uncertain = exclude")
) |>
  mutate(label = sprintf("%d/%d = %.1f%% (95%% CI %.1f-%.1f)", k, n, 100 * est, 100 * lo, 100 * hi)) |>
  relocate(rule, subset, metric)

for (g in split(res, list(res$rule, res$subset), drop = TRUE)) {
  cat("\n==", g$rule[1], "|", g$subset[1],
      sprintf("| TP %d  FN %d  FP %d  TN %d", g$tp[1], g$fn[1], g$fp[1], g$tn[1]), "\n")
  cat(sprintf("  %-12s %s\n", g$metric, g$label), sep = "")
}

out <- file.path(DIR_PILOT, paste0("pilot_accuracy_", tag, ".csv"))
write_csv(select(res, rule, subset, metric, k, n, est, lo, hi, tp, fn, fp, tn), out)
cat("\nSaved:", out, "\n")
sink()
