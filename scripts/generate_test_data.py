#!/usr/bin/env python3
"""
Generate synthetic multi-omics test data for Saudi Genome platform.
Creates three realistic patient profiles: Luminal A, HER2+, TNBC
"""

import csv
from pathlib import Path

# ============================================================================
# PATIENT 1: LUMINAL A (ER+/PR+/HER2-)
# ============================================================================

def generate_luminal_a_vcf():
    """Luminal A profile: moderate genetic risk, hormone responsive"""
    return """##fileformat=VCFv4.2
##INFO=<ID=CSQ,Type=String>
##INFO=<ID=AF,Type=Float>
#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO
17\t43044295\trs1234567\tA\tT\t100\tPASS\tCSQ=missense_variant;AF=0.001
13\t32889611\trs9876543\tC\tG\t95\tPASS\tCSQ=missense_variant;AF=0.002
17\t7565097\trs1111111\tG\tA\t88\tPASS\tCSQ=synonymous_variant;AF=0.003
10\t87933147\trs2222222\tT\tC\t85\tPASS\tCSQ=missense_variant;AF=0.0015
16\t68798954\trs3333333\tA\tG\t92\tPASS\tCSQ=intron_variant;AF=0.004
"""

def generate_luminal_a_expression():
    """Luminal A: high ER/PR, low HER2, endocrine-sensitive signature"""
    return """gene,fpkm,log2_expression
ESR1,68.5,6.10
PGR,52.3,5.71
GATA3,41.2,5.37
FOXA1,38.9,5.29
MYC,15.3,3.94
ERBB2,3.2,1.68
GRB7,2.8,1.49
KRT5,1.2,0.26
EGFR,2.5,1.32
CD8A,8.5,3.09
CD4,6.3,2.66
CD68,5.2,2.38
MS4A1,4.1,2.04
HLA-A,22.5,4.49
HLA-DRA,18.3,4.19
"""

def generate_luminal_a_ctdna():
    """Luminal A: low ctDNA burden (excellent prognosis)"""
    return """mutation,vaf_percent,coverage
PIK3CA:p.Asp350Asn,0.15,5200
ESR1:p.Leu536Ser,0.08,5100
BRCA1:p.Trp1837Ter,0.0,5000
"""

# ============================================================================
# PATIENT 2: HER2-ENRICHED (HER2+)
# ============================================================================

def generate_her2_enriched_vcf():
    """HER2+ profile: high genetic risk, trastuzumab responsive"""
    return """##fileformat=VCFv4.2
##INFO=<ID=CSQ,Type=String>
##INFO=<ID=AF,Type=Float>
#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO
17\t43044295\trs1234567\tA\tT\t112\tPASS\tCSQ=frameshift_variant;AF=0.008
13\t32889611\trs9876543\tC\tG\t118\tPASS\tCSQ=missense_variant;AF=0.006
17\t37844393\trs5555555\tG\tC\t150\tPASS\tCSQ=missense_variant;AF=0.015
17\t37877000\trs6666666\tA\tT\t145\tPASS\tCSQ=missense_variant;AF=0.012
6\t151650000\trs7777777\tC\tT\t98\tPASS\tCSQ=intron_variant;AF=0.004
"""

def generate_her2_enriched_expression():
    """HER2+: high ERBB2/GRB7, low ER/PR, proliferation genes up"""
    return """gene,fpkm,log2_expression
ERBB2,95.3,6.57
GRB7,78.5,6.30
MYC,48.3,5.60
CCND1,55.2,5.79
ESR1,8.5,3.09
PGR,6.2,2.63
GATA3,12.3,3.62
KRT5,2.1,1.07
CD8A,15.3,3.94
CD4,12.8,3.68
CD68,11.2,3.49
MS4A1,8.5,3.09
HLA-A,28.5,4.84
HLA-DRA,25.3,4.66
CTLA4,9.2,3.20
"""

def generate_her2_enriched_ctdna():
    """HER2+: moderate ctDNA (typical for advanced disease)"""
    return """mutation,vaf_percent,coverage
ERBB2:p.Ile655Val,2.5,5000
TP53:p.Arg175His,1.8,4950
PIK3CA:p.His1047Arg,1.2,4900
MYC:amplification,3.1,5100
"""

# ============================================================================
# PATIENT 3: TRIPLE NEGATIVE (TNBC)
# ============================================================================

def generate_tnbc_vcf():
    """TNBC profile: highest genetic risk, immunotherapy responsive"""
    return """##fileformat=VCFv4.2
##INFO=<ID=CSQ,Type=String>
##INFO=<ID=AF,Type=Float>
#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO
17\t43044295\trs1234567\tA\tT\t150\tPASS\tCSQ=frameshift_variant;AF=0.025
13\t32889611\trs9876543\tC\tG\t152\tPASS\tCSQ=frameshift_variant;AF=0.028
17\t7565097\trs1111111\tG\tA\t145\tPASS\tCSQ=missense_variant;AF=0.018
17\t7568000\trs8888888\tT\tC\t148\tPASS\tCSQ=frameshift_variant;AF=0.022
10\t87933147\trs2222222\tT\tC\t140\tPASS\tCSQ=missense_variant;AF=0.012
16\t68798954\trs3333333\tA\tG\t138\tPASS\tCSQ=frameshift_variant;AF=0.016
"""

