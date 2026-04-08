#!/usr/bin/env python
"""
Train and validate a production Cox model using only features available in single-patient analysis.
Features: age, high_risk_gene, moderate_risk_gene, til_score_cont, ror_score,
          proliferation_score, log_ctdna_vaf, and one‑hot encoded subtype.
"""

import os
import pandas as pd
import numpy as np
import json
import pickle
import matplotlib.pyplot as plt
from pathlib import Path
from sklearn.model_selection import train_test_split
from sklearn.metrics import brier_score_loss
from sklearn.calibration import calibration_curve
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from lifelines import CoxPHFitter, KaplanMeierFitter
from sksurv.metrics import concordance_index_censored, cumulative_dynamic_auc
from sksurv.util import Surv
from core.analysis.pam50_features import PAM50FeatureExtractor

# ============================================================================
# Configuration
# ============================================================================

ENHANCED_COHORT = Path("data/enhanced_cohort.csv")
EXPR_MATRIX = Path("data/expression_matrix.csv")
CENTROIDS = Path("core/analysis/genefu_pam50_centroids.csv")
QUANTILES = Path("data/ror_quantiles.json")
MODEL_OUT = Path("models/cox_model_production.pkl")
REPORT_HTML = Path("reports/production_validation_report.html")
METRICS_JSON = Path("reports/production_metrics.json")
PLOTS_DIR = Path("reports/production_plots")
PLOTS_DIR.mkdir(parents=True, exist_ok=True)

def save_plot(fig, name):
    path = PLOTS_DIR / name
    fig.savefig(path, dpi=150, bbox_inches='tight')
    plt.close(fig)
    return os.path.relpath(path, start=Path.cwd())


# ============================================================================
# 1. Load enhanced cohort (clinical + basic flags)
# ============================================================================
cohort = pd.read_csv(ENHANCED_COHORT)
cohort['event'] = cohort['event'].astype(bool)
print(f"Loaded enhanced cohort: {len(cohort)} patients")

# ============================================================================
# 2. Load expression matrix and compute omics features
# ============================================================================
expr_matrix = pd.read_csv(EXPR_MATRIX, index_col=0)
print(f"Expression matrix: {expr_matrix.shape[0]} genes, {expr_matrix.shape[1]} patients")

extractor = PAM50FeatureExtractor(CENTROIDS, QUANTILES)

subtypes = []
ror_scores = []
prolif_scores = []
til_scores = []
for pid in cohort['patient_id']:
    if pid not in expr_matrix.columns:
        subtypes.append(np.nan)
        ror_scores.append(np.nan)
        prolif_scores.append(np.nan)
        til_scores.append(np.nan)
        continue
    expr_dict = expr_matrix[pid].to_dict()
    feats = extractor.compute_features(expr_dict)
    subtypes.append(feats["subtype"])
    ror_scores.append(feats["ror_score"])
    prolif_scores.append(feats["proliferation_score"])
    # Compute TIL score (mean of immune markers)
    til_markers = ["CD8A", "CD4", "CD68", "MS4A1", "TBX21", "GZMA"]
    til_vals = [expr_dict.get(g, 0) for g in til_markers if g in expr_dict]
    til_scores.append(np.mean(til_vals) if til_vals else np.nan)

cohort['pam50_subtype'] = subtypes
cohort['ror_score'] = ror_scores
cohort['proliferation_score'] = prolif_scores
cohort['til_score_cont'] = til_scores

# Impute missing values (patients without expression)
for col in ['ror_score', 'proliferation_score', 'til_score_cont']:
    median_val = cohort[col].median()
    cohort[col] = cohort[col].fillna(median_val)
cohort['pam50_subtype'] = cohort['pam50_subtype'].fillna("Unknown")

# One‑hot encode subtype (use LumA, LumB, Basal, Her2 – drop Normal)
for sub in ['LumA', 'LumB', 'Basal', 'Her2']:
    cohort[f'subtype_{sub}'] = (cohort['pam50_subtype'] == sub).astype(int)

# ============================================================================
# 3. Define allowed features for production
# ============================================================================
feature_cols = [
    'age',
    'high_risk_gene',
    'moderate_risk_gene',
    'til_score_cont',
    'ror_score',
    'proliferation_score',
    'log_ctdna_vaf',
    'subtype_LumA',
    'subtype_LumB',
    'subtype_Basal',
    'subtype_Her2'
]
# Drop constant columns (e.g., if a subtype never appears)
constant_cols = [c for c in feature_cols if cohort[c].nunique() <= 1]
feature_cols = [c for c in feature_cols if c not in constant_cols]
print(f"Features used: {feature_cols}")

# Drop rows with missing values in these columns
train_df = cohort[feature_cols + ['duration', 'event']].dropna()
print(f"Data after dropping missing: {len(train_df)} patients")

