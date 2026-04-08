# """
# Risk Stratification Module – Production Grade
# Uses the multi‑task survival model for DFS risk, DFS survival, and OS survival.
# No fallbacks – model must be present and loadable.
# """

# import logging
# import numpy as np
# import pandas as pd
# from pathlib import Path
# from typing import List, Dict, Tuple, Optional

# from models.schemas import RiskLevel, Recommendation, TMEProfile, CtDNAResult
# from core.reference_data import BREAST_CANCER_GENES
# from core.survival.multi_task_survival import MultiTaskSurvivalModel

# logger = logging.getLogger(__name__)

# # ----------------------------------------------------------------------------
# # Load the trained multi‑task model once
# # ----------------------------------------------------------------------------
# MODEL_PATH = Path("models/multitask_survival_model.pt")
# try:
#     multitask_model = MultiTaskSurvivalModel.load(MODEL_PATH)
#     logger.info(f"Multi‑task survival model loaded from {MODEL_PATH}")
# except Exception as e:
#     logger.error(f"Failed to load multi‑task model: {e}")
#     raise RuntimeError("Cannot proceed without survival model.") from e


# # ----------------------------------------------------------------------------
# # Risk Stratifier
# # ----------------------------------------------------------------------------

# class RiskStratifier:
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
#     ) -> Tuple[RiskLevel, str, List[Recommendation], float, float, float, str]:
#         """
#         Returns:
#             overall_risk (RiskLevel)
#             risk_interpretation (str)
#             recommendations (List[Recommendation])
#             linear_predictor (float) – from DFS risk score
#             dfs_5y (float) – predicted 5‑year DFS probability (0‑1)
#             os_5y (float) – predicted 5‑year OS probability (0‑1)
#             model_version (str)
#         """
#         # 1. Extract high/moderate risk genes
#         high_risk_genes = [
#             v["gene"] for v in variants
#             if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "high"
#         ]
#         moderate_risk_genes = [
#             v["gene"] for v in variants
#             if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "moderate"
#         ]

#         # 2. Build feature vector (must match training features exactly)
#         log_ctdna_vaf = -3.0
#         if ctdna and ctdna.detected and ctdna.vaf_percent is not None:
#             log_ctdna_vaf = np.log10(ctdna.vaf_percent + 0.001)

#         immune_score = getattr(tme, "immune_checkpoint_score", 0.0)

#         features_dict = {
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
#         # Drop Normal to avoid collinearity (same as training)
#         features_dict.pop("subtype_Normal", None)

#         # Convert to DataFrame with correct feature order
#         feature_names = multitask_model.feature_names
#         # Ensure all expected features are present
#         missing = [f for f in feature_names if f not in features_dict]
#         if missing:
#             raise KeyError(f"Missing features: {missing}")
#         feature_df = pd.DataFrame([features_dict])[feature_names]

#         # 3. Get predictions from the multi‑task model
#         dfs_risk, os_risk = multitask_model.predict_risk(feature_df)
#         lp = float(dfs_risk[0])                     # linear predictor for DFS
#         dfs_5y, os_5y = multitask_model.predict_survival(feature_df, time=5.0)
#         dfs_5y = float(dfs_5y[0])
#         os_5y = float(os_5y[0])

#         # 4. Convert linear predictor to risk percentile (0‑100)
#         #    Using sigmoid mapping (same as before)
#         risk_percentile = int(1 / (1 + np.exp(-lp)) * 100)
#         risk_percentile = max(0, min(100, risk_percentile))

#         # 5. Categorical risk level based on percentile
#         if risk_percentile >= 90:
#             overall_risk = RiskLevel.HIGH
#         elif risk_percentile >= 50:
#             overall_risk = RiskLevel.MODERATE
#         elif risk_percentile >= 20:
#             overall_risk = RiskLevel.INCREASED
#         else:
#             overall_risk = RiskLevel.POPULATION

#         # 6. Interpretation text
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

#         # 7. Clinical recommendations (unchanged)
#         recommendations = []
#         if pam50_subtype in ["LumA", "LumB"]:
#             recommendations.append(Recommendation(
#                 priority="high", title="Endocrine Therapy",
#                 description="Consider tamoxifen or aromatase inhibitor (AI)",
#                 rationale="ER+ breast cancer responds to hormonal therapy, reducing recurrence risk by 40-50%",
#                 escat_tier="Tier 1",
#             ))
#         if "BRCA1" in high_risk_genes or "BRCA2" in high_risk_genes:
#             recommendations.append(Recommendation(
#                 priority="high", title="PARP Inhibitor Therapy",
#                 description="Consider olaparib or rucaparib",
#                 rationale="BRCA1/2 carriers show exceptional sensitivity to PARP inhibitors",
#                 escat_tier="Tier 1",
#             ))
#         if pam50_subtype == "Her2":
#             recommendations.append(Recommendation(
#                 priority="high", title="HER2-Directed Therapy",
#                 description="Trastuzumab + chemotherapy",
#                 rationale="High HER2 expression justifies targeted therapy",
#                 escat_tier="Tier 1",
#             ))
#         if pam50_subtype == "Basal" and tme.til_score > 30:
#             recommendations.append(Recommendation(
#                 priority="high", title="Immunotherapy + Chemotherapy",
#                 description="Consider pembrolizumab or atezolizumab + chemotherapy",
#                 rationale="PD-L1+ TNBC with hot TME shows immunotherapy responsiveness",
#                 escat_tier="Tier 2",
#             ))
#         if tme.infiltration_status == "hot":
#             recommendations.append(Recommendation(
#                 priority="medium", title="Immune Profiling for Checkpoint Inhibitors",
#                 description="Recommend PD-L1/PD-1 testing",
#                 rationale="High TIL score suggests potential ICB benefit",
#                 escat_tier="Tier 2",
#             ))
#         if ctdna and ctdna.detected:
#             vaf_str = f"{ctdna.vaf_percent}%" if ctdna.vaf_percent else "unknown"
#             recommendations.append(Recommendation(
#                 priority="high", title="MRD Monitoring Protocol",
#                 description="Establish ctDNA monitoring schedule at 3‑month intervals",
#                 rationale=f"Detectable ctDNA (VAF {vaf_str}) requires surveillance",
#                 escat_tier="Tier 2",
#             ))
#         if not recommendations:
#             recommendations.append(Recommendation(
#                 priority="medium", title="Standard Surveillance",
#                 description="Routine clinical follow‑up and imaging",
#                 rationale="Favorable genomic and immune profile; standard care appropriate",
#                 escat_tier="Tier 3",
#             ))

#         # 8. Return all values
#         return (
#             overall_risk,
#             risk_interpretation,
#             recommendations,
#             lp,               # linear predictor (DFS risk)
#             dfs_5y,           # 5‑year DFS probability
#             os_5y,            # 5‑year OS probability
#             multitask_model.model_version if hasattr(multitask_model, "model_version") else "2.0",
#         )