def generate_tnbc_expression():
    """TNBC: low ER/PR/HER2, high immune infiltration, proliferation"""
    return """gene,fpkm,log2_expression
ESR1,2.1,1.07
PGR,1.8,0.85
ERBB2,2.5,1.32
KRT5,42.3,5.41
EGFR,38.5,5.27
MYC,52.1,5.70
CCNE1,48.3,5.60
TP53,35.2,5.14
CD8A,68.5,6.10
CD4,58.3,5.86
CD68,52.5,5.71
MS4A1,48.2,5.59
CTLA4,32.5,5.02
PDL1,28.3,4.82
HLA-A,45.3,5.51
HLA-DRA,42.1,5.40
TBX21,35.8,5.16
GZMA,42.5,5.41
"""

def generate_tnbc_ctdna():
    """TNBC: high ctDNA burden with multiple driver mutations"""
    return """mutation,vaf_percent,coverage
BRCA1:p.Tyr188Stop,8.5,5000
TP53:p.Arg248Gln,6.2,4950
TP53:p.Trp53Ter,5.8,4900
PTEN:frameshift,4.3,5050
PIK3CA:p.Glu545Asp,3.2,5000
MYC:amplification,7.1,5100
"""

# ============================================================================
# FILE GENERATION
# ============================================================================

def create_test_data(output_dir: str = "test_data"):
    """Generate all synthetic test files"""
    Path(output_dir).mkdir(exist_ok=True)
    
    patients = [
        {
            "name": "P001_LuminalA",
            "vcf": generate_luminal_a_vcf(),
            "expression": generate_luminal_a_expression(),
            "ctdna": generate_luminal_a_ctdna(),
        },
        {
            "name": "P002_HER2Plus",
            "vcf": generate_her2_enriched_vcf(),
            "expression": generate_her2_enriched_expression(),
            "ctdna": generate_her2_enriched_ctdna(),
        },
        {
            "name": "P003_TNBC",
            "vcf": generate_tnbc_vcf(),
            "expression": generate_tnbc_expression(),
            "ctdna": generate_tnbc_ctdna(),
        },
    ]
    
    for patient in patients:
        patient_dir = Path(output_dir) / patient["name"]
        patient_dir.mkdir(exist_ok=True)
        
        # Write VCF
        vcf_file = patient_dir / f"{patient['name']}.vcf"
        vcf_file.write_text(patient["vcf"])
        print(f"✓ Created {vcf_file}")
        
        # Write Expression
        expr_file = patient_dir / f"{patient['name']}_expression.csv"
        expr_file.write_text(patient["expression"])
        print(f"✓ Created {expr_file}")
        
        # Write ctDNA
        ctdna_file = patient_dir / f"{patient['name']}_ctdna.csv"
        ctdna_file.write_text(patient["ctdna"])
        print(f"✓ Created {ctdna_file}")
    
    # Create README
    readme = Path(output_dir) / "README.md"
    readme.write_text("""# Saudi Genome Test Data

## Synthetic Patient Profiles

### P001_LuminalA
- **Subtype**: Luminal A (ER+/PR+/HER2-)
- **Risk Level**: Moderate
- **Characteristics**:
  - Hormone-responsive
  - ER/PR highly expressed
  - Low HER2 expression
  - Warm immune infiltration (~45 TIL%)
  - Low ctDNA burden
- **Expected Recommendations**:
  - Hormone therapy (tamoxifen/aromatase inhibitors)
  - Standard chemotherapy (optional)
  - Regular surveillance

### P002_HER2Plus
- **Subtype**: HER2-enriched
- **Risk Level**: High
- **Characteristics**:
  - ERBB2/GRB7 amplification
  - High proliferation
  - ER/PR negative/low
  - Warm immune infiltration
  - Moderate ctDNA burden
- **Expected Recommendations**:
  - HER2-directed therapy (trastuzumab, pertuzumab)
  - Taxane-based chemotherapy
  - Checkpoint inhibitor consideration

### P003_TNBC
- **Subtype**: Triple Negative
- **Risk Level**: Highest
- **Characteristics**:
  - No ER/PR/HER2 expression
  - High genomic instability (multiple TP53 mutations)
  - Hot immune infiltration (~68 TIL%, CD8+ enriched)
  - High ctDNA burden
  - BRCA1 mutation carrier
- **Expected Recommendations**:
  - Immunotherapy + chemotherapy (pembrolizumab + paclitaxel)
  - PARP inhibitor consideration (BRCA1 mutant)
  - Close MRD monitoring
  - Germline testing counseling

## Usage

```bash
# Upload files to Saudi Genome
# 1. Select VCF file
# 2. Optionally add expression and ctDNA files
# 3. Enter patient ID
# 4. Start analysis

# Expected analysis time: 30-60 seconds
# Results include: risk stratification, molecular subtyping, TME analysis, 
#                  clinical recommendations
```
""")
    print(f"✓ Created {readme}")

if __name__ == "__main__":
    create_test_data()
    print("\n✅ Test data generation complete!")
