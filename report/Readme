# regime-aware-forecasting

**Closing the Detect → Decide → Forecast Loop in R and Quarto**

A strictly causal, walk-forward backtest and executive briefing workflow that pairs MODWT-RLT structural break detection with explicit monthly forecasting recovery policies on U.S. Census Bureau EITS macroeconomic series.

**[View Executive Briefing Deck (PDF)](report/executive_briefing.pdf)** · **[Download PDF](https://raw.githubusercontent.com/Sashavanv89/regime-aware-forecasting/main/report/executive_briefing.pdf)** · **[Full Post-Break Metrics (CSV)](artifacts/policy_comparison.csv)** · **[Acute 24-Mo Recovery Metrics (CSV)](artifacts/policy_comparison_acute_24m.csv)**

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Business Problem & Core Takeaway](#business-problem--core-takeaway)
3. [Data & Regime Signal Alignment](#data--regime-signal-alignment)
4. [Methodology & Forecasting Policies](#methodology--forecasting-policies)
5. [Full Walk-Forward Backtest Results](#full-walk-forward-backtest-results)
6. [Visual Walkthrough](#visual-walkthrough)
7. [Executive Briefing Deck Outline](#executive-briefing-deck-outline)
8. [Operational Cadence & FP&A Governance](#operational-cadence--fpa-governance)
9. [Repository Structure](#repository-structure)
10. [Reproducibility & Environment Setup](#reproducibility--environment-setup)
11. [Methodological Notes & Trade-Offs](#methodological-notes--trade-offs)
12. [Connected Portfolio Series](#connected-portfolio-series)

---

## Executive Summary

When a revenue or macroeconomic series undergoes a structural shift, standard exponential smoothing models continue anchoring levels and trends to stale pre-break history—compounding forecast bias across quarterly and annual budget cycles.

This companion repository operationalizes the locked Haar MODWT-RLT regime alarms from [`fpa-wavelet-variance-diagnostics`](https://github.com/Sashavanv89/fpa-wavelet-variance-diagnostics) into three explicit monthly forecasting policies evaluated across **2,754 strictly causal out-of-sample forecasts** (`2020-01` through `2026-09` origins; horizons `h = 1, 3, 6, 12` months):

* **Wholesale Sales (SA) — Acute 24-Month Recovery (`h = 12`):** **Hard Window Reset** cuts 12-month MAPE by more than half (**20.4% → 9.73%**), virtually eliminates under-forecasting bias (**-19.0% → -0.80%**), and avoids **$1,533B** in cumulative rolling forecast error.
* **Retail Sales (SA) — Full Post-Break Window (`h = 12`):** Once post-shock growth moderates, **Adaptive Weighting** outperforms both Baseline and Hard Reset across every horizon, cutting 12-month MAPE from **6.28% → 4.86%** and avoiding **$512B** in cumulative error.
* **Zero Collateral Damage on Stable Seasonal Accounts:** On the non-seasonally adjusted control series (`MRTS_44000_SM_NSA`), the Haar monitor logged **0 persistent alarms**, resulting in **0.00 forecast divergence** across all three policies.

---

## Business Problem & Core Takeaway

Forecasting teams rarely lack statistical software; they lack a **repeatable decision rule** for the morning after a structural break occurs.

| Failure Mode | What Happens in Practice | Financial Consequence |
| :--- | :--- | :--- |
| **Passive Smoothing (Under-Reaction)** | Keeping full historical training windows after a regime shift | Persistent multi-quarter under-forecasting bias (up to **-19.0%** on 12-month horizons) |
| **Ad-Hoc Truncation (Over-Reaction)** | Manually throwing out history on seasonal spikes or one-off accounting true-ups | Short-window variance inflation and noisy 1-month close projections |

**Core Finding:** No single recovery mode dominates every post-shock phase. **Hard Window Reset** is superior during steep structural repricing where pre-break bias overwhelms estimation variance (Wholesale Sales and the acute 24-month Retail recovery), whereas **Adaptive Weighting** wins once a series stabilizes into a steadier long-run growth path (full 6.5-year Retail window).

---

## Data & Regime Signal Alignment

All experiments run on the cached 106-month **U.S. Census Bureau Economic Indicators Time Series (EITS)** panel (`2018-01-01` through `2026-10-01`, `0` missing observations, units in Millions of Dollars) paired with locked alarm metadata from `benchmark_census_summary.csv`.

| Series ID | Label | Adjustment | Monitor | Persistent Alarms | Locked Break Date (`t_idx`) | Role in Study |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `MRTS_44000_SM_SA` | Retail Sales (SA) | SA | `tool2_haar` | 26 | `2020-04-01` (`t = 27`) | Primary recovery test (shock `z = -28.72`; rebound echo `2021-04-01`, `z = +13.26`) |
| `MWTS_42_SM_SA` | Wholesale Sales (SA) | SA | `tool2_haar` | 33 | `2020-04-01` (`t = 27`) | Steep-shift recovery test (shock `z = -20.29`; rebound echo `2021-04-01`, `z = +6.18`) |
| `MRTS_44000_SM_NSA` | Retail Sales (NSA) | NSA | `tool2_haar` | 0 | `NA` | Zero-alarm control verifying no false resets on strong seasonality |

Python's 0-indexed `first_alarm_t` (`t = 0` at `2018-01-01`, `t = 24` at `2020-01-01`, `t = 27` at `2020-04-01`) is mapped deterministically to R dates in [`R/01_load_and_flags.R`](R/01_load_and_flags.R) with strict causal alignment.

---

## Methodology & Forecasting Policies

### 1. Three-State Operating Decision Rule

| Monitor State | Operational Meaning | Monthly Close Forecast Action |
| :--- | :--- | :--- |
| **Normal** | Variance and drift within historical bounds | Maintain standard **Full-History Damped Holt** baseline |
| **Watch** | Isolated one-month spike (pull-forward, audit true-up) | **Hold baseline steady**; annotate variance without refitting |
| **Persistent Signal** | Multi-month structural regime shift confirmed | Activate **Hard Window Reset** or **Adaptive Weighting** policy |

### 2. Walk-Forward Backtest Architecture

[`R/02_backtest_policies.R`](R/02_backtest_policies.R) executes a strictly causal expanding-window backtest:
* **Origin Range:** `t_idx = 24` (`2020-01-01`, matching the 82-month monitored window in `fpa-wavelet-variance-diagnostics`) stepping forward monthly through `2026-09-01`.
* **Horizons Evaluated:** `h = 1` (next-month close), `h = 3` (quarterly), `h = 6` (mid-year reforecast), and `h = 12` (annual budget), scored strictly against realized actuals on or before `2026-10-01`.
* **Zero Look-Ahead:** Every policy uses only `value[1:curr_row]` and `regime_state[curr_row]`. All three policies produce identical forecasts prior to `2020-04-01`.

### 3. Policy Specifications

1. **Baseline (`baseline_full_history`):**
   * *SA series:* Damped Holt (`forecast::holt(y_hist, h = 12, damped = TRUE)`).
   * *NSA control:* Damped Multiplicative Holt-Winters (`forecast::hw(ts_y, h = 12, seasonal = "multiplicative", damped = TRUE)`).
2. **Hard Window Reset (`hard_window_reset`):**
   * Identical to Baseline while `regime_state == "Normal"`.
   * Upon `Persistent Signal`, truncates training data strictly to `y_hist[break_row:curr_row]` with explicit small-sample guardrails:
     * `n_post < 3`: Last-value carry-forward (avoids unstable parameter fitting on 1–2 observations).
     * `3 <= n_post < 6`: Simple Exponential Smoothing (`forecast::ses`).
     * `n_post >= 6`: Damped Holt (`forecast::holt(..., damped = TRUE)`).
3. **Adaptive Weighting (`adaptive_weighting`):**
   * Retains full-history continuity without a truncation cliff, switching post-break to rapid level adaptation with conservative trend damping (`alpha = 0.75`, `beta = 0.05`, `phi = 0.82`).

### 4. FP&A Evaluation Metrics

* **MAPE (%):** Mean Absolute Percentage Error across scored origins.
* **Bias / MPE (%):** Mean Percentage Error (`(Forecast - Actual) / Actual * 100`), where negative values indicate systematic under-forecasting.
* **Cumulative Error Avoided ($B):** Reduction in cumulative absolute dollar miss (`sum(|Forecast - Actual|) / 1000`) relative to the blind Baseline policy over the same origins and horizon.

---

## Full Walk-Forward Backtest Results

### Acute 24-Month Recovery Window (`2020-04` to `2022-03`)

During the first two years following the locked April 2020 alarm, **Hard Window Reset** delivers the lowest MAPE and lowest bias on 7 of 8 series-horizon cells:

| Series | Horizon | Policy | MAPE (%) | vs. Baseline (pp) | Bias / MPE (%) | Error Avoided ($B) |
| :--- | :---: | :--- | :---: | :---: | :---: | :---: |
| **Retail Sales (SA)** | 1-Mo | Baseline (Full History) | 3.23% | — | -2.61% | — |
| | 1-Mo | **Adaptive Weighting** | **2.50%** | **-0.73** | -1.92% | **$78.4B** |
| | 1-Mo | Hard Window Reset | 2.68% | -0.55 | **-0.66%** | $57.0B |
| | 3-Mo | Baseline (Full History) | 5.64% | — | -5.25% | — |
| | 3-Mo | Adaptive Weighting | 4.18% | -1.46 | -3.65% | $166B |
| | 3-Mo | **Hard Window Reset** | **3.69%** | **-1.95** | **-1.53%** | **$237B** |
| | 6-Mo | Baseline (Full History) | 8.50% | — | -8.48% | — |
| | 6-Mo | Adaptive Weighting | 5.80% | -2.71 | -5.75% | $316B |
| | 6-Mo | **Hard Window Reset** | **5.49%** | **-3.01** | **-2.28%** | **$363B** |
| | 12-Mo | Baseline (Full History) | 13.30% | — | -13.10% | — |
| | 12-Mo | Adaptive Weighting | 9.12% | -4.17 | -9.01% | $547B |
| | 12-Mo | **Hard Window Reset** | **8.80%** | **-4.49** | **-3.17%** | **$595B** |
| **Wholesale Sales (SA)** | 1-Mo | Baseline (Full History) | 3.12% | — | -2.77% | — |
| | 1-Mo | Adaptive Weighting | 2.48% | -0.64 | -2.27% | $56.8B |
| | 1-Mo | **Hard Window Reset** | **2.16%** | **-0.96** | **-0.73%** | **$105B** |
| | 3-Mo | Baseline (Full History) | 7.14% | — | -7.14% | — |
| | 3-Mo | Adaptive Weighting | 5.39% | -1.75 | -5.39% | $197B |
| | 3-Mo | **Hard Window Reset** | **3.48%** | **-3.65** | **-1.59%** | **$470B** |
| | 6-Mo | Baseline (Full History) | 12.50% | — | -12.10% | — |
| | 6-Mo | Adaptive Weighting | 8.76% | -3.77 | -8.65% | $463B |
| | 6-Mo | **Hard Window Reset** | **5.20%** | **-7.33** | **-1.75%** | **$984B** |
| | 12-Mo | Baseline (Full History) | 20.40% | — | -19.00% | — |
| | 12-Mo | Adaptive Weighting | 13.60% | -6.75 | -13.30% | $924B |
| | 12-Mo | **Hard Window Reset** | **9.73%** | **-10.60** | **-0.80%** | **$1,533B** |

### Full Post-Break Window (`2020-04` to `2026-09`)

Over the full 6.5-year post-break horizon, a clear bias-variance split emerges between Retail and Wholesale:

| Series | Horizon | Policy | MAPE (%) | vs. Baseline (pp) | Bias / MPE (%) | Error Avoided ($B) |
| :--- | :---: | :--- | :---: | :---: | :---: | :---: |
| **Retail Sales (SA)** | 1-Mo | Baseline (Full History) | 1.50% | — | -0.88% | — |
| | 1-Mo | **Adaptive Weighting** | **1.28%** | **-0.22** | -0.73% | **$77.0B** |
| | 1-Mo | Hard Window Reset | 1.60% | +0.10 | **-0.04%** | -$66.4B |
| | 3-Mo | Baseline (Full History) | 2.46% | — | -1.86% | — |
| | 3-Mo | **Adaptive Weighting** | **2.02%** | **-0.43** | -1.50% | **$153B** |
| | 3-Mo | Hard Window Reset | 2.34% | -0.12 | **-0.30%** | $12.6B |
| | 6-Mo | Baseline (Full History) | 3.91% | — | -3.20% | — |
| | 6-Mo | **Adaptive Weighting** | **3.03%** | **-0.88** | -2.58% | **$309B** |
| | 6-Mo | Hard Window Reset | 3.53% | -0.38 | **-0.56%** | $100B |
| | 12-Mo | Baseline (Full History) | 6.28% | — | -5.41% | — |
| | 12-Mo | **Adaptive Weighting** | **4.86%** | **-1.42** | -4.55% | **$512B** |
| | 12-Mo | Hard Window Reset | 5.63% | -0.65 | **-0.86%** | $218B |
| **Wholesale Sales (SA)** | 1-Mo | Baseline (Full History) | 1.71% | — | -1.04% | — |
| | 1-Mo | Adaptive Weighting | 1.53% | -0.18 | -1.01% | $43.5B |
| | 1-Mo | **Hard Window Reset** | **1.48%** | **-0.23** | **-0.25%** | **$70.0B** |
| | 3-Mo | Baseline (Full History) | 3.62% | — | -2.80% | — |
| | 3-Mo | Adaptive Weighting | 3.04% | -0.58 | -2.46% | $209B |
| | 3-Mo | **Hard Window Reset** | **2.70%** | **-0.93** | **-0.62%** | **$354B** |
| | 6-Mo | Baseline (Full History) | 6.48% | — | -5.17% | — |
| | 6-Mo | Adaptive Weighting | 5.20% | -1.28 | -4.34% | $469B |
| | 6-Mo | **Hard Window Reset** | **4.35%** | **-2.12** | **-0.99%** | **$848B** |
| | 12-Mo | Baseline (Full History) | 10.90% | — | -9.11% | — |
| | 12-Mo | Adaptive Weighting | 8.23% | -2.70 | -7.45% | $1,042B |
| | 12-Mo | **Hard Window Reset** | **7.55%** | **-3.38** | **-0.98%** | **$1,356B** |

### Zero-Alarm Control Series (`MRTS_44000_SM_NSA`)

All three policies produced identical forecasts (`max_policy_diff = 0.00`) across the entire post-break window:
* `h = 1`: **2.43% MAPE** (`-0.83%` MPE)
* `h = 3`: **2.96% MAPE** (`-1.41%` MPE)
* `h = 6`: **3.83% MAPE** (`-2.16%` MPE)
* `h = 12`: **4.44% MAPE** (`-3.08%` MPE)

---

## Visual Walkthrough

### 1. Locked Regime Triggers vs. Seasonal Control
![Regime Timeline](artifacts/fig1_regime_timeline.png)

### 2. Out-of-Sample MAPE Across Planning Horizons
![Policy MAPE Comparison](artifacts/fig2_policy_mape_comparison.png)

### 3. Cumulative Absolute Dollar Error Over Time (`h = 6`)
![Cumulative Dollar Error](artifacts/fig3_cumulative_dollar_error.png)

### 4. Updated 12-Month Forward Outlook (`Nov 2026 – Oct 2027`)
![Forward 12-Month Projection](artifacts/fig4_forward_12m_projection.png)

---

## Executive Briefing Deck Outline

[`report/executive_briefing.pdf`](report/executive_briefing.pdf) is a dynamically compiled 7-slide, 16:9 Quarto Beamer deck that pulls all KPIs, tables, and visuals directly from `artifacts/`:

1. **Title & Executive Headline:** Business problem framing and 12-month headline MAPE/dollar savings.
2. **What Changed (Signal vs. Noise):** Regime timeline contrasting the `2020-04-01` SA breaks against the zero-alarm NSA control.
3. **The Operating Policy:** 3-state monthly close decision matrix (`Normal` / `Watch` / `Persistent Signal`) and when to use Hard Reset vs. Adaptive Weighting.
4. **Forecast Policy Comparison:** Multi-horizon out-of-sample MAPE results across 2,754 strictly causal forecasts.
5. **Cumulative Dollar Error & Acute Recovery Payoff:** Running dollar miss at `h = 6` alongside the acute 24-month `h = 12` payoff table.
6. **Updated 12-Month Forward Outlook:** Live `Nov 2026 – Oct 2027` adaptive trajectory with 80%/95% intervals and summary run-rate table.
7. **Operational Cadence & Technical Traceability:** Close +1 to Close +4 governance workflow and full cross-repository audit trail.

---

## Operational Cadence & FP&A Governance

Designed to drop directly into a monthly corporate FP&A close or public-sector budget review cycle:

1. **Close +1:** Ingest updated monthly actuals (ERP GL revenue extract or macroeconomic panel).
2. **Close +2:** Execute causal MODWT-RLT monitoring check to assign `Normal`, `Watch`, or `Persistent Signal`.
3. **Close +3:** Apply locked forecast policy; require FP&A Director sign-off before toggling a Hard Window Reset on major revenue lines.
4. **Close +4:** Publish refreshed 12-month rolling forecast, prediction intervals, and dollar variance bridge to leadership.

---

## Repository Structure

```text
regime-aware-forecasting/
├── R/
│   ├── 01_load_and_flags.R              # Loads Census EITS panel & aligns 0-indexed Haar flags
│   ├── 02_backtest_policies.R           # Causal walk-forward backtest (2,754 forecasts, 3 policies)
│   └── 03_metrics_and_plots.R           # Exports MAPE/MPE/dollar tables, 12-mo outlook & 16:9 figures
├── data/
│   ├── census_macro_panel.csv           # 106-month cached U.S. Census EITS panel (2018-01 to 2026-10)
│   └── benchmark_census_summary.csv     # Locked Haar MODWT-RLT alarm metadata
├── artifacts/
│   ├── policy_comparison.csv            # Full post-break metrics (2020-04 to 2026-09)
│   ├── policy_comparison_acute_24m.csv  # Acute 24-month recovery metrics (2020-04 to 2022-03)
│   ├── forward_12m_projection.csv       # Live 12-month adaptive vs. baseline outlook
│   ├── fig1_regime_timeline.png
│   ├── fig2_policy_mape_comparison.png
│   ├── fig3_cumulative_dollar_error.png
│   └── fig4_forward_12m_projection.png
├── report/
│   ├── executive_briefing.qmd           # Quarto Beamer source (dynamic R tables + figures)
│   └── executive_briefing.pdf           # Compiled 7-slide 16:9 executive PDF deck
├── .gitignore
├── README.md
└── regime-aware-forecasting.Rproj
```

*(Intermediate `.rds` cache files generated during Stages 1–2 are intentionally gitignored and rebuild cleanly from the versioned CSVs.)*

---

## Reproducibility & Environment Setup

### Prerequisites
* **R (≥ 4.2)** with packages: `tidyverse`, `lubridate`, `forecast`, `scales`, `knitr`
* **Quarto CLI** and a LaTeX distribution (e.g., **TinyTeX**) for compiling the Beamer PDF deck

### Install Dependencies
```r
pkgs <- c("tidyverse", "lubridate", "forecast", "scales", "knitr")
missing_pkgs <- pkgs[!pkgs %in% installed.packages()[, "Package"]]
if (length(missing_pkgs) > 0) install.packages(missing_pkgs)
```

### Run End-to-End Pipeline
From the project root in R:
```r
source("R/01_load_and_flags.R")
source("R/02_backtest_policies.R")
source("R/03_metrics_and_plots.R")
quarto::quarto_render("report/executive_briefing.qmd")
```

---

## Methodological Notes & Trade-Offs

* **Damping Warm-Up After Truncation:** Immediately following a Hard Window Reset (months 6–9 post-break), `forecast::ets` requires at least 10 observations to estimate a damping parameter `phi` and automatically falls back to undamped Holt until month 10. This is expected behavior and reflects real-world small-sample constraints after truncation.
* **Fixed vs. Tuned Adaptive Hyperparameters:** The Adaptive Weighting policy uses deliberately transparent, interpretable parameters (`alpha = 0.75`, `beta = 0.05`, `phi = 0.82`) rather than rolling cross-validated grid search to prevent overfitting to a single macroeconomic regime shift.
* **Single-Break vs. Multi-Break Policies:** This implementation anchors Hard Window Reset to the initial locked persistent alarm (`2020-04-01`). Extending the framework to multi-regime environments would pair a decay/cooldown timer with automated transition from Hard Reset back to Adaptive Weighting once post-break volatility normalizes.

---

## Connected Portfolio Series

This repository is Part 3 of an end-to-end quantitative FP&A architecture:

1. **Theory & Signal Extraction:** [`Sashavanv89/harmonic-statistical-synthesis`](https://github.com/Sashavanv89/harmonic-statistical-synthesis) — DFT low-pass smoothing and Realized Laplace Transform volatility estimation.
2. **Time-Localized Regime Detection:** [`Sashavanv89/fpa-wavelet-variance-diagnostics`](https://github.com/Sashavanv89/fpa-wavelet-variance-diagnostics) — Causal MODWT-RLT variance-shift detection validated (`73/73` `pytest` checks) against R `waveslim`.
3. **Regime-Aware Forecast Recovery & Executive Deck:** `Sashavanv89/regime-aware-forecasting` *(this repository)* — Causal walk-forward recovery backtest and executive Beamer PDF briefing.
4. **Driver-Based Revenue Forecasting:** [`Sashavanv89/driver-based-revenue-forecasting`](https://github.com/Sashavanv89/driver-based-revenue-forecasting) — R and Quarto monthly revenue forecasting pipeline.

---

## Author

**Alexander Van Voorhis, MBA, MS Data Analytics**