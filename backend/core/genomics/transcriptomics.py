"""
Transcriptomics Analyzer Module for Saudi Genome Backend
Parses RNA-seq expression data and computes gene expression profiles
"""

from typing import Dict


class TranscriptomicsAnalyzer:
    """Analyzer for transcriptomics (RNA-seq) expression data."""
    
    @staticmethod
    def parse_expression(file_content: str) -> Dict[str, dict]:
        """
        Parse expression matrix (CSV format: gene, FPKM, log2(FPKM)).
        
        Args:
            file_content: Raw CSV file content as string
            
        Returns:
            Dictionary mapping gene names to expression values
            {'gene': {'fpkm': float, 'log2': float}}
        """
        data = {}
        lines = file_content.strip().split('\n')
        
        for line in lines[1:]:  # Skip header
            if not line.strip():
                continue
            parts = line.split(',')
            if len(parts) >= 3:
                gene = parts[0].strip()
                try:
                    fpkm = float(parts[1])
                    log2_expr = float(parts[2])
                    data[gene] = {"fpkm": fpkm, "log2": log2_expr}
                except ValueError:
                    continue
        
        return data

    # @staticmethod
    # def compute_percentiles(expr_data: Dict[str, dict]) -> Dict[str, int]:
    #     """Compute expression percentiles across cohort."""
    #     percentiles = {}
    #     values = list(expr_data.values())
    #     
    #     for gene, value in expr_data.items():
    #         expr_val = value.get("log2", value.get("fpkm", 0))
    #         percentile = int(np.percentile(values, expr_val * 10) if values else 50)
    #         percentiles[gene] = percentile
    #     
    #     return percentiles