"""
Data Models and Enums for Saudi Genome Backend
Pydantic models for request/response handling
"""

from pydantic import BaseModel
from typing import List, Dict, Optional
from enum import Enum


class RiskLevel(str, Enum):
    HIGH = "High Risk"
    MODERATE = "Moderate Risk"
    INCREASED = "Increased Risk"
    VUS = "Variant of Uncertain Significance"
    POPULATION = "Population Risk"


class MolecularSubtype(str, Enum):
    LUMINAL_A = "Luminal A"
    LUMINAL_B = "Luminal B"
    HER2_ENRICHED = "HER2-enriched"
    TNBC = "Triple Negative"
    NORMAL_LIKE = "Normal-like"


class GeneticVariant(BaseModel):
    chromosome: str
    position: int
    ref: str
    alt: str
    gene: str
    rsid: Optional[str] = None
    consequence: Optional[str] = None
    gnomad_af: Optional[float] = None          # add default None
    clinvar_significance: Optional[str] = None # add default None
    risk_level: RiskLevel = RiskLevel.POPULATION


class ExpressionProfile(BaseModel):
    gene: str
    fpkm: float
    log2_expression: float
    percentile: int


class TMEProfile(BaseModel):
    til_score: float
    cd8_t_cells: float
    cd4_t_cells: float
    macrophages: float
    b_cells: float
    mhc_expression: float
    infiltration_status: str
    immune_checkpoint_score: float = 0.0   # add this



class CtDNAResult(BaseModel):
    detected: bool
    vaf_percent: Optional[float]
    mutation_count: Optional[int]
    mrd_status: str


class PAM50Result(BaseModel):
    subtype: MolecularSubtype
    confidence: float
    er_status: str
    pr_status: str
    her2_status: str


class Recommendation(BaseModel):
    priority: str
    title: str
    description: str
    rationale: str
    escat_tier: Optional[str]


class AnalysisResult(BaseModel):
    patient_id: str
    analysis_date: str
    variants: List[GeneticVariant]
    expression_profile: Optional[List[ExpressionProfile]]
    pam50_result: PAM50Result
    tme_profile: TMEProfile
    ctdna_result: Optional[CtDNAResult]
    overall_risk: RiskLevel
    risk_interpretation: str
    recommendations: List[Recommendation]
    statistics: Dict