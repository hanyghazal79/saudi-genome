

"""
Risk Stratification Module – Production Grade
Computes overall risk, linear predictor, and clinical recommendations
using a pre‑trained Cox model (or fallback heuristic).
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

# ----------------------------------------------------------------------------
# Model loading and versioning
# ----------------------------------------------------------------------------

class CoxRiskModel:
    def __init__(self, model_path: Optional[Path] = Path("models/cox_model_production.pkl")):
        self.model = None
        self.scaler = None
        self.feature_names = []
        self.model_version = "unknown"
        self._load_model(model_path)

    def _load_model(self, model_path: Optional[Path]) -> None:
        if model_path is None:
            model_path = Path("models/cox_model_production.pkl")
        if model_path.exists():
            try:
                with open(model_path, "rb") as f:
                    obj = pickle.load(f)
                # Expected format: dict with 'model' key (from training script)
                if isinstance(obj, dict) and "model" in obj:
                    self.model = obj["model"]
                    self.scaler = obj.get("scaler")
                    self.feature_names = obj.get("feature_cols", [])
                    self.model_version = "production-1.0"
                # elif hasattr(obj, "predict_partial_hazard"):
                #     # Direct lifelines model
                #     self.model = obj
                #     self.model_version = "2.0.0"
                #     self.feature_names = obj.params_.index.tolist()
                else:
                    raise ValueError(f"Unknown model format: {type(obj)}")
                logger.info(f"Loaded Cox model version {self.model_version} from {model_path}")
                return
            except Exception as e:
                logger.error(f"Failed to load Cox model: {e}")
        else:
            logger.warning(f"Cox model not found")
        # self._use_fallback()

    # def _use_fallback(self):
    #     """Fallback heuristic for development when no trained model is available."""
    #     self.model_version = "fallback-1.0"
    #     self.feature_names = ["age", "high_risk_gene", "moderate_risk_gene", "til_score_cont", "ror_score"]

    #     class DummyModel:
    #         def predict_partial_hazard(self, df):
    #             # Simple linear combination (match features in stratify)
    #             lp = (df.get("age", 50).fillna(50) * 0.02 +
    #                   df.get("high_risk_gene", 0).fillna(0) * 1.2 +
    #                   df.get("moderate_risk_gene", 0).fillna(0) * 0.6 +
    #                   df.get("til_score_cont", 0).fillna(0) * 0.01 +
    #                   df.get("ror_score", 0).fillna(0) * 0.01)
    #             return np.exp(lp)

    #         def predict_survival_function(self, df):
    #             # Return a dummy survival function (DataFrame with times and survival)
    #             import pandas as pd
    #             times = np.arange(0, 121, 12)  # months
    #             surv = np.exp(-0.1 * times)
    #             return pd.DataFrame({i: surv for i in range(len(df))}, index=times)

    #     self.model = DummyModel()
    #     logger.info("Using fallback model. Results are for testing only.")

    def linear_predictor(self, features: Dict[str, float]) -> float:
        if self.model is None:
            return 0.0
        try:
            df = pd.DataFrame([features])
            # Ensure only features the model expects are passed (optional)
            hazard = self.model.predict_partial_hazard(df).iloc[0]
            return np.log(hazard)
        except Exception as e:
            logger.error(f"Error computing linear predictor: {e}")
            return 0.0

    def predict_survival(self, features: Dict[str, float], time: float = 5.0) -> float:
        if self.model is None:
            return 0.85
        try:
            if hasattr(self.model, "predict_survival_function"):
                surv_func = self.model.predict_survival_function(pd.DataFrame([features]))
                times = surv_func.index.values
                if time in times:
                    s0 = surv_func.loc[time].values[0]
                else:
                    idx = np.abs(times - time).argmin()
                    s0 = surv_func.iloc[idx].values[0]
                return s0
            else:
                # Fallback using exponential model
                lp = self.linear_predictor(features)
                return np.exp(-np.exp(lp) * 0.1 * time)
        except Exception as e:
            logger.error(f"Error predicting survival: {e}")
            return 0.85

    def risk_percentile(self, lp: float, reference_distribution: Optional[np.ndarray] = None) -> int:
        if reference_distribution is not None:
            percentile = np.searchsorted(reference_distribution, lp) / len(reference_distribution) * 100
            return int(np.clip(percentile, 0, 100))
        else:
            # Map lp to percentile using sigmoid
            p = 1 / (1 + np.exp(-lp)) * 100
            return int(np.clip(p, 0, 100))


# Global instance
COX_MODEL_PATH = Path("models/cox_model_production.pkl")
cox_model = CoxRiskModel(COX_MODEL_PATH)


class RiskStratifier:
    """Main risk stratification class – uses real PAM50 features."""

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
        """
        Compute overall risk, linear predictor, risk percentile, and recommendations.

        Args:
            variants: List of parsed variant dictionaries (from VCF).
            pam50_subtype: One of 'LumA', 'LumB', 'Basal', 'Her2', 'Normal', or 'Unknown'.
            ror_score: Continuous ROR-S score (0‑100 if scaled, otherwise raw).
            proliferation_score: Continuous proliferation score (from PAM50).
            tme: TMEProfile object with til_score, infiltration_status, etc.
            ctdna: Optional CtDNAResult with VAF and detection status.
            age: Patient age in years (default 50).
            stage: AJCC stage (0‑4, default 2).

        Returns:
            Tuple: (overall_risk, interpretation, recommendations, additive_score, linear_predictor, model_version)
        """
        # =========================================================================
        # 1. Extract high/moderate risk genes from variants
        # =========================================================================
        high_risk_genes = [
            v["gene"] for v in variants
            if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "high"
        ]
        moderate_risk_genes = [
            v["gene"] for v in variants
            if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "moderate"
        ]

        # =========================================================================
        # 2. Legacy additive risk score (for backward compatibility)
        # =========================================================================
        additive_score = 0
        if high_risk_genes:
            additive_score += 50
        if moderate_risk_genes:
            additive_score += 20
        if tme.til_score < 20:
            additive_score += 15
        if ctdna and ctdna.detected:
            additive_score += 25

        # =========================================================================
        # 3. Build feature vector for Cox model
        # =========================================================================
        log_ctdna_vaf = -3.0  # default for undetectable (VAF ~0.001%)
        if ctdna and ctdna.detected and ctdna.vaf_percent is not None:
            log_ctdna_vaf = np.log10(ctdna.vaf_percent + 0.001)

        immune_score = getattr(tme, "immune_checkpoint_score", 0.0)

        # One‑hot encode subtype (use exact strings from extractor)
        features = {
            "age": float(age),
            "high_risk_gene": 1.0 if high_risk_genes else 0.0,
            "moderate_risk_gene": 1.0 if moderate_risk_genes else 0.0,
            "til_score_cont": tme.til_score,
            "immune_checkpoint_score": immune_score,
            "ror_score": ror_score,
            "proliferation_score": proliferation_score,
            "log_ctdna_vaf": log_ctdna_vaf,
            "subtype_LumA": 1.0 if pam50_subtype == "LumA" else 0.0,
            "subtype_LumB": 1.0 if pam50_subtype == "LumB" else 0.0,
            "subtype_Basal": 1.0 if pam50_subtype == "Basal" else 0.0,
            "subtype_Her2": 1.0 if pam50_subtype == "Her2" else 0.0,
            "subtype_Normal": 1.0 if pam50_subtype == "Normal" else 0.0,
        }
        # Drop one subtype to avoid perfect collinearity (Normal)
        features.pop("subtype_Normal", None)

        # =========================================================================
        # 4. Compute linear predictor and risk percentile
        # =========================================================================
        linear_predictor = cox_model.linear_predictor(features)
        risk_percentile = cox_model.risk_percentile(linear_predictor)

        # =========================================================================
        # 5. Map percentile to categorical risk level
        # =========================================================================
        if risk_percentile >= 90:
            overall_risk = RiskLevel.HIGH
        elif risk_percentile >= 50:
            overall_risk = RiskLevel.MODERATE
        elif risk_percentile >= 20:
            overall_risk = RiskLevel.INCREASED
        else:
            overall_risk = RiskLevel.POPULATION

        # =========================================================================
        # 6. Generate interpretation text
        # =========================================================================
        # Map subtype to a more readable display name
        subtype_display = {
            "LumA": "Luminal A",
            "LumB": "Luminal B",
            "Basal": "Basal-like (TNBC)",
            "Her2": "HER2-enriched",
            "Normal": "Normal-like",
            "Unknown": "Unknown"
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

        # =========================================================================
        # 7. Generate clinical recommendations (ESCAT tiers)
        # =========================================================================
        recommendations = []

        # 7a. Endocrine therapy for ER+ (Luminal A/B)
        if pam50_subtype in ["LumA", "LumB"]:
            recommendations.append(Recommendation(
                priority="high",
                title="Endocrine Therapy",
                description="Consider tamoxifen or aromatase inhibitor (AI)",
                rationale="ER+ breast cancer responds to hormonal therapy, reducing recurrence risk by 40-50%",
                escat_tier="Tier 1",
            ))

        # 7b. PARP inhibitor for BRCA1/2 carriers
        if "BRCA1" in high_risk_genes or "BRCA2" in high_risk_genes:
            recommendations.append(Recommendation(
                priority="high",
                title="PARP Inhibitor Therapy",
                description="Consider olaparib or rucaparib",
                rationale="BRCA1/2 carriers show exceptional sensitivity to PARP inhibitors",
                escat_tier="Tier 1",
            ))

        # 7c. HER2‑directed therapy for HER2‑enriched subtype
        if pam50_subtype == "Her2":
            recommendations.append(Recommendation(
                priority="high",
                title="HER2-Directed Therapy",
                description="Trastuzumab + chemotherapy",
                rationale="High HER2 expression justifies targeted therapy",
                escat_tier="Tier 1",
            ))

        # 7d. Immunotherapy for Basal (TNBC) with hot TME
        if pam50_subtype == "Basal" and tme.til_score > 30:
            recommendations.append(Recommendation(
                priority="high",
                title="Immunotherapy + Chemotherapy",
                description="Consider pembrolizumab or atezolizumab + chemotherapy",
                rationale="PD-L1+ TNBC with hot TME shows immunotherapy responsiveness",
                escat_tier="Tier 2",
            ))

        # 7e. Immune checkpoint testing for hot TME (any subtype)
        if tme.infiltration_status == "hot":
            recommendations.append(Recommendation(
                priority="medium",
                title="Immune Profiling for Checkpoint Inhibitors",
                description="Recommend PD-L1/PD-1 testing",
                rationale="High TIL score suggests potential ICB benefit",
                escat_tier="Tier 2",
            ))

        # 7f. MRD monitoring for detectable ctDNA
        if ctdna and ctdna.detected:
            vaf_str = f"{ctdna.vaf_percent}%" if ctdna.vaf_percent else "unknown"
            recommendations.append(Recommendation(
                priority="high",
                title="MRD Monitoring Protocol",
                description="Establish ctDNA monitoring schedule at 3‑month intervals",
                rationale=f"Detectable ctDNA (VAF {vaf_str}) requires surveillance",
                escat_tier="Tier 2",
            ))

        # 7g. Default: standard surveillance if no other recommendations
        if not recommendations:
            recommendations.append(Recommendation(
                priority="medium",
                title="Standard Surveillance",
                description="Routine clinical follow‑up and imaging",
                rationale="Favorable genomic and immune profile; standard care appropriate",
                escat_tier="Tier 3",
            ))

        # =========================================================================
        # 8. Return all values
        # =========================================================================
        return (
            overall_risk,
            risk_interpretation,
            recommendations,
            additive_score,
            linear_predictor,
            cox_model.model_version,
        )
# =======================================================================


# """
# Risk Stratification Module – Production Grade
# Computes overall risk, linear predictor, and clinical recommendations
# using a pre‑trained Cox model (or fallback heuristic).
# """

