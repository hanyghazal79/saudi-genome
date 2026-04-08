"""
Tumor Microenvironment (TME) Analyzer Module for Saudi Genome Backend
Estimates immune cell infiltration from gene expression signatures
"""

from typing import Dict, List
import numpy as np
from models.schemas import TMEProfile


class TMEAnalyzer:
    """Analyzer for Tumor Microenvironment and immune profiling."""
    
    # Marker genes for immune cell types
    CD8_MARKERS = ["CD8A", "CD8B", "TBX21", "GZMA"]
    CD4_MARKERS = ["CD4", "IL7R", "TCF7"]
    MACRO_MARKERS = ["CD68", "CD14", "CSF1R"]
    B_MARKERS = ["CD19", "CD79A", "MS4A1"]
    MHC_MARKERS = ["HLA-A", "HLA-B", "HLA-DRA"]
    
    @staticmethod
    def _get_signature_score(expr_data: Dict[str, dict], markers: List[str]) -> float:
        """Calculate signature score from marker genes."""
        scores = [expr_data.get(m, {}).get("fpkm", 0) for m in markers]
        return float(np.mean(scores)) if scores else 0.0
    
    @staticmethod
    def profile_immune_infiltration(expr_data: Dict[str, dict]) -> TMEProfile:
        cd8_score = TMEAnalyzer._get_signature_score(expr_data, TMEAnalyzer.CD8_MARKERS)
        cd4_score = TMEAnalyzer._get_signature_score(expr_data, TMEAnalyzer.CD4_MARKERS)
        macro_score = TMEAnalyzer._get_signature_score(expr_data, TMEAnalyzer.MACRO_MARKERS)
        b_score = TMEAnalyzer._get_signature_score(expr_data, TMEAnalyzer.B_MARKERS)
        mhc_score = TMEAnalyzer._get_signature_score(expr_data, TMEAnalyzer.MHC_MARKERS)

        # Use mean of the four immune cell scores (0–100 range, based on FPKM)
        immune_scores = [cd8_score, cd4_score, macro_score, b_score]
        til_score = np.mean(immune_scores) if immune_scores else 0.0
        til_score = min(100.0, til_score)   # cap at 100

        # Thresholds based on clinical literature
        
        if til_score < 10:
            infiltration_status = "cold"
        elif til_score < 30:
            infiltration_status = "warm"
        else:
            infiltration_status = "hot"
        

        return TMEProfile(
            til_score=round(float(til_score), 1),
            cd8_t_cells=round(cd8_score, 2),
            cd4_t_cells=round(cd4_score, 2),
            macrophages=round(macro_score, 2),
            b_cells=round(b_score, 2),
            mhc_expression=round(mhc_score, 2),
            infiltration_status=infiltration_status,
        )