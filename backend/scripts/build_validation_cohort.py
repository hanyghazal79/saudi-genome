#!/usr/bin/env python
"""
Build validation cohort from cBioPortal downloads.
Handles METABRIC microarray & TCGA RNA-seq.
"""

import tarfile
import pandas as pd
import numpy as np
from pathlib import Path
import glob
import re

DATA_DIR = Path("data")
OUTPUT_CSV = DATA_DIR / "validation_cohort.csv"

HIGH_RISK_GENES = ["BRCA1", "BRCA2", "TP53"]
MODERATE_RISK_GENES = ["PTEN", "CDH1", "STK11", "PALB2", "CHEK2", "RAD51C", "BRIP1"]
TME_MARKERS = ["CD8A", "CD8B", "TBX21", "GZMA", "CD4", "IL7R", "TCF7",
               "CD68", "CD14", "CSF1R", "CD19", "CD79A", "MS4A1"]

def extract_tar_gz(tar_path, extract_to):
    extract_to.mkdir(parents=True, exist_ok=True)
    with tarfile.open(tar_path, "r:gz") as tar:
        tar.extractall(path=extract_to, filter='data')  # Python 3.14+ compatible
    print(f"Extracted {tar_path}")

# ----------------------------------------------------------------------
# 1. Extract archives
# ----------------------------------------------------------------------
metabric_dir = DATA_DIR / "metabric_extracted"
tcga_dir = DATA_DIR / "tcga_extracted"

if not metabric_dir.exists():
    extract_tar_gz(DATA_DIR / "brca_metabric.tar.gz", metabric_dir)
if not tcga_dir.exists():
    extract_tar_gz(DATA_DIR / "brca_tcga_pan_can_atlas_2018.tar.gz", tcga_dir)

# ----------------------------------------------------------------------
# 2. Clinical data – flexible column mapping
# ----------------------------------------------------------------------
clinical_path = DATA_DIR / "combined_study_clinical_data.tsv"
clinical_df = pd.read_csv(clinical_path, sep="\t", low_memory=False)
print("Clinical data columns:", list(clinical_df.columns))

# Map possible names
def find_column(possible_names):
    for name in possible_names:
        if name in clinical_df.columns:
            return name
    return None

patient_col = find_column(["Patient ID", "PATIENT_ID", "patient_id"])
os_months_col = find_column(["Overall Survival (Months)", "OS_MONTHS", "overall_survival_months"])
os_status_col = find_column(["Overall Survival Status", "OS_STATUS", "overall_survival_status"])
age_col = find_column(["Age at Diagnosis", "AGE_AT_DIAGNOSIS", "age_at_diagnosis"])
stage_col = find_column(["Neoplasm Disease Stage American Joint Committee on Cancer Code", "AJCC_PATHOLOGIC_TUMOR_STAGE", "stage"])

if not all([patient_col, os_months_col, os_status_col, age_col, stage_col]):
    missing = [c for c in [patient_col, os_months_col, os_status_col, age_col, stage_col] if c is None]
    raise KeyError(f"Missing clinical columns: {missing}")

clinical_subset = clinical_df[[patient_col, os_months_col, os_status_col, age_col, stage_col]].copy()
clinical_subset.columns = ["patient_id", "duration", "os_status_raw", "age", "stage_raw"]

# Convert duration to numeric
clinical_subset["duration"] = pd.to_numeric(clinical_subset["duration"], errors="coerce")
clinical_subset["event"] = clinical_subset["os_status_raw"].astype(str).str.contains("DECEASED|Dead", case=False, na=False).astype(int)
clinical_subset["age"] = pd.to_numeric(clinical_subset["age"], errors="coerce")
# Stage: extract number
def extract_stage(s):
    if pd.isna(s):
        return np.nan
    s = str(s).upper()
    roman = {"I":1, "II":2, "III":3, "IV":4}
    for rom, num in roman.items():
        if rom in s:
            return num
    nums = re.findall(r'\d+', s)
    if nums:
        return int(nums[0])
    return np.nan
clinical_subset["stage"] = clinical_subset["stage_raw"].apply(extract_stage)

# Drop only rows missing survival (duration or event) – others can be imputed later
survival_complete = clinical_subset.dropna(subset=["patient_id", "duration", "event"])
print(f"Patients with survival data: {len(survival_complete)}")

# Impute missing age with median, stage with mode
median_age = survival_complete["age"].median()
mode_stage = survival_complete["stage"].mode().iloc[0] if not survival_complete["stage"].mode().empty else 2
survival_complete["age"] = survival_complete["age"].fillna(median_age)
survival_complete["stage"] = survival_complete["stage"].fillna(mode_stage)
survival_complete = survival_complete.dropna(subset=["age", "stage"])  # should be all filled now

print(f"After imputation: {len(survival_complete)} patients")

