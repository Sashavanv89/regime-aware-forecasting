# Stage 3: Compute FP&A metrics, dollar impact, and 16:9 slide figures
library(tidyverse)
library(lubridate)
library(forecast)
library(scales)

panel_flagged <- readRDS("data/panel_flagged.rds")
backtest_df   <- readRDS("data/backtest_forecasts.rds")

# Pretty labels & consistent executive color palette
series_labels <- c(
  "MRTS_44000_SM_SA"  = "Retail Sales (SA)",
  "MWTS_42_SM_SA"     = "Wholesale Sales (SA)",
  "MRTS_44000_SM_NSA" = "Retail Sales (NSA Control)"
)

policy_labels <- c(
  "baseline_full_history" = "Baseline (Full History)",
  "hard_window_reset"     = "Hard Window Reset",
  "adaptive_weighting"    = "Adaptive Weighting"
)

policy_colors <- c(
  "Baseline (Full History)" = "#6B7280",
  "Hard Window Reset"       = "#D97706",
  "Adaptive Weighting"      = "#0F766E"
)

theme_exec <- theme_minimal(base_size = 12) +
  theme(
    plot.title       = element_text(face = "bold", size = 14, color = "#111827"),
    plot.subtitle    = element_text(size = 10.5, color = "#4B5563", margin = margin(b = 10)),
    plot.caption     = element_text(size = 8.5, color = "#6B7280", hjust = 0),
    strip.text       = element_text(face = "bold", size = 11, color = "#1F2937"),
    panel.grid.minor = element_blank(),
    legend.position  = "top",
    legend.title     = element_blank()
  )

# Helper: compute FP&A metrics + error avoided vs. baseline
summarize_policies <- function(df, window_label) {
  raw_stats <- df %>%
    group_by(series_id, policy, horizon) %>%
    summarise(
      window              = window_label,
      n_forecasts         = n(),
      mape_pct            = mean(abs_pct_error),
      mpe_bias_pct        = mean(pct_error),
      mae_millions        = mean(abs_error),
      cum_abs_err_billions = sum(abs_error) / 1000,
      cum_signed_err_billions = sum(error) / 1000,
      .groups             = "drop"
    )
  
  base_ref <- raw_stats %>%
    filter(policy == "baseline_full_history") %>%
    select(
      series_id,
      horizon,
      base_mape     = mape_pct,
      base_cum_abs  = cum_abs_err_billions
    )
  
  raw_stats %>%
    left_join(base_ref, by = c("series_id", "horizon")) %>%
    mutate(
      series_name             = recode(series_id, !!!series_labels),
      policy_name             = recode(policy, !!!policy_labels),
      mape_diff_pp            = mape_pct - base_mape,
      err_avoided_billions    = base_cum_abs - cum_abs_err_billions,
      err_reduction_pct       = if_else(base_cum_abs > 0, (err_avoided_billions / base_cum_abs) * 100, 0)
    ) %>%
    select(
      window, series_id, series_name, policy, policy_name, horizon, n_forecasts,
      mape_pct, mape_diff_pp, mpe_bias_pct, mae_millions,
      cum_abs_err_billions, err_avoided_billions, err_reduction_pct,
      cum_signed_err_billions
    ) %>%
    arrange(series_id, horizon, policy)
}

# 1. Compute Full Post-Break & Acute 24-Month Recovery tables
summary_full_post <- backtest_df %>%
  filter(origin_date >= as.Date("2020-04-01")) %>%
  summarize_policies("Post-Break Full (2020-04 to 2026-09)")

summary_acute_24m <- backtest_df %>%
  filter(origin_date >= as.Date("2020-04-01"), origin_date <= as.Date("2022-03-01")) %>%
  summarize_policies("Acute Recovery 24m (2020-04 to 2022-03)")

# Export CSV artifacts
write_csv(summary_full_post, "artifacts/policy_comparison.csv")
write_csv(summary_acute_24m, "artifacts/policy_comparison_acute_24m.csv")

# Print clean Console readouts for both SA series
cat("\n=== FULL POST-BREAK SUMMARY (SA SERIES) ===\n")
summary_full_post %>%
  filter(series_id != "MRTS_44000_SM_NSA") %>%
  select(series_id, horizon, policy, mape_pct, mape_diff_pp, mpe_bias_pct, err_avoided_billions) %>%
  mutate(across(where(is.numeric), ~ round(.x, 2))) %>%
  print(n = 30, width = Inf)

