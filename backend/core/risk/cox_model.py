import numpy as np
from typing import List, Dict
import pickle
import os

class CoxRiskModel:
    def __init__(self, model_path: str = "models/cox_model.pkl"):
        # Load pre‑trained coefficients and baseline hazard
        with open(model_path, "rb") as f:
            self.coefs = pickle.load(f)   # dict: {'high_risk_gene': 1.2, 'moderate_gene': 0.6, 'tme_cold': 0.4, 'log_ctdna': 0.9, 'age': 0.02, 'stage': 0.5}
            self.baseline_hazard = pickle.load(f)  # function or array
        self.risk_percentiles = None   # load from validation cohort
    
    def linear_predictor(self, features: Dict[str, float]) -> float:
        lp = 0.0
        for name, coef in self.coefs.items():
            lp += coef * features.get(name, 0.0)
        return lp
    
    def predict_survival(self, features: Dict[str, float], time: float = 5) -> float:
        lp = self.linear_predictor(features)
        # S(t) = S0(t)^exp(lp)
        return self.baseline_hazard(time) ** np.exp(lp)
    
    def risk_percentile(self, lp: float) -> int:
        # Compare to distribution from validation cohort
        # (simplified: assume normal distribution)
        return int(100 * (1 - (1 / (1 + np.exp(-lp)))))   # logistic transform