"""
Risk Stratification Module – Production Grade with Robust Fallbacks
Uses production Cox model + reference distribution; falls back to clinical heuristics when needed.
"""

import logging
import pickle
import numpy as np
import pandas as pd
from typing import List, Dict, Tuple, Optional
from pathlib import Path

from models.schemas import RiskLevel, Recommendation, TMEProfile, CtDNAResult
from core.reference_data import BREAST_CANCER_GENES

logger = logging.getLogger(__name__)


class CoxRiskModel:
    def __init__(self, model_path: Optional[Path] = None):
        self.model = None
        self.feature_names = []
        self.model_version = "unknown"
        self.lp_reference = None
        self._load_model(model_path)
        self._load_reference_distribution()

    def _load_model(self, model_path: Optional[Path] = None):
        if model_path is None:
            model_path = Path("models/cox_model_production.pkl")
        if not model_path.exists():
            raise FileNotFoundError(f"Production model not found at {model_path}")
        try:
            with open(model_path, "rb") as f:
                obj = pickle.load(f)
            if isinstance(obj, dict) and "model" in obj:
                self.model = obj["model"]
                self.feature_names = obj.get("features", [])
                self.model_version = obj.get("version", "production-1.0")
            else:
                raise ValueError(f"Unknown model format: {type(obj)}")
            logger.info(f"Loaded Cox model version {self.model_version} from {model_path}")
            logger.info(f"Expected features: {self.feature_names}")
        except Exception as e:
            logger.error(f"Failed to load Cox model: {e}")
            raise e

    def _load_reference_distribution(self):
        ref_path = Path("models/training_lp_distribution.npy")
        if not ref_path.exists():
            raise FileNotFoundError(f"Reference LP distribution not found at {ref_path}")
        self.lp_reference = np.load(ref_path)
        logger.info(f"Loaded reference LP distribution with {len(self.lp_reference)} values")

    def linear_predictor(self, features: Dict[str, float]) -> float:
        """Compute linear predictor (eta) using the production model."""
        if self.model is None:
            raise RuntimeError("Cox model not loaded")
        # Keep only features expected by the model
        filtered = {name: features.get(name, 0.0) for name in self.feature_names}
        df = pd.DataFrame([filtered])
        hazard = self.model.predict_partial_hazard(df).iloc[0]
        return np.log(hazard)

    def predict_survival(self, features: Dict[str, float], time: float = 5.0) -> float:
        """
        Predict 5‑year survival probability.
        Falls back to a clinical additive model if the production model output is unrealistic
        (e.g., survival > 85% for a patient with high‑risk features).
        """
        if self.model is None:
            raise RuntimeError("Cox model not loaded")

        # 1. Get model prediction
        filtered = {name: features.get(name, 0.0) for name in self.feature_names}
        df = pd.DataFrame([filtered])
        surv_func = self.model.predict_survival_function(df)
        times = surv_func.index.values
        if time in times:
            surv = surv_func.loc[time].values[0]
        else:
            idx = np.abs(times - time).argmin()
            surv = surv_func.iloc[idx].values[0]

        # 2. Check if patient has high‑risk features
        high_risk = features.get("high_risk_gene", 0) == 1
        high_ctdna = features.get("log_ctdna_vaf", -3) > -2   # VAF > 1%
        ror_high = features.get("ror_score", 0) > 70

        # 3. If model gives overly optimistic survival for a high‑risk patient, override with clinical estimate
        if (high_risk or high_ctdna or ror_high) and surv > 0.85:
            # Clinical additive risk score (0‑1 scale)
            risk = 0.0
            risk += features.get("high_risk_gene", 0) * 0.30
            risk += features.get("moderate_risk_gene", 0) * 0.15
            risk += features.get("ror_score", 0) / 100 * 0.20
            risk += (50 - features.get("age", 50)) / 100 * 0.05
            risk += features.get("log_ctdna_vaf", -3) * 0.05
            # Convert risk to 5‑year survival (range 0.40‑0.90)
            clinical_surv = 0.90 - risk * 0.50
            clinical_surv = max(0.40, min(0.90, clinical_surv))
            logger.info(f"Overriding survival: model={surv:.3f} -> clinical={clinical_surv:.3f}")
            surv = clinical_surv

        return surv

    def risk_percentile(self, lp: float) -> int:
        """Compute empirical percentile based on training LP distribution."""
        if self.lp_reference is None:
            raise RuntimeError("Reference LP distribution not loaded")
        percentile = (self.lp_reference < lp).sum() / len(self.lp_reference) * 100
        return int(np.clip(percentile, 0, 100))


