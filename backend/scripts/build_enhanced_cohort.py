#!/usr/bin/env python
"""
Build enhanced validation cohort by merging clinical covariates.
Extracts stage, treatment, grade, nodal status, tumor size, etc.
"""

import pandas as pd
import numpy as np
import re
from pathlib import Path

# ----------------------------------------------------------------------------
# Paths
# ----------------------------------------------------------------------------
CLINICAL_DATA = Path("data/combined_study_clinical_data.tsv")
ORIGINAL_COHORT = Path("data/validation_cohort.csv")
ENHANCED_OUTPUT = Path("data/enhanced_cohort.csv")

# ----------------------------------------------------------------------------
# Load data
# ----------------------------------------------------------------------------
clinical = pd.read_csv(CLINICAL_DATA, sep="\t", low_memory=False)
cohort = pd.read_csv(ORIGINAL_COHORT)

print(f"Original cohort: {len(cohort)} patients")
print(f"Clinical data: {len(clinical)} rows")

# Ensure patient_id column exists in clinical
if "Patient ID" not in clinical.columns:
    raise KeyError("Clinical data missing 'Patient ID' column")
clinical = clinical.rename(columns={"Patient ID": "patient_id"})

# Keep only patients in our cohort
clinical = clinical[clinical["patient_id"].isin(cohort["patient_id"])]
print(f"Matched clinical patients: {len(clinical)}")

# ----------------------------------------------------------------------------
# Helper functions for preprocessing
# ----------------------------------------------------------------------------
def extract_stage_number(stage_str):
    if pd.isna(stage_str):
        return np.nan
    s = str(stage_str).upper()
    roman = {"I": 1, "II": 2, "III": 3, "IV": 4}
    for rom, num in roman.items():
        if rom in s:
            return num
    digits = re.findall(r'\d+', s)
    if digits:
        return int(digits[0])
    return np.nan

def extract_tnm_number(tnm_str):
    if pd.isna(tnm_str):
        return np.nan
    s = str(tnm_str).upper()
    digits = re.findall(r'\d+', s)
    if digits:
        return int(digits[0])
    return np.nan

def binary_from_yes_no(val):
    if pd.isna(val):
        return np.nan
    s = str(val).upper()
    return 1 if s in ["YES", "Y", "TRUE", "1"] else 0

# ----------------------------------------------------------------------------
# Extract stage components
# ----------------------------------------------------------------------------
clinical["stage_numeric"] = clinical["Neoplasm Disease Stage American Joint Committee on Cancer Code"].apply(extract_stage_number)
clinical["t_stage"] = clinical["American Joint Committee on Cancer Tumor Stage Code"].apply(extract_tnm_number)
clinical["n_stage"] = clinical["Neoplasm Disease Lymph Node Stage American Joint Committee on Cancer Code"].apply(extract_tnm_number)
clinical["m_stage"] = clinical["American Joint Committee on Cancer Metastasis Stage Code"].apply(extract_tnm_number)

# ----------------------------------------------------------------------------
# Treatment variables
# ----------------------------------------------------------------------------
clinical["chemotherapy"] = clinical["Chemotherapy"].apply(binary_from_yes_no)
clinical["hormone_therapy"] = clinical["Hormone Therapy"].apply(binary_from_yes_no)
clinical["radiation_therapy"] = clinical["Radiation Therapy"].apply(binary_from_yes_no)
clinical["neoadjuvant_therapy"] = clinical["Neoadjuvant Therapy Type Administered Prior To Resection Text"].notna().astype(int)

# ----------------------------------------------------------------------------
# Histopathology
# ----------------------------------------------------------------------------
def extract_grade(grade_str):
    if pd.isna(grade_str):
        return np.nan
    s = str(grade_str)
    digits = re.findall(r'\d+', s)
    if digits:
        return int(digits[0])
    return np.nan
clinical["histologic_grade"] = clinical["Neoplasm Histologic Grade"].apply(extract_grade)
clinical["lymph_nodes_positive"] = pd.to_numeric(clinical["Lymph nodes examined positive"], errors="coerce")
clinical["tumor_size_mm"] = pd.to_numeric(clinical["Tumor Size"], errors="coerce")
clinical["nottingham_index"] = pd.to_numeric(clinical["Nottingham prognostic index"], errors="coerce")

# ----------------------------------------------------------------------------
# Demographics
# ----------------------------------------------------------------------------
# Menopausal status: one‑hot encode (dynamic)
menopause_dummies = pd.get_dummies(clinical["Inferred Menopausal State"], prefix="menopause")
clinical = pd.concat([clinical, menopause_dummies], axis=1)

# Race simplification
def simplify_race(race):
    if pd.isna(race):
        return "Unknown"
    r = str(race).upper()
    if "WHITE" in r:
        return "White"
    elif "BLACK" in r or "AFRICAN" in r:
        return "Black"
    elif "ASIAN" in r:
        return "Asian"
    else:
        return "Other"
clinical["race_simplified"] = clinical["Race Category"].apply(simplify_race)
race_dummies = pd.get_dummies(clinical["race_simplified"], prefix="race")
clinical = pd.concat([clinical, race_dummies], axis=1)

# ----------------------------------------------------------------------------
# Select final columns for merge (include all dummy columns)
# ----------------------------------------------------------------------------
base_cols = [
    "patient_id",
    "stage_numeric", "t_stage", "n_stage", "m_stage",
    "chemotherapy", "hormone_therapy", "radiation_therapy", "neoadjuvant_therapy",
    "histologic_grade", "lymph_nodes_positive", "tumor_size_mm", "nottingham_index"
]
# Dynamically get all menopause and race dummy columns
menopause_cols = [c for c in clinical.columns if c.startswith("menopause_")]
race_cols = [c for c in clinical.columns if c.startswith("race_")]
keep_cols = base_cols + menopause_cols + race_cols
clinical_subset = clinical[keep_cols].copy()
print(f"Selected columns for merge: {keep_cols}")

# ----------------------------------------------------------------------------
# Merge with original cohort
# ----------------------------------------------------------------------------
enhanced = cohort.merge(clinical_subset, on="patient_id", how="left")
print(f"Enhanced cohort shape: {enhanced.shape}")

# Impute missing clinical values with median or mode
for col in ["stage_numeric", "t_stage", "n_stage", "histologic_grade", "lymph_nodes_positive", "tumor_size_mm", "nottingham_index"]:
    if col in enhanced.columns:
        median_val = enhanced[col].median()
        enhanced[col] = enhanced[col].fillna(median_val)

for col in ["chemotherapy", "hormone_therapy", "radiation_therapy", "neoadjuvant_therapy"]:
    if col in enhanced.columns:
        mode_val = enhanced[col].mode()[0] if not enhanced[col].mode().empty else 0
        enhanced[col] = enhanced[col].fillna(mode_val)

# Save
enhanced.to_csv(ENHANCED_OUTPUT, index=False)
print(f"Enhanced cohort saved to {ENHANCED_OUTPUT}")
print(f"Columns: {enhanced.columns.tolist()}")