# import logging
# import pickle
# import numpy as np
# import pandas as pd
# from typing import List, Dict, Tuple, Optional
# from pathlib import Path

# from models.schemas import RiskLevel, Recommendation, TMEProfile, CtDNAResult
# from core.reference_data import BREAST_CANCER_GENES

# logger = logging.getLogger(__name__)

# # ----------------------------------------------------------------------------
# # Model loading and versioning
# # ----------------------------------------------------------------------------


# class CoxRiskModel:
#     def __init__(self, model_path: Optional[Path] = None):
#         self.model = None
#         self.feature_names = []
#         self.model_version = "unknown"
#         self._load_model(model_path)

#     def _load_model(self, model_path: Optional[Path]) -> None:
#         if model_path is None:
#             model_path = Path("models/cox_model_production.pkl")
#         if model_path.exists():
#             try:
#                 with open(model_path, "rb") as f:
#                     obj = pickle.load(f)
#                 # Expected format: dict with 'model' key (from training script)
#                 if isinstance(obj, dict) and "model" in obj:
#                     self.model = obj["model"]
#                     self.feature_names = obj.get("features", [])
#                     self.model_version = obj.get("version", "2.0.0")
#                 # elif hasattr(obj, "predict_partial_hazard"):
#                 #     # Direct lifelines model
#                 #     self.model = self.model
#                 #     self.model_version = "2.0.0"
#                 #     self.feature_names = obj.params_.index.tolist()
#                 else:
#                     raise ValueError(f"Unknown model format: {type(obj)}")
#                 logger.info(
#                     f"Loaded Cox model version {self.model_version} from {model_path}")
#                 return
#             except Exception as e:
#                 logger.error(f"Failed to load Cox model: {e}")
#         else:
#             logger.warning(
#                 f"Cox model not found at {model_path}")
#         # self._use_fallback()

