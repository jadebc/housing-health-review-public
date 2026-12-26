# 2-screening-ranking/screen_functions.R
# Shared AI screening code, used by the pilot and the main run:
# prompt assembly, output schema, record formatting, and screening with retries and cost.
# Source after 0-config.R.

SCREEN_EFFORT <- "low"                                            # Sonnet 5.5 effort for screening
PRICE_SONNET  <- c(input = 2, output = 10, cached = 0.20) / 1e6   # $ per token

# The 61 table rows (material, feature and design subcategories). Three labels were revised after
# screening, so there are two files with the same row_ids:
#   rows_screening.csv  labels used in every screening prompt (pilot and main run)
#   rows_ranking.csv    final labels, used for ranking and in the workbooks
rows_screen <- read_csv(file.path(DATA_SCREEN, "rows_screening.csv"), show_col_types = FALSE)
rows_tbl    <- read_csv(file.path(DATA_SCREEN, "rows_ranking.csv"), show_col_types = FALSE)
TABLE_NAME <- c(T1 = "Table 1 (materials)", ST1 = "Supp Table 1 (features by exposure pathway)",
                ST2 = "Supp Table 2 (design features)")
row_label <- \(id) with(rows_tbl[rows_tbl$row_id == id, ], paste0(TABLE_NAME[table], " > ", section, " > ", row_label))

# The final screening prompt, prompts/main/screen.md, is version 4: it followed the pilot versions
# v1-v3 (prompts/pilot/screen_<version>.md). Saved results are labelled with the version.
FINAL_SCREEN_VERSION <- "v4"

# Prompt text with the table rows inserted; also copies the prompt to the outputs folder.
build_screen_prompt <- function(version) {
  f <- if (version == FINAL_SCREEN_VERSION) "prompts/main/screen.md" else
    file.path("prompts/pilot", paste0("screen_", version, ".md"))
  if (!file.exists(f)) stop("No prompt file for version ", version, ": ", f)
  dir.create(file.path(DIR_SCREEN, "prompts"), showWarnings = FALSE)
  file.copy(f, file.path(DIR_SCREEN, "prompts", paste0("screen_", version, ".md")), overwrite = TRUE)
  rows_text <- paste0("- ", rows_screen$row_id, ": ", TABLE_NAME[rows_screen$table], " > ", rows_screen$section, " > ",
                      rows_screen$row_label, collapse = "\n")
  read_file(f) |> str_replace(fixed("{{ROWS}}"), rows_text)
}

screen_type <- type_object(
  decision          = type_enum(c("include", "exclude", "uncertain")),
  exclusion_reason  = type_enum(c("not housing focus", "housing only a covariate", "no health or exposure outcome",
                                  "high-income setting only", "out-of-scope setting", "record type", "not applicable"),
                                "Main reason if decision is exclude; otherwise 'not applicable'."),
  housing_focus     = type_enum(c("yes", "no", "uncertain")),
  health_or_exposure = type_enum(c("yes", "no", "uncertain")),
  setting           = type_enum(c("lmic", "review", "hic_only", "unclear")),
  record_type       = type_enum(c("article", "review", "conference paper", "book or chapter", "report",
                                  "commentary", "editorial or letter", "erratum or retraction", "other")),
  evidence_tier     = type_enum(c("1", "2", "3", "4", "not applicable")),
  table_rows        = type_array(type_string(), "row_id codes (e.g., T1_01, ST2_09) or OTHER; empty if excluded."),
  materials_features = type_array(type_string(), "Specific materials/elements/design features named."),
  countries         = type_array(type_string(), "Study countries named in the record."),
  housing_role      = type_enum(c("primary", "covariate", "not applicable"),
                                "primary: housing feature is the main exposure/intervention/subject; covariate: one covariate or risk factor among others."),
  rationale         = type_string("One or two sentences explaining the decision.")
)

record_text <- function(r) {
  paste0("Title: ", r$title,
         "\nAbstract: ", coalesce(r$abstract, "[no abstract available]"),
         "\nKeywords: ", coalesce(r$keywords, "none"),
         "\nJournal: ", coalesce(r$journal, "unknown"), " (", coalesce(r$year, "?"), ")",
         "\nPublication type: ", coalesce(r$pub_type, r$record_type, "unknown"))
}

new_chat <- function(system_prompt, model = MODEL_SCREEN, effort = SCREEN_EFFORT) {
  chat_anthropic(system_prompt = system_prompt, model = model, echo = "none",
                 api_args = list(output_config = list(effort = effort)))
}

flatten_results <- function(res) {
  res |> mutate(across(any_of(c("table_rows", "materials_features", "countries")),
                       \(x) map_chr(x, \(v) paste(unlist(v), collapse = "; "))),
                across(where(is.factor), as.character))
}

token_cost <- function(res, price = PRICE_SONNET) {
  tok <- colSums(res[, intersect(c("input_tokens", "output_tokens", "cached_input_tokens"), names(res))], na.rm = TRUE)
  sum(tok["input_tokens"] * price["input"], tok["output_tokens"] * price["output"],
      tok["cached_input_tokens"] * price["cached"], na.rm = TRUE)
}

# Run structured requests (standard API, in parallel) with up to two retries for failed records.
run_structured <- function(system_prompt, prompts, type, model = MODEL_SCREEN, effort = SCREEN_EFFORT, max_active = 5) {
  res <- parallel_chat_structured(new_chat(system_prompt, model, effort), prompts, type = type,
                                  include_tokens = TRUE, max_active = max_active)
  for (attempt in 1:2) {
    failed <- which(is.na(res[[1]]))
    if (!length(failed)) break
    cat("Retrying", length(failed), "failed record(s)\n")
    res[failed, ] <- parallel_chat_structured(new_chat(system_prompt, model, effort), prompts[failed], type = type,
                                              include_tokens = TRUE, max_active = max_active)
  }
  res
}

# Screen a set of records; returns one row per record with the AI decision and tags.
screen_records <- function(recs, version, model = MODEL_SCREEN, effort = SCREEN_EFFORT) {
  sp  <- build_screen_prompt(version)
  res <- run_structured(sp, map(seq_len(nrow(recs)), \(i) record_text(recs[i, ])), screen_type,
                        model = model, effort = effort)
  bind_cols(select(recs, record_id), flatten_results(res)) |>
    mutate(model = model, prompt = version, effort = effort, run = format(Sys.time()))
}
