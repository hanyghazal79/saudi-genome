"""
Reference Data for Saudi Genome Backend
Gene coordinates, PAM50 signatures, and drug sensitivity data
"""

# Breast cancer gene coordinates (chromosome, start, end, risk level)
BREAST_CANCER_GENES = {
    "BRCA1": {"chr": "17", "start": 43044295, "end": 43125483, "risk": "high"},
    "BRCA2": {"chr": "13", "start": 32889611, "end": 32973805, "risk": "high"},
    "TP53": {"chr": "17", "start": 7565097, "end": 7590863, "risk": "high"},
    "PTEN": {"chr": "10", "start": 87933147, "end": 87971930, "risk": "moderate"},
    "CDH1": {"chr": "16", "start": 68798954, "end": 68863236, "risk": "moderate"},
    "STK11": {"chr": "19", "start": 1102387, "end": 1137170, "risk": "moderate"},
    "PALB2": {"chr": "16", "start": 23603160, "end": 23639368, "risk": "moderate"},
    "CHEK2": {"chr": "22", "start": 29121087, "end": 29137325, "risk": "moderate"},
    "BARD1": {"chr": "2", "start": 212267600, "end": 212367100, "risk": "low"},
    "RAD51C": {"chr": "17", "start": 56775500, "end": 56802900, "risk": "moderate"},
    "RAD51D": {"chr": "17", "start": 33637000, "end": 33722000, "risk": "low"},
    "BRIP1": {"chr": "17", "start": 61886903, "end": 61934235, "risk": "moderate"},
    "ESR1": {"chr": "6", "start": 151643650, "end": 151880661, "risk": "moderate"},
    "PGR": {"chr": "11", "start": 100904589, "end": 100957815, "risk": "moderate"},
    "ERBB2": {"chr": "17", "start": 37844393, "end": 37880825, "risk": "moderate"},
}

# PAM50 gene signature weights (gene: (cluster, weight))
PAM50_GENES = {
    "ESR1": (0, 1), "FOXA1": (0, 0.8), "GATA3": (0, 0.9),
    "SPP1": (0, 0.5), "GAPDH": (0, 0.7), "ERBB2": (1, 0.9),
    "GRB7": (1, 0.85), "PGDFRB": (0, 0.6), "KRT5": (0, 0.7),
}

# GDSC drug sensitivity data
GDSC_SENSITIVITY = {
    "BRCA1": {"drugs": ["Platinum agents", "PARP inhibitors"], "sensitivity": 0.85},
    "BRCA2": {"drugs": ["Platinum agents", "PARP inhibitors"], "sensitivity": 0.80},
    "TP53": {"drugs": ["Anthracyclines", "Taxanes"], "sensitivity": 0.75},
    "ERBB2": {"drugs": ["Trastuzumab", "Pertuzumab"], "sensitivity": 0.88},
}