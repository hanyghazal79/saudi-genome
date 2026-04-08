"""Compute 2.5% and 97.5% quantiles of raw ROR on training expression data."""
import pandas as pd
import numpy as np
import json
from pathlib import Path
from scipy.stats import pearsonr

from core.analysis.pam50_features import PAM50FeatureExtractor

CENTROIDS = Path("core/analysis/genefu_pam50_centroids.csv")
EXPR_MATRIX = Path("data/expression_matrix.csv")  # genes x samples, log2(FPKM+1)
OUTPUT_JSON = Path("data/ror_quantiles.json")

# Load centroids
centroids_df = pd.read_csv(CENTROIDS, index_col=0)
genes = centroids_df.index.tolist()
centroids = {sub: centroids_df[sub].values for sub in centroids_df.columns}
ror_coefs = {"Basal": 0.05, "Her2": 0.12, "LumA": -0.34, "LumB": 0.23}

# Load expression matrix
expr = pd.read_csv(EXPR_MATRIX, index_col=0)  # rows: genes, cols: patients
raw_rors = []
for patient in expr.columns:
    x = expr[patient].reindex(genes).fillna(-10).values
    corrs = {}
    for sub, cent in centroids.items():
        mask = ~np.isnan(x) & ~np.isnan(cent)
        if mask.sum() < 5:
            corrs[sub] = 0.0
        else:
            corr, _ = pearsonr(x[mask], cent[mask])
            corrs[sub] = corr if not np.isnan(corr) else 0.0
    raw_ror = (ror_coefs["Basal"] * corrs["Basal"] +
               ror_coefs["Her2"] * corrs["Her2"] +
               ror_coefs["LumA"] * corrs["LumA"] +
               ror_coefs["LumB"] * corrs["LumB"])
    raw_rors.append(raw_ror)
p025, p975 = np.percentile(raw_rors, [2.5, 97.5])
quantiles = {"p025": p025, "p975": p975}
with open(OUTPUT_JSON, "w") as f:
    json.dump(quantiles, f, indent=2)
print(f"Quantiles saved: 2.5%={p025:.4f}, 97.5%={p975:.4f}")