# ----------------------------------------------------------------------
# 3. Mutation data (MAF)
# ----------------------------------------------------------------------
def process_mutations(extracted_dir):
    maf_files = glob.glob(str(extracted_dir / "**/*.maf"), recursive=True)
    if not maf_files:
        maf_files = glob.glob(str(extracted_dir / "**/data_mutations*.txt"), recursive=True)
    if not maf_files:
        return pd.DataFrame()
    dfs = []
    for f in maf_files:
        df = pd.read_csv(f, sep="\t", comment="#", low_memory=False)
        dfs.append(df)
    mut = pd.concat(dfs, ignore_index=True)
    sample_col = next((c for c in ["Tumor_Sample_Barcode", "Sample_ID", "sample_id", "PATIENT_ID"] if c in mut.columns), None)
    if not sample_col:
        return pd.DataFrame()
    mut["patient_id"] = mut[sample_col].astype(str).str[:12]
    grouped = mut.groupby("patient_id")["Hugo_Symbol"].apply(set).reset_index()
    grouped.columns = ["patient_id", "mutated_genes"]
    grouped["high_risk_gene"] = grouped["mutated_genes"].apply(lambda g: 1 if any(x in HIGH_RISK_GENES for x in g) else 0)
    grouped["moderate_risk_gene"] = grouped["mutated_genes"].apply(lambda g: 1 if any(x in MODERATE_RISK_GENES for x in g) else 0)
    return grouped[["patient_id", "high_risk_gene", "moderate_risk_gene"]]

metabric_mut = process_mutations(metabric_dir)
tcga_mut = process_mutations(tcga_dir)
all_mut = pd.concat([metabric_mut, tcga_mut], ignore_index=True).drop_duplicates("patient_id")
print(f"Mutation flags: {len(all_mut)} patients")

# ----------------------------------------------------------------------
# 4. Expression data – handle both microarray and RNA-seq
# ----------------------------------------------------------------------
def process_expression(extracted_dir):
    # Try RNA-seq first
    expr_files = glob.glob(str(extracted_dir / "**/data_mrna_seq_v2_rsem*.txt"), recursive=True)
    if expr_files:
        expr = pd.read_csv(expr_files[0], sep="\t", index_col=0)
        expr_t = expr.T
        expr_t["patient_id"] = expr_t.index.str[:12]
    else:
        # Try METABRIC microarray
        microarray = glob.glob(str(extracted_dir / "**/data_mrna_illumina_microarray.txt"), recursive=True)
        if microarray:
            expr = pd.read_csv(microarray[0], sep="\t", index_col=0)
            # Usually genes as rows, samples as columns? Check shape
            if expr.shape[0] > expr.shape[1]:
                expr = expr.T  # transpose if needed
            expr_t = expr.copy()
            # METABRIC sample IDs are in columns; need to extract patient ID from sample name
            # Usually sample names like "MB-0000" – keep as is
            expr_t["patient_id"] = expr_t.index
        else:
            return pd.DataFrame()
    # Compute TIL score
    available = [g for g in TME_MARKERS if g in expr_t.columns]
    if not available:
        return pd.DataFrame()
    expr_t["til_score"] = expr_t[available].mean(axis=1)
    threshold = expr_t["til_score"].quantile(0.2)
    expr_t["tme_cold"] = (expr_t["til_score"] < threshold).astype(int)
    return expr_t[["patient_id", "til_score", "tme_cold"]].drop_duplicates("patient_id")

metabric_expr = process_expression(metabric_dir)
tcga_expr = process_expression(tcga_dir)
all_expr = pd.concat([metabric_expr, tcga_expr], ignore_index=True).drop_duplicates("patient_id")
print(f"Expression features: {len(all_expr)} patients")

# ----------------------------------------------------------------------
# 5. Merge and save
# ----------------------------------------------------------------------
validation = survival_complete.merge(all_mut, on="patient_id", how="left")
validation = validation.merge(all_expr, on="patient_id", how="left")

# Fill missing with defaults
validation["high_risk_gene"] = validation["high_risk_gene"].fillna(0).astype(int)
validation["moderate_risk_gene"] = validation["moderate_risk_gene"].fillna(0).astype(int)
validation["tme_cold"] = validation["tme_cold"].fillna(0).astype(int)
validation["til_score"] = validation["til_score"].fillna(0)
validation["log_ctdna_vaf"] = -3.0

final_cols = ["patient_id", "duration", "event", "age", "stage",
              "high_risk_gene", "moderate_risk_gene", "tme_cold", "log_ctdna_vaf"]
validation = validation[final_cols].dropna(subset=["duration", "event"])  # survival must be present
print(f"Final validation cohort size: {len(validation)}")

validation.to_csv(OUTPUT_CSV, index=False)
print(f"Saved to {OUTPUT_CSV}")