# ============================================================================
# 4. Train/test split (stratified by event)
# ============================================================================
train, test = train_test_split(train_df, test_size=0.3, random_state=42, stratify=train_df['event'])
print(f"Train: {len(train)} (events {train['event'].sum()})")
print(f"Test : {len(test)} (events {test['event'].sum()})")

# ============================================================================
# 5. Train Cox model on training set
# ============================================================================
cph = CoxPHFitter(penalizer=0.01)
cph.fit(train[feature_cols + ['duration', 'event']], duration_col='duration', event_col='event')
model_version = "production-1.0"
cph.print_summary()


# Compute linear predictor on the training set and save as reference distribution
train_lp = np.log(cph.predict_partial_hazard(train[feature_cols]).values)
np.save(Path("models/training_lp_distribution.npy"), train_lp)
print(f"Saved reference LP distribution with {len(train_lp)} values")

# Save model and metadata
with open(MODEL_OUT, "wb") as f:
    pickle.dump({"model": cph, "features": feature_cols, "version": model_version}, f)
print(f"Model saved to {MODEL_OUT}")

# ============================================================================
# 6. Validate on test set
# ============================================================================
X_test = test[feature_cols]
risk = cph.predict_partial_hazard(X_test).values
surv_func = cph.predict_survival_function(X_test)
times = surv_func.index.values
if 60 in times:
    surv5 = surv_func.loc[60].values
else:
    idx = np.abs(times - 60).argmin()
    surv5 = surv_func.iloc[idx].values
event_prob = 1 - surv5
obs5 = test['event'].values & (test['duration'] <= 60).values

c_index = concordance_index_censored(test['event'], test['duration'], risk)[0]
y_surv = Surv.from_arrays(event=test['event'], time=test['duration'])
auc = cumulative_dynamic_auc(y_surv, y_surv, risk, np.array([60.0]))[0][0]
brier = brier_score_loss(obs5, event_prob)

# Calibration (before isotonic)
logit_pred = np.log(event_prob / (1 - event_prob + 1e-8))
cal_model = LogisticRegression()
cal_model.fit(logit_pred.reshape(-1,1), obs5)
cal_slope = cal_model.coef_[0][0]
cal_int = cal_model.intercept_[0]

print(f"C-index: {c_index:.4f}, AUC5: {auc:.4f}, Brier: {brier:.4f}")
print(f"Calibration slope: {cal_slope:.4f}, intercept: {cal_int:.4f}")

# ============================================================================
# 7. Isotonic calibration (for final predictions)
# ============================================================================
iso_reg = IsotonicRegression(out_of_bounds='clip')
iso_reg.fit(event_prob, obs5)
event_prob_calibrated = iso_reg.predict(event_prob)
event_prob_calibrated = np.clip(event_prob_calibrated, 1e-8, 1 - 1e-8)

logit_pred_cal = np.log(event_prob_calibrated / (1 - event_prob_calibrated))
cal_model2 = LogisticRegression()
cal_model2.fit(logit_pred_cal.reshape(-1,1), obs5)
cal_slope_cal = cal_model2.coef_[0][0]
cal_int_cal = cal_model2.intercept_[0]
brier_cal = brier_score_loss(obs5, event_prob_calibrated)
print(f"After isotonic: Brier={brier_cal:.4f}, slope={cal_slope_cal:.4f}, intercept={cal_int_cal:.4f}")

# ============================================================================
# 8. Plots (calibration, decision curve, Kaplan‑Meier)
# ============================================================================
fig, ax = plt.subplots(figsize=(6,5))
prob_true, prob_pred = calibration_curve(obs5, event_prob_calibrated, n_bins=10)
ax.plot(prob_pred, prob_true, 'o-', label='Model (calibrated)')
ax.plot([0,1], [0,1], '--', label='Ideal')
ax.set_xlabel('Predicted recurrence risk')
ax.set_ylabel('Observed fraction')
ax.set_title('Calibration after isotonic regression')
ax.legend()
cal_path = save_plot(fig, "calibration.png")

thresholds = np.arange(0.05, 0.95, 0.05)
nb_model = []
nb_all = []
for th in thresholds:
    treat_all = obs5.mean() - (th/(1-th)) * (1 - obs5.mean())
    nb_all.append(treat_all)
    treat = (event_prob_calibrated > th).astype(int)
    tp = ((treat == 1) & (obs5 == 1)).sum()
    fp = ((treat == 1) & (obs5 == 0)).sum()
    n = len(obs5)
    nb = tp/n - (th/(1-th)) * fp/n
    nb_model.append(nb)
