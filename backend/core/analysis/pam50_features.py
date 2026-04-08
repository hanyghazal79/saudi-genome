"""
Production-grade PAM50 feature extraction replicating genefu::rorS.
"""

import math
import json
import numpy as np
import pandas as pd
from pathlib import Path
from typing import Dict, Optional
from scipy.stats import pearsonr
import logging

logger = logging.getLogger(__name__)

# Use path relative to this file
CENTROIDS = Path("core/analysis/genefu_pam50_centroids.csv")
QUANTILES = Path("data/ror_quantiles.json")

class PAM50FeatureExtractor:
    def __init__(self, centroids_path: Path = CENTROIDS, quantiles_path: Path = QUANTILES):
        centroids_df = pd.read_csv(centroids_path, index_col=0)
        self.genes = centroids_df.index.tolist()
        self.subtypes = centroids_df.columns.tolist()  # 'LumA', 'LumB', 'Basal', 'Her2', 'Normal'
        self.centroids = {sub: centroids_df[sub].values for sub in self.subtypes}
        self.quantiles = None
        if quantiles_path and quantiles_path.exists():
            with open(quantiles_path) as f:
                self.quantiles = json.load(f)
                
        if self.quantiles is None:
            # Default values from the training cohort (should match compute_ror_quantiles.py output)
            self.quantiles = {"p025": -0.22773431385940138, "p975": 0.01020745910721419}
            logger.warning("Using default ROR quantiles.")
        
        # ROR coefficients from Parker et al. 2009
        self.ror_coefs = {"Basal": 0.05, "Her2": 0.12, "LumA": -0.34, "LumB": 0.23}
        self.proliferation_genes = ["MKI67", "AURKA", "CCNB1", "TOP2A", "BIRC5"]
        self.ror_low = 29
        self.ror_high = 53

    def compute_features(self, expr_dict: Dict[str, float]) -> Dict:
        # Build expression vector in the same order as centroids
        x = np.array([expr_dict.get(g, -10.0) for g in self.genes])
        
        # Count how many genes are actually present (not the default -10)
        present = sum(1 for g in self.genes if expr_dict.get(g, -10.0) != -10.0)
        if present < 30:   # need at least 30/50 genes for reliable classification
            import logging
            logger = logging.getLogger(__name__)
            logger.warning(f"Only {present}/50 PAM50 genes present. Returning Unknown subtype.")
            return {
                "subtype": "Unknown",
                "ror_score": 0.0,
                "ror_risk": "Unknown",
                "proliferation_score": 0.0,
                "correlations": {},
            }
        
        # Compute Pearson correlation to each centroid
        corrs = {}
        for sub, cent in self.centroids.items():
            mask = ~np.isnan(x) & ~np.isnan(cent)
            if mask.sum() < 5:
                corrs[sub] = 0.0
            else:
                corr = pearsonr(x[mask], cent[mask])[0]
                corrs[sub] = corr if not np.isnan(corr) else 0.0 # type: ignore
        
        # Subtype = highest correlation
        subtype = max(corrs.items(), key=lambda item: item[1])[0]
        
        # Raw ROR score (linear combination of correlations)
        raw_ror = (self.ror_coefs["Basal"] * corrs["Basal"] +
                self.ror_coefs["Her2"] * corrs["Her2"] +
                self.ror_coefs["LumA"] * corrs["LumA"] +
                self.ror_coefs["LumB"] * corrs["LumB"])
        
        # Scale ROR to 0‑100 using reference quantiles (if available)
        if self.quantiles:
            p025, p975 = self.quantiles["p025"], self.quantiles["p975"]
            if p975 - p025 > 1e-6:
                ror_scaled = (raw_ror - p025) / (p975 - p025) * 100
                ror_scaled = np.clip(ror_scaled, 0, 100)
            else:
                ror_scaled = raw_ror
        else:
            ror_scaled = raw_ror
        
        # ROR risk category (Low, Intermediate, High)
        if ror_scaled < self.ror_low:
            risk = "Low"
        elif ror_scaled < self.ror_high:
            risk = "Intermediate"
        else:
            risk = "High"
        
        # Proliferation score (mean of five proliferation‑associated genes)
        prolif_vals = [expr_dict.get(g, -10.0) for g in self.proliferation_genes]
        prolif_score = float(np.mean(prolif_vals))
        
        return {
            "subtype": subtype,
            "ror_score": ror_scaled,
            "ror_risk": risk,
            "proliferation_score": prolif_score,
            "correlations": corrs,
        }