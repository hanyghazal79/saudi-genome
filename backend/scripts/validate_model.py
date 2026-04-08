#!/usr/bin/env python
"""
Model Validation Script for Saudi Genome Platform
Computes C-index, time‑dependent AUC, Brier score, calibration slope, and decision curve analysis.
Outputs a validation report (JSON + Markdown).
"""

import pandas as pd
import numpy as np
import json
from pathlib import Path
from sklearn.isotonic import IsotonicRegression
from sklearn.metrics import roc_auc_score, brier_score_loss
from sksurv.metrics import concordance_index_censored, cumulative_dynamic_auc
from sksurv.util import Surv
import matplotlib.pyplot as plt

# Import the validation function from the risk module
from core.analysis.risk_stratification import validate_model, cox_model

# ----------------------------------------------------------------------------
# Configuration
# ----------------------------------------------------------------------------
VALIDATION_DATA_PATH = Path("data/validation_cohort.csv")
OUTPUT_REPORT_PATH = Path("reports/validation_report.md")
OUTPUT_METRICS_JSON = Path("reports/validation_metrics.json")
PLOT_PATH = Path("reports/calibration_plot.png")

# ----------------------------------------------------------------------------
# Load and prepare validation data
# ----------------------------------------------------------------------------
df = pd.read_csv(VALIDATION_DATA_PATH)
df['event'] = df['event'].astype(bool)
# Required columns: 'duration', 'event', plus all features used in the model
# (e.g., 'high_risk_gene', 'moderate_risk_gene', 'tme_cold', 'log_ctdna_vaf', 'age', 'stage')
print(f"Loaded {len(df)} validation samples")

# ----------------------------------------------------------------------------
# Compute predicted risk scores (linear predictor) using the loaded Cox model
# ----------------------------------------------------------------------------
# The cox_model is already loaded from risk_stratification.py
# It expects a DataFrame with the same feature columns.
features = [col for col in df.columns if col not in ['duration', 'event']]
X = df[features]
# predict_partial_hazard returns exp(η)
risk_scores = cox_model.model.predict_partial_hazard(X).values
# Linear predictor η = log(risk_score)
lp = np.log(risk_scores)

# ----------------------------------------------------------------------------
# Validation metrics using sksurv (via the module's validate_model)
# ----------------------------------------------------------------------------
try:
    metrics = validate_model(df, cox_model.model)
except AttributeError as e:
    print("ERROR: The loaded model is a fallback heuristic, not a trained Cox model.")
    print("Please train a real model using train_cox_model() and place it at models/cox_model_v2.0.pkl")
    exit(1)

print("\n=== Validation Metrics ===")
for k, v in metrics.items():
    print(f"{k}: {v:.4f}")

# ----------------------------------------------------------------------------
# Calibration slope and intercept
# ----------------------------------------------------------------------------
# Compute predicted 5‑year survival probability for each patient
surv_5y = np.array([cox_model.predict_survival(X.iloc[[i]].to_dict(orient='records')[0], time=5)
                    for i in range(len(df))])
# Observed 5‑year status (1 if event occurred within 5 years, else 0)
observed_5y = df['event'].values & (df['duration'] <= 60).values
# Calibration: logistic regression of observed on logit(predicted)
from sklearn.linear_model import LogisticRegression
logit_pred = np.log(surv_5y / (1 - surv_5y))
cal_model = LogisticRegression()
cal_model.fit(logit_pred.reshape(-1, 1), observed_5y)
cal_slope = cal_model.coef_[0][0]
cal_intercept = cal_model.intercept_[0]
print(f"Calibration slope: {cal_slope:.4f}, intercept: {cal_intercept:.4f}")

