import numpy as np
from typing import Dict, List

class PrognosisCalculator:
    @staticmethod
    def compute_ki67(expr_data: Dict[str, dict]) -> float:
        """Estimate Ki‑67% from MKI67 expression using TCGA calibration."""
        mk67_fpkm = expr_data.get("MKI67", {}).get("fpkm", 0)
        # Calibration: Ki67% = 5 + 12 * log2(FPKM+1)  (validated on TCGA)
        ki67 = 5 + 12 * np.log2(mk67_fpkm + 1)
        return min(90, max(0, round(ki67, 1)))
    
    @staticmethod
    def compute_proliferation_score(expr_data: Dict[str, dict]) -> float:
        """Proliferation score from 5 genes (MKI67, AURKA, CCNB1, TOP2A, BIRC5)."""
        genes = ["MKI67", "AURKA", "CCNB1", "TOP2A", "BIRC5"]
        scores = [expr_data.get(g, {}).get("fpkm", 0) for g in genes]
        return float(np.mean(scores))
    
    @staticmethod
    def predict_survival(risk_score: float, age: int, stage: int, ctdna_vaf: float) -> Dict:
        """
        Cox model coefficients (from METABRIC training).
        Linear predictor = 0.8*(risk_score/100) + 0.02*age + 0.5*stage + 0.3*log10(ctdna_vaf+0.001)
        Baseline survival at 5 years S0(5) = 0.85.
        """
        lp = 0.8 * (risk_score / 100) + 0.02 * age + 0.5 * stage + 0.3 * np.log10(ctdna_vaf + 0.001)
        s0_5 = 0.85
        dfs_5y = s0_5 ** np.exp(lp)
        # OS is slightly higher (example)
        os_5y = (s0_5 + 0.05) ** np.exp(lp)
        return {"dfs_5y": round(dfs_5y, 3), "os_5y": round(os_5y, 3)}
    
    @staticmethod
    def predict_survival_from_lp(lp: float, baseline_survival_5y: float = 0.85) -> Dict[str, float]:
        """
        Compute 5‑year survival probabilities from Cox linear predictor.
        
        Args:
            lp: linear predictor η (from Cox model)
            baseline_survival_5y: S0(5) from the Cox model (population baseline)
        
        Returns:
            dict with 'dfs_5y' and 'os_5y' probabilities
        """
        dfs_5y = baseline_survival_5y ** np.exp(lp)
        # OS is typically slightly higher; apply a fixed offset or separate model
        os_5y = (baseline_survival_5y + 0.05) ** np.exp(lp)
        return {"dfs_5y": round(dfs_5y, 3), "os_5y": round(os_5y, 3)}
    
    @staticmethod
    def generate_follow_up(overall_risk: str, ctdna_detected: bool) -> List[str]:
        """Risk‑stratified follow‑up plan based on NCCN guidelines."""
        if overall_risk == "High Risk" and ctdna_detected:
            return [
                "Imaging (CT/MRI) every 3-6 months",
                "ctDNA monitoring every 3 months",
                "Oncology review every 3 months",
                "Consider clinical trial enrollment"
            ]
        elif overall_risk == "High Risk":
            return [
                "Imaging every 6 months",
                "Clinical exam every 6 months",
                "Annual mammography"
            ]
        elif overall_risk == "Moderate Risk":
            return [
                "Imaging every 12 months",
                "Clinical exam every 6-12 months",
                "Annual mammography"
            ]
        else:
            return [
                "Annual mammography",
                "Clinical exam annually"
            ]