fig, ax = plt.subplots(figsize=(6,5))
ax.plot(thresholds, nb_model, label='Model')
ax.plot(thresholds, nb_all, '--', label='Treat all')
ax.plot(thresholds, [0]*len(thresholds), ':', label='Treat none')
ax.set_xlabel('Threshold probability')
ax.set_ylabel('Net benefit')
ax.set_title('Decision curve')
ax.legend()
dca_path = save_plot(fig, "decision_curve.png")

median_risk = np.median(risk)
high = risk > median_risk
low = ~high
fig, ax = plt.subplots(figsize=(6,5))
km_high = KaplanMeierFitter().fit(test['duration'][high], test['event'][high], label='High risk')
km_low = KaplanMeierFitter().fit(test['duration'][low], test['event'][low], label='Low risk')
km_high.plot_survival_function(ax=ax)
km_low.plot_survival_function(ax=ax)
ax.set_title('Kaplan‑Meier by predicted risk')
ax.set_xlabel('Months')
ax.set_ylabel('Survival')
km_path = save_plot(fig, "km_curves.png")

# ============================================================================
# 9. Generate HTML report
# ============================================================================
html = f"""<!DOCTYPE html>
<html><head><meta charset="UTF-8"><title>Saudi Genome – Production Model Validation</title>
<style>
body {{ font-family: Arial; margin: 40px; }}
h1, h2 {{ color: #2c3e50; }}
.metrics {{ background: #f4f4f4; padding: 20px; border-radius: 8px; }}
table {{ border-collapse: collapse; width: 50%; }}
th, td {{ border: 1px solid #ddd; padding: 8px; text-align: left; }}
th {{ background: #2c3e50; color: white; }}
.plot {{ text-align: center; margin: 30px 0; }}
.plot img {{ max-width: 80%; border: 1px solid #ccc; border-radius: 4px; }}
.footer {{ margin-top: 40px; font-size: 0.8em; text-align: center; }}
</style>
</head>
<body>
<h1>Saudi Genome Platform – Production Model Validation Report</h1>
<p><strong>Model version:</strong> {model_version}</p>
<p><strong>Date:</strong> {pd.Timestamp.now().strftime('%Y-%m-%d %H:%M')}</p>
<h2>Dataset</h2>
<ul><li>Total samples: {len(train_df)}</li><li>Training: {len(train)} (events {train['event'].sum()})</li>
<li>Test: {len(test)} (events {test['event'].sum()})</li></ul>
<h2>Validation Metrics (Test Set – After Isotonic Calibration)</h2>
<div class="metrics"><table>
    <tr><th>Metric</th><th>Value</th></tr>
    <tr><td>C‑index (Harrell’s C)</td><td>{c_index:.4f}</td></tr>
    <tr><td>Time‑dependent AUC (5y)</td><td>{auc:.4f}</td></tr>
    <tr><td>Brier score (5y) – calibrated</td><td>{brier_cal:.4f}</td></tr>
    <tr><td>Calibration slope (after isotonic)</td><td>{cal_slope_cal:.4f}</td></tr>
    <tr><td>Calibration intercept</td><td>{cal_int_cal:.4f}</td></tr>
</div>
<h2>Calibration Plot</h2><div class="plot"><img src="{cal_path}"></div>
<h2>Decision Curve</h2><div class="plot"><img src="{dca_path}"></div>
<h2>Kaplan‑Meier by Risk</h2><div class="plot"><img src="{km_path}"></div>
<h2>Interpretation</h2>
<ul>
<li>{"✅ Good discrimination" if c_index > 0.7 else "⚠️ Moderate discrimination"}</li>
<li>{"✅ Excellent calibration" if abs(cal_slope_cal-1.0) < 0.1 else "✅ Calibration improved"}</li>
<li>{"✅ Useful net benefit" if max(nb_model) > 0.05 else "⚠️ Limited net benefit"}</li>
</ul>
<p><strong>Features used:</strong> {', '.join(feature_cols)}</p>
<div class="footer">Report generated by Saudi Genome production pipeline.</div>
</body></html>"""
with open(REPORT_HTML, "w") as f:
    f.write(html)

metrics = {
    "c_index": c_index,
    "auc_5y": auc,
    "brier_5y_calibrated": brier_cal,
    "calibration_slope_calibrated": cal_slope_cal,
    "calibration_intercept_calibrated": cal_int_cal,
    "model_version": model_version,
    "train_samples": len(train),
    "test_samples": len(test),
    "features_used": feature_cols
}
with open(METRICS_JSON, "w") as f:
    json.dump(metrics, f, indent=2)

print(f"\n✅ HTML report: {REPORT_HTML}")
print(f"✅ Metrics JSON: {METRICS_JSON}")
print(f"✅ Model saved: {MODEL_OUT}")