cat("\n=== ACUTE 24-MONTH RECOVERY SUMMARY (2020-04 to 2022-03, SA SERIES) ===\n")
summary_acute_24m %>%
  filter(series_id != "MRTS_44000_SM_NSA") %>%
  select(series_id, horizon, policy, mape_pct, mape_diff_pp, mpe_bias_pct, err_avoided_billions) %>%
  mutate(across(where(is.numeric), ~ round(.x, 2))) %>%
  print(n = 30, width = Inf)

# 2. Figure 1: Regime Timeline (Slide 2)
fig1_df <- panel_flagged %>%
  mutate(
    series_name = factor(recode(series_id, !!!series_labels), levels = unname(series_labels)),
    value_b     = value / 1000
  )

break_lines <- fig1_df %>%
  filter(is_break_month) %>%
  distinct(series_name, break_date)

p1 <- ggplot(fig1_df, aes(x = date, y = value_b)) +
  geom_line(color = "#1F2937", linewidth = 0.85) +
  geom_vline(
    data = break_lines,
    aes(xintercept = break_date),
    color = "#DC2626", linetype = "dashed", linewidth = 0.8
  ) +
  facet_wrap(~ series_name, scales = "free_y", ncol = 3) +
  scale_y_continuous(labels = label_dollar(suffix = "B", accuracy = 1)) +
  scale_x_date(date_breaks = "2 years", date_labels = "%Y") +
  labs(
    title    = "MODWT-RLT Persistent Break Triggers Across U.S. Census EITS Series",
    subtitle = "Red dashed line marks locked Haar persistent alarm (2020-04-01); NSA control recorded 0 false alarms",
    x        = NULL,
    y        = "Monthly Sales ($ Billions)",
    caption  = "Source: U.S. Census Bureau EITS cached panel (2018-01 to 2026-10) & fpa-wavelet-variance-diagnostics Haar monitor."
  ) +
  theme_exec

ggsave("artifacts/fig1_regime_timeline.png", p1, width = 12, height = 4.8, dpi = 300, bg = "white")

# 3. Figure 2: Policy MAPE Comparison Across Horizons (Slide 4)
fig2_df <- summary_full_post %>%
  filter(series_id != "MRTS_44000_SM_NSA") %>%
  mutate(
    horizon_lbl = factor(paste0(horizon, "-Mo"), levels = c("1-Mo", "3-Mo", "6-Mo", "12-Mo")),
    policy_name = factor(policy_name, levels = names(policy_colors))
  )

p2 <- ggplot(fig2_df, aes(x = horizon_lbl, y = mape_pct, fill = policy_name)) +
  geom_col(position = position_dodge(width = 0.78), width = 0.7) +
  geom_text(
    aes(label = sprintf("%.1f%%", mape_pct)),
    position = position_dodge(width = 0.78),
    vjust = -0.4, size = 3.1, color = "#1F2937"
  ) +
  facet_wrap(~ series_name, ncol = 2) +
  scale_fill_manual(values = policy_colors) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.14)), labels = label_percent(scale = 1)) +
  labs(
    title    = "Out-of-Sample Forecast Error (MAPE) by Policy and Horizon",
    subtitle = "Post-break walk-forward backtest (origins 2020-04 through 2026-09); lower is better",
    x        = "Forecast Horizon",
    y        = "Mean Absolute Percentage Error (MAPE)",
    caption  = "Note: All policies are strictly causal and identical prior to 2020-04-01."
  ) +
  theme_exec

ggsave("artifacts/fig2_policy_mape_comparison.png", p2, width = 11.5, height = 5.2, dpi = 300, bg = "white")

# 4. Figure 3: Cumulative Absolute Dollar Error Over Time (h = 6, Slide 4/5)
fig3_df <- backtest_df %>%
  filter(
    series_id != "MRTS_44000_SM_NSA",
    horizon == 6L,
    origin_date >= as.Date("2020-04-01")
  ) %>%
  arrange(series_id, policy, origin_date) %>%
  group_by(series_id, policy) %>%
  mutate(cum_abs_err_b = cumsum(abs_error) / 1000) %>%
  ungroup() %>%
  mutate(
    series_name = recode(series_id, !!!series_labels),
    policy_name = factor(recode(policy, !!!policy_labels), levels = names(policy_colors))
  )

