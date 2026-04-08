"""
VCF Parser Module for Saudi Genome Backend
Parses Variant Call Format (VCF) files and extracts variant information
"""

from typing import List, Dict
from core.reference_data import BREAST_CANCER_GENES


class VCFParser:
    """Parser for VCF (Variant Call Format) files."""
    
    @staticmethod
    def parse(file_content: str) -> List[Dict]:
        """
        Parse VCF format and extract variant information.
        
        Args:
            file_content: Raw VCF file content as string
            
        Returns:
            List of dictionaries containing variant information
        """
        lines = file_content.strip().split('\n')
        variants = []
        
        for line in lines:
            # Skip comment lines and empty lines
            if line.startswith('#') or not line.strip():
                continue
            
            parts = line.split('\t')
            if len(parts) < 5:
                continue
            
            chrom = parts[0].replace('chr', '')
            pos = int(parts[1])
            ref = parts[3]
            alt = parts[4].split(',')[0]
            
            # Find gene based on coordinates
            gene = None
            for gene_name, coords in BREAST_CANCER_GENES.items():
                if coords["chr"] == chrom and coords["start"] <= pos <= coords["end"]:
                    gene = gene_name
                    break
            
            if gene:
                variants.append({
                    "chromosome": chrom,
                    "position": pos,
                    "ref": ref,
                    "alt": alt,
                    "gene": gene,
                    "rsid": parts[2] if parts[2] != "." else None,
                    "consequence": parts[7].split(';')[0] if len(parts) > 7 else "Unknown",
                })
        
        return variants