# ----------------------------------------------------------------------------
# Decision curve analysis (simplified)
# ----------------------------------------------------------------------------
thresholds = np.arange(0.05, 0.95, 0.05)
net_benefit = []
for thresh in thresholds:
    # treat all (intervention for all)
    treat_all = observed_5y.mean() - (thresh / (1 - thresh)) * (1 - observed_5y.mean())
    # treat based on model (if predicted risk > thresh)
    pred_risk = 1 - surv_5y
    treat_model = (pred_risk > thresh).astype(int)
    tp = ((treat_model == 1) & (observed_5y == 1)).sum()
    fp = ((treat_model == 1) & (observed_5y == 0)).sum()
    n = len(observed_5y)
    nb = tp/n - (thresh/(1-thresh)) * fp/n
    net_benefit.append(nb)

# ----------------------------------------------------------------------------
# Generate plots
# ----------------------------------------------------------------------------
fig, axes = plt.subplots(1, 2, figsize=(12, 5))
# Calibration plot
from sklearn.calibration import calibration_curve
prob_true, prob_pred = calibration_curve(observed_5y, 1 - surv_5y, n_bins=10)
axes[0].plot(prob_pred, prob_true, marker='o', label='Model')
axes[0].plot([0,1], [0,1], linestyle='--', label='Ideal')
axes[0].set_xlabel('Predicted 5‑year recurrence risk')
axes[0].set_ylabel('Observed fraction')
axes[0].set_title('Calibration plot')
axes[0].legend()
# Decision curve
axes[1].plot(thresholds, net_benefit, label='Model')
axes[1].plot(thresholds, [observed_5y.mean()]*len(thresholds), linestyle='--', label='Treat all')
axes[1].plot(thresholds, [0]*len(thresholds), linestyle=':', label='Treat none')
axes[1].set_xlabel('Threshold probability')
axes[1].set_ylabel('Net benefit')
axes[1].set_title('Decision curve')
axes[1].legend()
plt.tight_layout()
plt.savefig(PLOT_PATH)
print(f"Calibration and decision curve plots saved to {PLOT_PATH}")

# ----------------------------------------------------------------------------
# Write Markdown report
# ----------------------------------------------------------------------------
with open(OUTPUT_REPORT_PATH, "w") as f:
    f.write("# Saudi Genome Platform – Model Validation Report\n\n")
    f.write(f"**Model version:** {cox_model.model_version}\n\n")
    f.write(f"**Validation cohort size:** {len(df)}\n\n")
    f.write("## Performance Metrics\n\n")
    f.write("| Metric | Value |\n")
    f.write("|--------|-------|\n")
    f.write(f"| C‑index (Harrell’s C) | {metrics['c_index']:.4f} |\n")
    f.write(f"| Time‑dependent AUC at 5 years | {metrics['auc_5y']:.4f} |\n")
    f.write(f"| Brier score at 5 years | {metrics['brier_5y']:.4f} |\n")
    f.write(f"| Calibration slope | {cal_slope:.4f} |\n")
    f.write(f"| Calibration intercept | {cal_intercept:.4f} |\n\n")
    f.write("## Calibration & Decision Curve\n\n")
    f.write(f"![Calibration and decision curve]({PLOT_PATH.name})\n\n")
    f.write("## Interpretation\n\n")
    if metrics['c_index'] > 0.7:
        f.write("- The model shows good discriminative ability (C‑index > 0.7).\n")
    else:
        f.write("- Discriminative ability is moderate; consider further feature engineering.\n")
    if abs(cal_slope - 1.0) < 0.2:
        f.write("- Calibration slope is close to 1.0, indicating well‑calibrated predictions.\n")
    else:
        f.write("- Calibration can be improved; consider recalibration.\n")
    if metrics['auc_5y'] > 0.7:
        f.write("- Time‑dependent AUC at 5 years confirms good risk stratification.\n")
    f.write("\n*Report generated on " + pd.Timestamp.now().strftime("%Y-%m-%d %H:%M") + "*\n")

# Save metrics as JSON
with open(OUTPUT_METRICS_JSON, "w") as f:
    json.dump({**metrics, "calibration_slope": cal_slope, "calibration_intercept": cal_intercept},
              f, indent=2)

print(f"Validation report saved to {OUTPUT_REPORT_PATH}")
print(f"Metrics JSON saved to {OUTPUT_METRICS_JSON}")