p3 <- ggplot(fig3_df, aes(x = origin_date, y = cum_abs_err_b, color = policy_name)) +
  geom_line(linewidth = 1.05) +
  facet_wrap(~ series_name, scales = "free_y", ncol = 2) +
  scale_color_manual(values = policy_colors) +
  scale_y_continuous(labels = label_dollar(suffix = "B", accuracy = 1)) +
  scale_x_date(date_breaks = "1 year", date_labels = "%Y") +
  labs(
    title    = "Cumulative Absolute Dollar Error on 6-Month Forecasts (Post-Break)",
    subtitle = "Running sum of |Forecast - Actual| across monthly forecast cycles starting 2020-04",
    x        = "Forecast Origin Date",
    y        = "Cumulative Absolute Error ($ Billions)",
    caption  = "Source: Strictly causal walk-forward backtest on U.S. Census EITS SA series (h = 6 months)."
  ) +
  theme_exec

ggsave("artifacts/fig3_cumulative_dollar_error.png", p3, width = 11.5, height = 5.0, dpi = 300, bg = "white")

# 5. Figure 4: Live 12-Month Forward Projection (Nov 2026 - Oct 2027, Slide 5)
fwd_list <- list()
hist_list <- list()

for (sid in c("MRTS_44000_SM_SA", "MWTS_42_SM_SA")) {
  df_s <- panel_flagged %>%
    filter(series_id == sid) %>%
    arrange(date)
  
  last_date <- max(df_s$date)
  fut_dates <- seq.Date(from = last_date %m+% months(1), by = "month", length.out = 12)
  
  # Adaptive policy forward projection with 80% and 95% intervals
  fit_adapt <- forecast::holt(
    df_s$value, h = 12, damped = TRUE,
    alpha = 0.75, beta = 0.05, phi = 0.82, level = c(80, 95)
  )
  
  # Baseline full-history point projection for visual reference
  fit_base <- forecast::holt(df_s$value, h = 12, damped = TRUE)
  
  hist_list[[sid]] <- df_s %>%
    filter(date >= as.Date("2023-01-01")) %>%
    transmute(
      series_name = recode(series_id, !!!series_labels),
      date        = date,
      actual_b    = value / 1000
    )
  
  fwd_list[[sid]] <- tibble(
    series_name = recode(sid, !!!series_labels),
    date        = fut_dates,
    adapt_b     = as.numeric(fit_adapt$mean) / 1000,
    lo80_b      = as.numeric(fit_adapt$lower[, "80%"]) / 1000,
    hi80_b      = as.numeric(fit_adapt$upper[, "80%"]) / 1000,
    lo95_b      = as.numeric(fit_adapt$lower[, "95%"]) / 1000,
    hi95_b      = as.numeric(fit_adapt$upper[, "95%"]) / 1000,
    base_b      = as.numeric(fit_base$mean) / 1000
  )
}

hist_df <- bind_rows(hist_list)
fwd_df  <- bind_rows(fwd_list)

write_csv(fwd_df, "artifacts/forward_12m_projection.csv")

p4 <- ggplot() +
  geom_ribbon(data = fwd_df, aes(x = date, ymin = lo95_b, ymax = hi95_b), fill = "#0F766E", alpha = 0.14) +
  geom_ribbon(data = fwd_df, aes(x = date, ymin = lo80_b, ymax = hi80_b), fill = "#0F766E", alpha = 0.25) +
  geom_line(data = hist_df, aes(x = date, y = actual_b), color = "#111827", linewidth = 0.95) +
  geom_line(data = fwd_df, aes(x = date, y = base_b, linetype = "Baseline (Full History)"), color = "#6B7280", linewidth = 0.85) +
  geom_line(data = fwd_df, aes(x = date, y = adapt_b, linetype = "Adaptive Weighting"), color = "#0F766E", linewidth = 1.05) +
  facet_wrap(~ series_name, scales = "free_y", ncol = 2) +
  scale_linetype_manual(values = c("Adaptive Weighting" = "solid", "Baseline (Full History)" = "dashed")) +
  scale_y_continuous(labels = label_dollar(suffix = "B", accuracy = 1)) +
  scale_x_date(date_breaks = "1 year", date_labels = "%Y") +
  labs(
    title    = "Updated 12-Month Forward Outlook (Nov 2026 - Oct 2027)",
    subtitle = "Adaptive Damped Holt point forecast with 80% / 95% intervals vs. Baseline full-history trajectory",
    x        = NULL,
    y        = "Monthly Sales ($ Billions)",
    caption  = "Note: Actuals shown from 2023-01 through 2026-10 for visual focus; full panel used for estimation."
  ) +
  theme_exec

ggsave("artifacts/fig4_forward_12m_projection.png", p4, width = 11.5, height = 5.0, dpi = 300, bg = "white")

cat("\nSaved all CSV tables and 4 PNG figures into artifacts/:\n")
print(list.files("artifacts"))