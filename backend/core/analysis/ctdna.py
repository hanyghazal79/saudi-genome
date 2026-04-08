"""
ctDNA (Circulating Tumor DNA) Analyzer Module for Saudi Genome Backend
Analyzes liquid biopsy data for minimal residual disease detection
"""

from typing import Optional
import numpy as np
from models.schemas import CtDNAResult


class CtDNAAnalyzer:
    """Analyzer for circulating tumor DNA (liquid biopsy) data."""
    
    @staticmethod
    def analyze_ctdna(file_content: Optional[str]) -> Optional[CtDNAResult]:
        """
        Parse ctDNA (cell-free DNA) mutation file.
        Format: mutation, vaf_percent, coverage
        
        Args:
            file_content: Raw ctDNA CSV file content as string
            
        Returns:
            CtDNAResult with MRD status, or None if no data
        """
        if not file_content:
            return None
        
        lines = file_content.strip().split('\n')
        mutations = []
        vafs = []
        
        for line in lines[1:]:  # Skip header
            if not line.strip():
                continue
            parts = line.split(',')
            if len(parts) >= 2:
                try:
                    vaf = float(parts[1])
                    vafs.append(vaf)
                    mutations.append(parts[0].strip())
                except ValueError:
                    continue
        
        if not mutations:
            return CtDNAResult(
                detected=False,
                vaf_percent=None,
                mutation_count=None,
                mrd_status="Undetectable"
            )
        
        avg_vaf = float(np.mean(vafs))
        
        # Determine MRD status based on VAF
        if avg_vaf > 0.1:
            mrd_status = "Detectable - High"
        elif avg_vaf > 0.01:
            mrd_status = "Detectable - Low"
        else:
            mrd_status = "Borderline"
        
        return CtDNAResult(
            detected=True,
            vaf_percent=round(avg_vaf, 3),
            mutation_count=len(mutations),
            mrd_status=mrd_status,
        )