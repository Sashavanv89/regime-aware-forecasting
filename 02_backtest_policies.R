# Stage 2: Strictly causal walk-forward backtest of 3 forecasting policies
library(tidyverse)
library(lubridate)
library(forecast)

panel_flagged <- readRDS("data/panel_flagged.rds")

# Backtest configuration
start_t_idx <- 24L                  # 2020-01-01 (matches 82-month monitored window)
horizons    <- c(1L, 3L, 6L, 12L)   # Next month, quarter, half-year, full year
max_h       <- max(horizons)

# Helper: safe Damped Holt / Holt-Winters forecast vector of length max_h
fit_baseline <- function(y_hist, adjustment, h) {
  if (adjustment == "NSA") {
    ts_y <- ts(y_hist, frequency = 12)
    fit <- tryCatch(
      forecast::hw(ts_y, h = h, seasonal = "multiplicative", damped = TRUE),
      error = function(e) forecast::hw(ts_y, h = h, seasonal = "additive", damped = TRUE)
    )
  } else {
    fit <- tryCatch(
      forecast::holt(y_hist, h = h, damped = TRUE),
      error = function(e) forecast::ses(y_hist, h = h)
    )
  }
  as.numeric(fit$mean)
}

fit_hard_reset <- function(y_hist, adjustment, regime_state, break_row, curr_row, h) {
  if (regime_state == "Normal") {
    return(fit_baseline(y_hist, adjustment, h))
  }
  
  y_post <- y_hist[break_row:curr_row]
  n_post <- length(y_post)
  
  # Direct last-value carry-forward for n_post < 3 avoids forecast::naive() failing on length 1
  if (n_post < 3L) {
    return(rep(tail(y_post, 1), h))
  } else if (n_post < 6L) {
    fit <- tryCatch(
      forecast::ses(y_post, h = h),
      error = function(e) NULL
    )
  } else {
    fit <- tryCatch(
      forecast::holt(y_post, h = h, damped = TRUE),
      error = function(e) tryCatch(forecast::ses(y_post, h = h), error = function(e2) NULL)
    )
  }
  
  if (is.null(fit)) {
    return(rep(tail(y_post, 1), h))
  }
  as.numeric(fit$mean)
}

fit_adaptive <- function(y_hist, adjustment, regime_state, h) {
  if (regime_state == "Normal") {
    return(fit_baseline(y_hist, adjustment, h))
  }
  
  # Fast level forgetting (alpha = 0.75) + damped conservative slope (beta = 0.05, phi = 0.82)
  fit <- tryCatch(
    forecast::holt(y_hist, h = h, damped = TRUE, alpha = 0.75, beta = 0.05, phi = 0.82),
    error = function(e) forecast::ses(y_hist, h = h, alpha = 0.75)
  )
  as.numeric(fit$mean)
}

# Run walk-forward loop across all 3 series
series_list <- unique(panel_flagged$series_id)
results_list <- list()
k <- 1L

for (sid in series_list) {
  df_s <- panel_flagged %>%
    filter(series_id == sid) %>%
    arrange(date)
  
  adj       <- df_s$adjustment[1]
  lbl       <- df_s$label[1]
  units_str <- df_s$units[1]
  n_total   <- nrow(df_s)
  break_row <- if (any(df_s$is_break_month)) which(df_s$is_break_month)[1] else NA_integer_
  
  origin_rows <- which(df_s$t_idx >= start_t_idx & df_s$t_idx < (n_total - 1L))
  
  for (curr_row in origin_rows) {
    y_hist       <- df_s$value[1:curr_row]
    origin_date  <- df_s$date[curr_row]
    origin_t_idx <- df_s$t_idx[curr_row]
    reg_state    <- df_s$regime_state[curr_row]
    
    fc_map <- list(
      baseline_full_history = fit_baseline(y_hist, adj, max_h),
      hard_window_reset     = fit_hard_reset(y_hist, adj, reg_state, break_row, curr_row, max_h),
      adaptive_weighting    = fit_adaptive(y_hist, adj, reg_state, max_h)
    )
    
    valid_h <- horizons[(curr_row + horizons) <= n_total]
    
    for (pol in names(fc_map)) {
      target_rows <- curr_row + valid_h
      preds       <- fc_map[[pol]][valid_h]
      actuals     <- df_s$value[target_rows]
      errs        <- preds - actuals  # (+) over-forecast, (-) under-forecast
      
      results_list[[k]] <- tibble(
        series_id     = sid,
        label         = lbl,
        adjustment    = adj,
        units         = units_str,
        policy        = pol,
        origin_date   = origin_date,
        origin_t_idx  = origin_t_idx,
        regime_state  = reg_state,
        horizon       = valid_h,
        target_date   = df_s$date[target_rows],
        actual        = actuals,
        forecast      = preds,
        error         = errs,
        abs_error     = abs(errs),
        pct_error     = (errs / actuals) * 100,
        abs_pct_error = abs((errs / actuals) * 100)
      )
      k <- k + 1L
    }
  }
}

backtest_df <- bind_rows(results_list)

# 1. Sanity checks
cat("Total scored forecast rows:", nrow(backtest_df), "\n")
cat("Missing forecasts:", sum(is.na(backtest_df$forecast)), "\n\n")

# Confirm zero-false-reset parity on NSA control
nsa_spread <- backtest_df %>%
  filter(series_id == "MRTS_44000_SM_NSA") %>%
  group_by(origin_date, horizon) %>%
  summarise(max_diff = max(forecast) - min(forecast), .groups = "drop") %>%
  summarise(max_policy_diff = max(max_diff)) %>%
  pull(max_policy_diff)

cat("Max forecast difference across policies on NSA control:", nsa_spread, "\n\n")

# 2. Quick post-break MAPE preview (origins >= 2020-04-01)
cat("Post-Break MAPE (%) Preview (Origins >= 2020-04-01):\n")
mape_preview <- backtest_df %>%
  filter(origin_date >= as.Date("2020-04-01")) %>%
  group_by(series_id, policy, horizon) %>%
  summarise(
    mape = round(mean(abs_pct_error), 2),
    mpe  = round(mean(pct_error), 2),
    .groups = "drop"
  ) %>%
  pivot_wider(names_from = horizon, values_from = mape, names_prefix = "h")

print(mape_preview, n = 20, width = Inf)

# 3. Save for Stage 3
saveRDS(backtest_df, "data/backtest_forecasts.rds")
cat("\nSaved: data/backtest_forecasts.rds\n")