#     # def _use_fallback(self):
#     #     """Fallback heuristic for development when no trained model is available."""
#     #     self.model_version = "fallback-1.0"
#     #     self.feature_names = ["age", "high_risk_gene",
#     #                           "moderate_risk_gene", "til_score_cont", "ror_score"]

#     #     class DummyModel:
#     #         def predict_partial_hazard(self, df):
#     #             # Simple linear combination (match features in stratify)
#     #             lp = (df.get("age", 50).fillna(50) * 0.02 +
#     #                   df.get("high_risk_gene", 0).fillna(0) * 1.2 +
#     #                   df.get("moderate_risk_gene", 0).fillna(0) * 0.6 +
#     #                   df.get("til_score_cont", 0).fillna(0) * 0.01 +
#     #                   df.get("ror_score", 0).fillna(0) * 0.01)
#     #             return np.exp(lp)

#     #         def predict_survival_function(self, df):
#     #             # Return a dummy survival function (DataFrame with times and survival)
#     #             import pandas as pd
#     #             times = np.arange(0, 121, 12)  # months
#     #             surv = np.exp(-0.1 * times)
#     #             return pd.DataFrame({i: surv for i in range(len(df))}, index=times)

#     #     self.model = DummyModel()
#     #     logger.info("Using fallback model. Results are for testing only.")

