# 0-config.R
# Project configuration: packages, file paths, search window, and models.
# Sourced at the top of every pipeline script:  source("0-config.R")
# Run scripts from the repository root.
#
# Settings are read from .Renviron in the repository root (never commit it; see README.md):
#   ENTREZ_KEY         NCBI key (PubMed)
#   Elsevier_API       Scopus key (abstracts also need an institutional network or VPN)
#   ANTHROPIC_API_KEY  Claude key (screening and ranking)
#   HH_BOX_DIR         folder that holds all pipeline outputs; default: pipeline_output/ in the repo

# --- Packages ---------------------------------------------------------------
suppressMessages({
  # data handling
  library(dplyr)
  library(tidyr)
  library(readr)
  library(stringr)
  library(purrr)
  library(tibble)
  library(jsonlite)
  library(xml2)
  library(httr2)     # PubMed and Scopus API calls
  library(ellmer)    # AI screening and ranking
})

# --- Search window ----------------------------------------------------------
DATE_MIN <- as.Date("2000-01-01")
DATE_MAX <- as.Date("2026-10-01")

# --- Models -----------------------------------------------------------------
MODEL_SCREEN <- "claude-sonnet-5-5"   # screening and ranking
MODEL_RETRY  <- "claude-opus-5-5"     # re-screens records with no valid answer from MODEL_SCREEN

# --- Paths: repo (code and search definitions, version-controlled) ----------
DATA_SEARCH <- "data/search"      # search terms, query strings, LMIC list, known papers
DATA_SCREEN <- "data/screening"   # table rows, records with no valid AI answer

# --- Paths: outputs (not in the repo) ----------------------------------------
BOX_DIR <- Sys.getenv("HH_BOX_DIR", unset = "pipeline_output")
if (BOX_DIR == "pipeline_output") dir.create(file.path(BOX_DIR, "Literature search"), showWarnings = FALSE, recursive = TRUE)
OUT_DIR <- file.path(BOX_DIR, "Literature search")

DIR_LOGS       <- file.path(OUT_DIR, "logs")          # run logs (API tests, search runs)
DIR_RAW        <- file.path(OUT_DIR, "raw")           # raw API responses, one file per query
DIR_SEARCH     <- file.path(OUT_DIR, "search")        # search log, combined and deduplicated records
DIR_SCREEN     <- file.path(OUT_DIR, "screening")     # pilot, AI decisions, rankings, workbooks

if (!dir.exists(OUT_DIR)) stop("Output folder not found: ", OUT_DIR,
                               "\nCheck HH_BOX_DIR in .Renviron (and that Box Drive is running, if the folder is on Box).")
for (d in c(DIR_LOGS, DIR_RAW, DIR_SEARCH, DIR_SCREEN)) {
  dir.create(d, showWarnings = FALSE, recursive = TRUE)
}

# --- Helpers ----------------------------------------------------------------
# Report which keys are present (never prints values).
check_keys <- function(vars = c("ENTREZ_KEY", "Elsevier_API", "ANTHROPIC_API_KEY")) {
  tibble(variable = vars, set = nzchar(Sys.getenv(vars)))
}

# Log file path stamped with script name and date, e.g. logs/02_build_search_2026-10-08.txt
log_path <- function(script) {
  file.path(DIR_LOGS, paste0(script, "_", format(Sys.Date()), ".txt"))
}
