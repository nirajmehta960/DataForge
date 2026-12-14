# Phase 8: AI/ML

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started (after Phase 6) | To be assigned | No fixed date | Phase 5 warehouse (features); Phase 4 planted-anomaly labels |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Build forecasting, risk and anomaly models on warehouse features, and write their predictions back to the warehouse for the dashboards. Work on this phase starts only after Phase 6 is complete.

## Who does what

Each model is led by its domain lead:

| Supply chain lead (supply chain + platform) | Finance lead | Procurement lead |
|---|---|---|
| Demand forecasting; late-delivery risk at order time; safety-stock and reorder optimization (OR-Tools); ML platform (tracking, CI gates) | Cash and spend forecasting; invoice anomaly detection (with the procurement lead) | Supplier risk scoring; invoice anomaly detection (with the finance lead) |

## Built in during Phases 0–6

These are designed in now so this phase doesn't need rework:
- timestamps that show what was known at each point in time, for point-in-time features
- planted-anomaly labels from Phase 4, as ground truth for anomaly detection
- a reserved `ml` schema for features and predictions
- train/test splits by date, never random

## Scope and deliverables

| Model | Domain | Notes |
|---|---|---|
| Demand forecasting (item or category × market, weekly) | Supply chain | Baselines first (naive, moving average); report MAE/RMSE/WAPE |
| Late-delivery risk at order time | Supply chain | Only features known at order time; no actual shipping days, `Late_delivery_risk` or other post-shipment fields (leakage) |
| Supplier risk scoring | Procurement | Operational risk only: on-time, quality, price volatility, concentration |
| Invoice anomaly detection | Procurement / finance | Evaluated against the planted-anomaly labels |
| Cash and spend forecasting | Finance | From GL and AP history |
| Safety-stock and reorder optimization | Supply chain | OR-Tools; service level vs holding and shortage cost |

Tooling:
- MLflow tracking and model registry
- Optuna tuning
- SHAP explanations
- a CI job that blocks a model when its metrics fall below thresholds

## Exit criteria

_Defined when the phase is scoped._

## Detailed plan

_To be written when the phase starts._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **Leakage control and date-based splits**, from the research PDF's ML governance standard.
- **Planted anomalies with labels.** Real procurement data rarely has ground truth; here every anomaly is known, so detection can be measured properly.
- **Synthetic-data caveat.** Models trained on synthetic data show method, not real-world findings, and their write-ups must say so.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and open questions

_Record ML questions here._