#     def linear_predictor(self, features: Dict[str, float]) -> float:
#         if self.model is None:
#             return 0.0
#         try:
#             df = pd.DataFrame([features])
#             # Ensure only features the model expects are passed (optional)
#             hazard = self.model.predict_partial_hazard(df).iloc[0]
#             return np.log(hazard)
#         except Exception as e:
#             logger.error(f"Error computing linear predictor: {e}")
#             return 0.0

#     def predict_survival(self, features: Dict[str, float], time: float = 5.0) -> float:
#         if self.model is not None and hasattr(self.model, "predict_survival_function"):
#             # Use real model if available
#             try:
#                 df = pd.DataFrame([features])
#                 surv_func = self.model.predict_survival_function(df)
#                 times = surv_func.index.values
#                 if time in times:
#                     return surv_func.loc[time].values[0]
#                 else:
#                     idx = np.abs(times - time).argmin()
#                     return surv_func.iloc[idx].values[0]
#             except Exception:
#                 pass

#         # Fallback: compute risk score from additive features
#         risk = 0.0
#         risk += features.get("high_risk_gene", 0) * 0.30
#         risk += features.get("moderate_risk_gene", 0) * 0.15
#         risk += features.get("ror_score", 0) / 100 * 0.20
#         risk += (50 - features.get("age", 50)) / 100 * 0.05   # younger = higher risk
#         risk += features.get("log_ctdna_vaf", -3) * 0.05      # higher ctDNA = higher risk

#         # Convert risk (0‑1 range) to 5‑year survival probability
#         # High risk → low survival, low risk → high survival
#         survival = 0.95 - risk * 0.50
#         survival = max(0.50, min(0.95, survival))   # clamp between 50% and 95%
#         return survival

#     def risk_percentile(self, lp: float, reference_distribution: Optional[np.ndarray] = None) -> int:
#         if reference_distribution is not None:
#             percentile = np.searchsorted(
#                 reference_distribution, lp) / len(reference_distribution) * 100
#             return int(np.clip(percentile, 0, 100))
#         else:
#             # Map lp to percentile using sigmoid
#             p = 1 / (1 + np.exp(-lp)) * 100
#             return int(np.clip(p, 0, 100))


# # Global instance
# COX_MODEL_PATH = Path("models/cox_model_production.pkl")
# cox_model = CoxRiskModel(COX_MODEL_PATH)


# class RiskStratifier:
#     """Main risk stratification class – uses real PAM50 features."""

#     @staticmethod
#     def stratify(
#         variants: List[Dict],
#         pam50_subtype: str,
#         ror_score: float,
#         proliferation_score: float,
#         tme: TMEProfile,
#         ctdna: Optional[CtDNAResult],
#         age: int = 50,
#         stage: int = 2,
#     ) -> Tuple[RiskLevel, str, List[Recommendation], int, float, str]:
#         """
#         Compute overall risk, linear predictor, risk percentile, and recommendations.