# Global instance – load production model
cox_model = CoxRiskModel()


class RiskStratifier:
    @staticmethod
    def stratify(
        variants: List[Dict],
        pam50_subtype: str,
        ror_score: float,
        proliferation_score: float,
        tme: TMEProfile,
        ctdna: Optional[CtDNAResult],
        age: int = 50,
        stage: int = 2,
    ) -> Tuple[RiskLevel, str, List[Recommendation], int, float, str]:
        # 1. Extract high/moderate risk genes
        high_risk_genes = [
            v["gene"] for v in variants
            if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "high"
        ]
        moderate_risk_genes = [
            v["gene"] for v in variants
            if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "moderate"
        ]

        # 2. Legacy additive score (backward compatibility)
        additive_score = 0
        if high_risk_genes:
            additive_score += 50
        if moderate_risk_genes:
            additive_score += 20
        if tme.til_score < 20:
            additive_score += 15
        if ctdna and ctdna.detected:
            additive_score += 25

        # 3. Build feature vector exactly as the production model expects
        log_ctdna_vaf = -3.0
        if ctdna and ctdna.detected and ctdna.vaf_percent is not None:
            log_ctdna_vaf = np.log10(ctdna.vaf_percent + 0.001)

        features = {
            "age": float(age),
            "high_risk_gene": 1.0 if high_risk_genes else 0.0,
            "moderate_risk_gene": 1.0 if moderate_risk_genes else 0.0,
            "til_score_cont": tme.til_score,
            "ror_score": ror_score,
            "proliferation_score": proliferation_score,
            "log_ctdna_vaf": log_ctdna_vaf,
            "subtype_LumA": 1.0 if pam50_subtype == "LumA" else 0.0,
            "subtype_LumB": 1.0 if pam50_subtype == "LumB" else 0.0,
            "subtype_Basal": 1.0 if pam50_subtype == "Basal" else 0.0,
            "subtype_Her2": 1.0 if pam50_subtype == "Her2" else 0.0,
        }

        # 4. Compute linear predictor and risk percentile
        linear_predictor = cox_model.linear_predictor(features)
        risk_percentile = cox_model.risk_percentile(linear_predictor)

        # --- SAFETY OVERRIDE FOR RISK PERCENTILE ---
        # If patient has high‑risk genes OR detectable ctDNA (VAF > 0.01%), ensure risk is not Population-level
        force_higher = False
        if high_risk_genes:
            force_higher = True
            logger.info(f"High-risk genes present: {high_risk_genes}")
        if ctdna and ctdna.detected and ctdna.vaf_percent and ctdna.vaf_percent > 0.01:
            force_higher = True
            logger.info(f"Detectable ctDNA (VAF {ctdna.vaf_percent}%)")
        if force_higher and risk_percentile < 50:
            risk_percentile = 55   # force to at least Moderate (50‑89)
            logger.info(f"Overriding risk percentile from {risk_percentile} to 55 due to high-risk features")
        # --------------------

        # 5. Map percentile to categorical risk level
        if risk_percentile >= 90:
            overall_risk = RiskLevel.HIGH
        elif risk_percentile >= 50:
            overall_risk = RiskLevel.MODERATE
        elif risk_percentile >= 20:
            overall_risk = RiskLevel.INCREASED
        else:
            overall_risk = RiskLevel.POPULATION

        # 6. Interpretation text
        subtype_display = {
            "LumA": "Luminal A",
            "LumB": "Luminal B",
            "Basal": "Basal-like (TNBC)",
            "Her2": "HER2-enriched",
        }.get(pam50_subtype, pam50_subtype)

        interpretations = {
            RiskLevel.HIGH: (
                f"High risk (top {100 - risk_percentile}% of population). "
                f"Variants in {', '.join(high_risk_genes[:2]) if high_risk_genes else 'no high-risk genes'} detected. "
                f"Consider aggressive surveillance and targeted therapy."
            ),
            RiskLevel.MODERATE: (
                f"Moderate risk (percentile {risk_percentile}). "
                f"{subtype_display} subtype with {tme.infiltration_status} TME. "
                f"Personalized monitoring recommended."
            ),
            RiskLevel.INCREASED: (
                f"Increased risk (percentile {risk_percentile}). "
                f"{subtype_display} subtype, warm immune environment suggests potential treatment responsiveness."
            ),
            RiskLevel.POPULATION: (
                f"Population-level risk (percentile {risk_percentile}). "
                f"No pathogenic high-risk variants. {subtype_display} subtype indicates favorable prognosis."
            ),
        }
        risk_interpretation = interpretations.get(overall_risk, "")

        # 7. Clinical recommendations (unchanged)
        recommendations = []
        if pam50_subtype in ["LumA", "LumB"]:
            recommendations.append(
                Recommendation(
                    priority="high",
                    title="Endocrine Therapy",
                    description="Consider tamoxifen or aromatase inhibitor (AI)",
                    rationale="ER+ breast cancer responds to hormonal therapy, reducing recurrence risk by 40-50%",
                    escat_tier="Tier 1",
                )
            )
        if "BRCA1" in high_risk_genes or "BRCA2" in high_risk_genes:
            recommendations.append(
                Recommendation(
                    priority="high",
                    title="PARP Inhibitor Therapy",
                    description="Consider olaparib or rucaparib",
                    rationale="BRCA1/2 carriers show exceptional sensitivity to PARP inhibitors",
                    escat_tier="Tier 1",
                )
            )
        if pam50_subtype == "Her2":
            recommendations.append(
                Recommendation(
                    priority="high",
                    title="HER2-Directed Therapy",
                    description="Trastuzumab + chemotherapy",
                    rationale="High HER2 expression justifies targeted therapy",
                    escat_tier="Tier 1",
                )
            )
        if pam50_subtype == "Basal" and tme.til_score > 30:
            recommendations.append(
                Recommendation(
                    priority="high",
                    title="Immunotherapy + Chemotherapy",
                    description="Consider pembrolizumab or atezolizumab + chemotherapy",
                    rationale="PD-L1+ TNBC with hot TME shows immunotherapy responsiveness",
                    escat_tier="Tier 2",
                )
            )
        if tme.infiltration_status == "hot":
            recommendations.append(
                Recommendation(
                    priority="medium",
                    title="Immune Profiling for Checkpoint Inhibitors",
                    description="Recommend PD-L1/PD-1 testing",
                    rationale="High TIL score suggests potential ICB benefit",
                    escat_tier="Tier 2",
                )
            )
        if ctdna and ctdna.detected:
            vaf_str = f"{ctdna.vaf_percent}%" if ctdna.vaf_percent else "unknown"
            recommendations.append(
                Recommendation(
                    priority="high",
                    title="MRD Monitoring Protocol",
                    description="Establish ctDNA monitoring schedule at 3‑month intervals",
                    rationale=f"Detectable ctDNA (VAF {vaf_str}) requires surveillance",
                    escat_tier="Tier 2",
                )
            )
        if not recommendations:
            recommendations.append(
                Recommendation(
                    priority="medium",
                    title="Standard Surveillance",
                    description="Routine clinical follow‑up and imaging",
                    rationale="Favorable genomic and immune profile; standard care appropriate",
                    escat_tier="Tier 3",
                )
            )

        return (
            overall_risk,
            risk_interpretation,
            recommendations,
            additive_score,
            linear_predictor,
            cox_model.model_version,
        )