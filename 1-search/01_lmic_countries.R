# 1-search/01_lmic_countries.R
# Downloads the current World Bank income classification and writes the LMIC country list
# (low, lower-middle, upper-middle income) whose names are added to the
# LMIC terms of the search (concept D). Classification is as of the time of the search.
# Output: data/search/lmic_countries.csv
# Run:  Rscript 1-search/01_lmic_countries.R

source("0-config.R")

resp <- request("https://api.worldbank.org/v2/country") |>
  req_url_query(format = "json", per_page = 400) |>
  req_perform() |>
  resp_body_json()

wb <- map_dfr(resp[[2]], \(x) tibble(
  iso3         = x$id,
  wb_name      = x$name,
  income_level = x$incomeLevel$value,
  region       = x$region$value
))

lmic <- wb |>
  filter(income_level %in% c("Low income", "Lower middle income", "Upper middle income"))

# Search-friendly names: World Bank names reordered, plus common alternates.
# Separated by "; ". Edit here if a country needs another spelling.
alt_names <- c(
  "Congo, Dem. Rep."             = "Democratic Republic of the Congo; DR Congo; DRC; Zaire",
  "Congo, Rep."                  = "Republic of the Congo; Congo-Brazzaville",
  "Cote d'Ivoire"                = "Cote d'Ivoire; Côte d'Ivoire; Ivory Coast",
  "Egypt, Arab Rep."             = "Egypt",
  "Gambia, The"                  = "Gambia",
  "Iran, Islamic Rep."           = "Iran",
  "Kyrgyz Republic"              = "Kyrgyzstan; Kyrgyz Republic",
  "Lao PDR"                      = "Laos; Lao PDR; Lao People's Democratic Republic",
  "Micronesia, Fed. Sts."        = "Micronesia",
  "Korea, Dem. People's Rep."    = "North Korea; Democratic People's Republic of Korea",
  "St. Lucia"                    = "Saint Lucia; St Lucia",
  "St. Vincent and the Grenadines" = "Saint Vincent; St Vincent",
  "Somalia, Fed. Rep."           = "Somalia",
  "Syrian Arab Republic"         = "Syria",
  "Turkiye"                      = "Turkey; Türkiye; Turkiye",
  "Venezuela, RB"                = "Venezuela",
  "Viet Nam"                     = "Vietnam; Viet Nam",
  "Yemen, Rep."                  = "Yemen",
  "West Bank and Gaza"           = "Palestine; West Bank; Gaza",
  "Cabo Verde"                   = "Cabo Verde; Cape Verde",
  "Eswatini"                     = "Eswatini; Swaziland",
  "Timor-Leste"                  = "Timor-Leste; East Timor",
  "Sao Tome and Principe"        = "Sao Tome; São Tomé",
  "Bosnia and Herzegovina"       = "Bosnia",
  "Papua New Guinea"             = "Papua New Guinea",
  "North Macedonia"              = "North Macedonia; Macedonia"
)

lmic <- lmic |>
  mutate(
    search_names     = coalesce(alt_names[wb_name], wb_name),
    wb_fetch_date    = format(Sys.Date())
  ) |>
  arrange(wb_name)

write_csv(lmic, file.path(DATA_SEARCH, "lmic_countries.csv"))
cat("Wrote", nrow(lmic), "LMICs:\n")
print(count(lmic, income_level))