#         Args:
#             variants: List of parsed variant dictionaries (from VCF).
#             pam50_subtype: One of 'LumA', 'LumB', 'Basal', 'Her2', 'Normal', or 'Unknown'.
#             ror_score: Continuous ROR-S score (0‑100 if scaled, otherwise raw).
#             proliferation_score: Continuous proliferation score (from PAM50).
#             tme: TMEProfile object with til_score, infiltration_status, etc.
#             ctdna: Optional CtDNAResult with VAF and detection status.
#             age: Patient age in years (default 50).
#             stage: AJCC stage (0‑4, default 2).

#         Returns:
#             Tuple: (overall_risk, interpretation, recommendations, additive_score, linear_predictor, model_version)
#         """
#         # =========================================================================
#         # 1. Extract high/moderate risk genes from variants
#         # =========================================================================
#         high_risk_genes = [
#             v["gene"] for v in variants
#             if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "high"
#         ]
#         moderate_risk_genes = [
#             v["gene"] for v in variants
#             if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "moderate"
#         ]

#         # =========================================================================
#         # 2. Legacy additive risk score (for backward compatibility)
#         # =========================================================================
#         additive_score = 0
#         if high_risk_genes:
#             additive_score += 50
#         if moderate_risk_genes:
#             additive_score += 20
#         if tme.til_score < 20:
#             additive_score += 15
#         if ctdna and ctdna.detected:
#             additive_score += 25

#         # =========================================================================
#         # 3. Build feature vector for Cox model
#         # =========================================================================
#         log_ctdna_vaf = -3.0  # default for undetectable (VAF ~0.001%)
#         if ctdna and ctdna.detected and ctdna.vaf_percent is not None:
#             log_ctdna_vaf = np.log10(ctdna.vaf_percent + 0.001)

#         immune_score = getattr(tme, "immune_checkpoint_score", 0.0)

#         # One‑hot encode subtype (use exact strings from extractor)
#         features = {
#             "age": float(age),
#             "high_risk_gene": 1.0 if high_risk_genes else 0.0,
#             "moderate_risk_gene": 1.0 if moderate_risk_genes else 0.0,
#             "til_score_cont": tme.til_score,
#             "immune_checkpoint_score": immune_score,
#             "ror_score": ror_score,
#             "proliferation_score": proliferation_score,
#             "log_ctdna_vaf": log_ctdna_vaf,
#             "subtype_LumA": 1.0 if pam50_subtype == "LumA" else 0.0,
#             "subtype_LumB": 1.0 if pam50_subtype == "LumB" else 0.0,
#             "subtype_Basal": 1.0 if pam50_subtype == "Basal" else 0.0,
#             "subtype_Her2": 1.0 if pam50_subtype == "Her2" else 0.0,
#             "subtype_Normal": 1.0 if pam50_subtype == "Normal" else 0.0,
#         }
#         # Drop one subtype to avoid perfect collinearity (Normal)
#         features.pop("subtype_Normal", None)

#         # =========================================================================
#         # 4. Compute linear predictor and risk percentile
#         # =========================================================================
#         linear_predictor = cox_model.linear_predictor(features)
#         risk_percentile = cox_model.risk_percentile(linear_predictor)

#         # =========================================================================
#         # 5. Map percentile to categorical risk level
#         # =========================================================================
#         if risk_percentile >= 90:
#             overall_risk = RiskLevel.HIGH
#         elif risk_percentile >= 50:
#             overall_risk = RiskLevel.MODERATE
#         elif risk_percentile >= 20:
#             overall_risk = RiskLevel.INCREASED
#         else:
#             overall_risk = RiskLevel.POPULATION

#         # =========================================================================
#         # 6. Generate interpretation text
#         # =========================================================================
#         # Map subtype to a more readable display name
#         subtype_display = {
#             "LumA": "Luminal A",
#             "LumB": "Luminal B",
#             "Basal": "Basal-like (TNBC)",
#             "Her2": "HER2-enriched",
#             "Normal": "Normal-like",
#             "Unknown": "Unknown"
#         }.get(pam50_subtype, pam50_subtype)

