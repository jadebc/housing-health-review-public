# Housing materials, design, and health in low- and middle-income countries

Code for the literature search, AI-assisted screening and ranking, and figures in:

> Benjamin-Chung J, et al. Housing materials, design, and health in low- and middle-income
> countries: a narrative review.  

The pipeline identifies illustrative references for a narrative review. It is not a systematic
review: the ranking was used to prioritize records for the authors to read, not to restrict which
studies they could cite. Full methods are in Supplement S1 of the paper.

## Overview

| Step | Folder | What it does |
|---|---|---|
| 1. Search | [`1-search/`](1-search/) | Builds one search, runs it in PubMed and Scopus, removes duplicates |
| 2a. Pilot | [`2-screening-ranking/pilot/`](2-screening-ranking/pilot/) | Tests the screening prompt against an author's blind hand screening (two rounds of 100 records) |
| 2b. Main run | [`2-screening-ranking/main/`](2-screening-ranking/main/) | Screens all records for eligibility, then ranks the retained records within 61 subcategories |
| 3. Figures | [`3-figures/`](3-figures/) | Draws Figures 1–4 and S1 |

Main results (search finalized October 8, 2026):

| | Records |
|---|---|
| PubMed / Scopus records, after date limits | 27,855 / 71,896 |
| Unique papers screened | 73,581 |
| Included / uncertain / excluded | 7,205 / 2,304 / 64,072 |
| Record–subcategory pairs in the final ranking | 22,586 (8,656 papers) |

In the second pilot round, compared with the author's adjudicated decisions, AI screening had a
sensitivity of 100% (19/19; 95% CI 82.4–100) and a specificity of 84.0% (68/81; 95% CI 74.1–91.2).
Records the AI marked uncertain count as retained.

## Repository layout

```
0-config.R                        packages, search dates, model names, file paths (sourced by every R script)

1-search/
  01_lmic_countries.R             World Bank list of low- and middle-income countries
  02_build_search.R               validates terms, builds queries, hit counts, check against known papers
  03_search_pubmed.R              downloads PubMed records
  04_search_scopus.R              downloads Scopus records
  05_deduplicate.R                combines the two databases and removes duplicates
  search_functions.R              shared functions

2-screening-ranking/
  screen_functions.R              shared by the pilot and the main run
  rank_functions.R                used by the main run
  pilot/
    01_pilot_screen.R             draws the sample, writes the hand-screening workbook, runs the AI
    02_pilot_compare.R            compares author and AI decisions
    03_pilot_accuracy.R           sensitivity, specificity, and confidence intervals
  main/
    01_screen.R                   screens all records
    02_rank.R                     rates how directly each record addresses each subcategory
    03_rerank_revised_rows.R      re-rates three subcategories whose definitions were revised
    04_build_workbooks.R          rebuilds the author workbooks from saved results (no AI calls)

3-figures/
  figure1.py … figure4.py, figureS1.py
  inputs/                         source drawing, icons, and pathway assignments

prompts/
  pilot/                          screening prompts v1, v2, v3
  main/                           screening prompt and ranking prompt 

data/
  search/                         search terms, full query strings, country list, known key papers
  screening/                      the 61 subcategories, and records with no valid AI response

output/figures/                   figures as drawn by the scripts
archive/                          development code and notes; not needed to reproduce the results
```

The code and prompts call the 61 subcategories (Table S1) "table rows". Three labels were revised
after screening, so there are two versions with the same `row_id`s:
`data/screening/rows_screening.csv` (used in all screening prompts) and
`data/screening/rows_ranking.csv` (used for ranking).

## Pilot and main run

| | Prompt | Records | Settings |
|---|---|---|---|
| Pilot, round 1, initial instructions | `screen_v1` | sample `v1` (100) | `HH_PROMPT=v1 HH_PILOT_SAMPLE=v1` |
| Pilot, round 1, revised instructions | `screen_v2` | sample `v1` (same 100) | `HH_PROMPT=v2 HH_PILOT_SAMPLE=v1` |
| Pilot, round 2 | `screen_v3` | sample `s2` (100 new) | `HH_PROMPT=v3 HH_PILOT_SAMPLE=s2` (default) |
| **Main run** | `screen`, `rank` | all 73,581 | none needed |

## Setup

**R** (4.6.0). Package versions are recorded in `renv.lock`. From the repository root:

```r
renv::restore()
```

**Python 3**, standard library only, for the figures. Figure S1 also needs Google Chrome to export
PDF and PNG.

**API keys.** Create a file named `.Renviron` in the repository root. It is ignored by git; never
commit it.

```
ENTREZ_KEY=...           # NCBI (PubMed)
Elsevier_API=...         # Scopus
ANTHROPIC_API_KEY=...    # Claude
HH_BOX_DIR=...           # optional: folder for outputs
```

- Scopus returns abstracts only from a subscribing institution's network or VPN.
- Outputs are written to `<HH_BOX_DIR>/Literature search/`, which must already exist. If
  `HH_BOX_DIR` is not set, they go to `pipeline_output/` in the repository, which is created
  automatically and ignored by git. Script headers call this folder "Box".

## Running the code

Run every script from the repository root, in the order below. Each script's header lists its
inputs, outputs, and options.

```bash
# 1. Search. 01 is already done; its result is in data/search/
Rscript 1-search/02_build_search.R
Rscript 1-search/03_search_pubmed.R
Rscript 1-search/04_search_scopus.R
Rscript 1-search/05_deduplicate.R

# 2a. Pilot, round 2. After 01, an author fills in pilot_hand_screen_s2.xlsx
Rscript 2-screening-ranking/pilot/01_pilot_screen.R
Rscript 2-screening-ranking/pilot/02_pilot_compare.R
Rscript 2-screening-ranking/pilot/03_pilot_accuracy.R

# 2b. Main run. Re-run 01 and 02 until all batches are collected
Rscript 2-screening-ranking/main/01_screen.R
Rscript 2-screening-ranking/main/02_rank.R
HH_RERANK_RUN=earth_2026-10-12   Rscript 2-screening-ranking/main/03_rerank_revised_rows.R
HH_RERANK_RUN=plastic_2026-10-12 Rscript 2-screening-ranking/main/03_rerank_revised_rows.R

# 3. Figures (each script runs on its own)
python3 3-figures/figure1.py
```

## What can be reproduced

- **Figures:** fully, from the files in this repository.
- **Search:** the exact query strings are in `data/search/single_search_queries.txt`. Re-running them
  later will return different counts because both databases are updated continuously.
- **Screening and ranking:** the prompts, model names, and settings are fixed, but language model
  output is not deterministic, so individual decisions can differ between runs.

## Models

| Use | Model | Effort setting |
|---|---|---|
| Screening and ranking | Claude Sonnet 5.5 (`claude-sonnet-5-5`) | low |
| Records with no valid response from Sonnet | Claude Opus 5.5 (`claude-opus-5-5`) | medium |

The AI saw only title, abstract, author keywords, journal, year, and publication type; no full
texts. 36 records gave no valid response from either model. All were animal, cell-culture, or
laboratory pathogen studies and were excluded; they are listed in
`data/screening/screen_no_response.csv`.

The code was written with assistance from Claude (Anthropic).

