#!/usr/bin/env python
"""Build unified expression matrix from TCGA and METABRIC."""
import pandas as pd
from pathlib import Path

TCGA_EXPR = Path("data/tcga_extracted/brca_tcga_pan_can_atlas_2018/data_mrna_seq_v2_rsem.txt")
METABRIC_EXPR = Path("data/metabric_extracted/brca_metabric/data_mrna_illumina_microarray.txt")
OUTPUT = Path("data/expression_matrix.csv")

# ----------------------------------------------------------------------------
# Load TCGA (RNA-seq)
# ----------------------------------------------------------------------------
tcga = pd.read_csv(TCGA_EXPR, sep="\t", index_col=0).T
# Keep only primary tumor samples (sample IDs ending with "01")
tcga = tcga[tcga.index.str.endswith("01")]
# Extract patient ID (first 12 characters)
tcga["patient_id"] = tcga.index.str[:12]
# Aggregate multiple samples per patient by median
tcga = tcga.groupby("patient_id").median().T
# Remove duplicate gene names (keep first)
tcga = tcga[~tcga.index.duplicated(keep='first')]
print(f"TCGA: {tcga.shape[0]} genes, {tcga.shape[1]} patients")

# ----------------------------------------------------------------------------
# Load METABRIC (microarray)
# ----------------------------------------------------------------------------
meta = pd.read_csv(METABRIC_EXPR, sep="\t", index_col=0).T
# METABRIC sample IDs are already patient IDs
meta["patient_id"] = meta.index
# Aggregate if any duplicates (should not happen, but safe)
meta = meta.groupby("patient_id").median().T
# Remove duplicate gene names
meta = meta[~meta.index.duplicated(keep='first')]
print(f"METABRIC: {meta.shape[0]} genes, {meta.shape[1]} patients")

# ----------------------------------------------------------------------------
# Combine on common genes
# ----------------------------------------------------------------------------
common_genes = tcga.index.intersection(meta.index)
print(f"Common genes: {len(common_genes)}")
tcga_common = tcga.loc[common_genes]
meta_common = meta.loc[common_genes]
combined = pd.concat([tcga_common, meta_common], axis=1)
# Remove any duplicate patient columns (in case a patient appears in both studies – unlikely)
combined = combined.loc[:, ~combined.columns.duplicated()]
print(f"Combined matrix: {combined.shape[0]} genes, {combined.shape[1]} patients")

# ----------------------------------------------------------------------------
# Save
# ----------------------------------------------------------------------------
combined.to_csv(OUTPUT)
print(f"Saved expression matrix to {OUTPUT}")