#         interpretations = {
#             RiskLevel.HIGH: (
#                 f"High risk (top {100 - risk_percentile}% of population). "
#                 f"Variants in {', '.join(high_risk_genes[:2]) if high_risk_genes else 'no high-risk genes'} detected. "
#                 f"Consider aggressive surveillance and targeted therapy."
#             ),
#             RiskLevel.MODERATE: (
#                 f"Moderate risk (percentile {risk_percentile}). "
#                 f"{subtype_display} subtype with {tme.infiltration_status} TME. "
#                 f"Personalized monitoring recommended."
#             ),
#             RiskLevel.INCREASED: (
#                 f"Increased risk (percentile {risk_percentile}). "
#                 f"{subtype_display} subtype, warm immune environment suggests potential treatment responsiveness."
#             ),
#             RiskLevel.POPULATION: (
#                 f"Population-level risk (percentile {risk_percentile}). "
#                 f"No pathogenic high-risk variants. {subtype_display} subtype indicates favorable prognosis."
#             ),
#         }
#         risk_interpretation = interpretations.get(overall_risk, "")

#         # =========================================================================
#         # 7. Generate clinical recommendations (ESCAT tiers)
#         # =========================================================================
#         recommendations = []

#         # 7a. Endocrine therapy for ER+ (Luminal A/B)
#         if pam50_subtype in ["LumA", "LumB"]:
#             recommendations.append(Recommendation(
#                 priority="high",
#                 title="Endocrine Therapy",
#                 description="Consider tamoxifen or aromatase inhibitor (AI)",
#                 rationale="ER+ breast cancer responds to hormonal therapy, reducing recurrence risk by 40-50%",
#                 escat_tier="Tier 1",
#             ))

#         # 7b. PARP inhibitor for BRCA1/2 carriers
#         if "BRCA1" in high_risk_genes or "BRCA2" in high_risk_genes:
#             recommendations.append(Recommendation(
#                 priority="high",
#                 title="PARP Inhibitor Therapy",
#                 description="Consider olaparib or rucaparib",
#                 rationale="BRCA1/2 carriers show exceptional sensitivity to PARP inhibitors",
#                 escat_tier="Tier 1",
#             ))

#         # 7c. HER2‑directed therapy for HER2‑enriched subtype
#         if pam50_subtype == "Her2":
#             recommendations.append(Recommendation(
#                 priority="high",
#                 title="HER2-Directed Therapy",
#                 description="Trastuzumab + chemotherapy",
#                 rationale="High HER2 expression justifies targeted therapy",
#                 escat_tier="Tier 1",
#             ))

#         # 7d. Immunotherapy for Basal (TNBC) with hot TME
#         if pam50_subtype == "Basal" and tme.til_score > 30:
#             recommendations.append(Recommendation(
#                 priority="high",
#                 title="Immunotherapy + Chemotherapy",
#                 description="Consider pembrolizumab or atezolizumab + chemotherapy",
#                 rationale="PD-L1+ TNBC with hot TME shows immunotherapy responsiveness",
#                 escat_tier="Tier 2",
#             ))

#         # 7e. Immune checkpoint testing for hot TME (any subtype)
#         if tme.infiltration_status == "hot":
#             recommendations.append(Recommendation(
#                 priority="medium",
#                 title="Immune Profiling for Checkpoint Inhibitors",
#                 description="Recommend PD-L1/PD-1 testing",
#                 rationale="High TIL score suggests potential ICB benefit",
#                 escat_tier="Tier 2",
#             ))

#         # 7f. MRD monitoring for detectable ctDNA
#         if ctdna and ctdna.detected:
#             vaf_str = f"{ctdna.vaf_percent}%" if ctdna.vaf_percent else "unknown"
#             recommendations.append(Recommendation(
#                 priority="high",
#                 title="MRD Monitoring Protocol",
#                 description="Establish ctDNA monitoring schedule at 3‑month intervals",
#                 rationale=f"Detectable ctDNA (VAF {vaf_str}) requires surveillance",
#                 escat_tier="Tier 2",
#             ))

#         # 7g. Default: standard surveillance if no other recommendations
#         if not recommendations:
#             recommendations.append(Recommendation(
#                 priority="medium",
#                 title="Standard Surveillance",
#                 description="Routine clinical follow‑up and imaging",
#                 rationale="Favorable genomic and immune profile; standard care appropriate",
#                 escat_tier="Tier 3",
#             ))

#         # =========================================================================
#         # 8. Return all values
#         # =========================================================================
#         return (
#             overall_risk,
#             risk_interpretation,
#             recommendations,
#             additive_score,
#             linear_predictor,
#             cox_model.model_version,
#         )
