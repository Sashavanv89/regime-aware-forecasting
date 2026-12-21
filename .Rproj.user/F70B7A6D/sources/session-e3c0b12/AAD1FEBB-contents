# Stage 1: Load Census EITS panel & align locked MODWT-RLT (Haar) alarm flags
library(tidyverse)
library(lubridate)

target_series <- c(
  "MRTS_44000_SM_SA",
  "MWTS_42_SM_SA",
  "MRTS_44000_SM_NSA"
)

# 1. Read raw CSVs
panel_raw <- readr::read_csv("data/census_macro_panel.csv", show_col_types = FALSE)
summary_raw <- readr::read_csv("data/benchmark_census_summary.csv", show_col_types = FALSE)

# Quick audit of available series & model labels
cat("All series in panel:\n")
print(unique(panel_raw$series_id))
cat("\nAll model labels in summary:\n")
print(unique(summary_raw$model))

# 2. Extract locked Haar monitor alarm metadata for target series
haar_flags <- summary_raw %>%
  filter(
    series_id %in% target_series,
    str_detect(tolower(model), "haar")
  ) %>%
  select(
    series_id,
    monitor_model = model,
    monitored_months,
    alarms_total,
    first_alarm_t
  )

cat("\nLocked Haar flags extracted:\n")
print(haar_flags)

# 3. Align 0-indexed Python t_idx with R dates (strictly causal)
panel_flagged <- panel_raw %>%
  filter(series_id %in% target_series) %>%
  arrange(series_id, date) %>%
  group_by(series_id) %>%
  mutate(
    t_idx = row_number() - 1L,
    n_obs = n()
  ) %>%
  ungroup() %>%
  left_join(haar_flags, by = "series_id") %>%
  group_by(series_id) %>%
  mutate(
    has_persistent_break = !is.na(first_alarm_t) & alarms_total > 0,
    break_date = if_else(
      has_persistent_break,
      date[match(first_alarm_t, t_idx)],
      as.Date(NA)
    ),
    is_break_month = has_persistent_break & (t_idx == first_alarm_t),
    regime_state = case_when(
      !has_persistent_break ~ "Normal",
      t_idx < first_alarm_t ~ "Normal",
      TRUE                  ~ "Persistent Signal"
    )
  ) %>%
  ungroup()

# 4. Verify alignment table before saving
alignment_check <- panel_flagged %>%
  group_by(series_id, label, adjustment, units, monitor_model, alarms_total, first_alarm_t, break_date) %>%
  summarise(
    start_date   = min(date),
    end_date     = max(date),
    total_months = n(),
    missing_obs  = sum(was_missing | is.na(value)),
    .groups      = "drop"
  )

cat("\nStage 1 Alignment Verification:\n")
print(alignment_check, width = Inf)

# 5. Save clean RDS artifact for Stage 2
saveRDS(panel_flagged, "data/panel_flagged.rds")
cat("\nSaved: data/panel_flagged.rds\n")