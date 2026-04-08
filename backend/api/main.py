

"""
Main FastAPI Application for Saudi Genome Backend
Multi-omics breast cancer risk stratification platform
"""
import os
from pathlib import Path

from fastapi import FastAPI, UploadFile, File, HTTPException, Depends, Form
from fastapi.responses import JSONResponse
from fastapi.middleware.cors import CORSMiddleware
from datetime import datetime
from typing import Optional
import logging
import numpy as np
from fastapi.exceptions import RequestValidationError

# SQLAlchemy
from sqlalchemy.orm import Session
from database import Base, engine, get_db
from models.models import Analysis, Patient, Result
from models.schemas import RiskLevel, GeneticVariant, TMEProfile

# Core modules
from core.genomics.transcriptomics import TranscriptomicsAnalyzer
from core.genomics.vcf_parser import VCFParser
from core.analysis.pam50_features import PAM50FeatureExtractor
from core.analysis.tme import TMEAnalyzer
from core.analysis.ctdna import CtDNAAnalyzer
from core.analysis.risk_stratification_final import RiskStratifier, cox_model
from core.reference_data import BREAST_CANCER_GENES
from core.clinical.prognosis import PrognosisCalculator

# ============================================================================
# FASTAPI APPLICATION
# ============================================================================
Base.metadata.create_all(bind=engine)

app = FastAPI(
    title="Saudi Genome API",
    description="Multi-omics breast cancer risk stratification platform",
    version="1.0.0",
)

origins = [
    "http://localhost",
    "http://localhost:3000",
    "https://*.hf.space",  # Hugging Face Spaces
    "https://saudi-genome-api.hf.space",
    os.getenv("CORS_ORIGINS", "*")  # Fallback from env
]

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

@app.exception_handler(RequestValidationError)
async def validation_exception_handler(request, exc):
    logger.error(f"Validation error: {exc.errors()}")
    return JSONResponse(status_code=422, content={"detail": exc.errors()})

# ----------------------------------------------------------------------------
# Global initialisations
# ----------------------------------------------------------------------------
PAM50_EXTRACTOR = PAM50FeatureExtractor(
    Path("core/analysis/genefu_pam50_centroids.csv"),
    Path("data/ror_quantiles.json")
)

# ----------------------------------------------------------------------------
# API Endpoints
# ----------------------------------------------------------------------------
@app.post("/api/analyze")
async def analyze_omics(
    patient_id: Optional[str] = Form(None),
    vcf_file: UploadFile = File(...),
    expression_file: Optional[UploadFile] = None,
    ctdna_file: Optional[UploadFile] = None,
    age: Optional[int] = Form(None),      # optional
    stage: Optional[int] = Form(None),    # optional
    db: Session = Depends(get_db)
):
    print(f"VCF file: {vcf_file.filename}, size: {vcf_file.size}")
    if expression_file:
        print(f"Expression file: {expression_file.filename}, size: {expression_file.size}")
    if ctdna_file:
        print(f"ctDNA file: {ctdna_file.filename}, size: {ctdna_file.size}")

    try:
            # If patient_id missing, generate a temporary one
        if not patient_id or patient_id.strip() == "":
            patient_id = f"TEMP_{datetime.now().strftime('%Y%m%d%H%M%S')}"
            logger.warning(f"Missing patient_id, assigned temporary ID: {patient_id}")
            
        # 1. Patient
        patient = db.query(Patient).filter(Patient.patient_id == patient_id).first()
        if not patient:
            patient = Patient(patient_id=patient_id)
            db.add(patient)
            db.commit()
            db.refresh(patient)

        # 2. Analysis record
        analysis = Analysis(patient_id=patient.id, status="processing", model_version="2.1.0")
        db.add(analysis)
        db.commit()
        db.refresh(analysis)

        # 3. Parse VCF
        vcf_content = (await vcf_file.read()).decode('utf-8')
        variants = VCFParser.parse(vcf_content)

        # 4. Parse expression (optional)
        expr_data = {}
        if expression_file:
            expr_content = (await expression_file.read()).decode('utf-8')
            expr_data = TranscriptomicsAnalyzer.parse_expression(expr_content)

        # 5. Parse ctDNA (optional)
        ctdna_result = None
        if ctdna_file:
            ctdna_content = (await ctdna_file.read()).decode('utf-8')
            ctdna_result = CtDNAAnalyzer.analyze_ctdna(ctdna_content)

        # 6. PAM50 features (real)
        if expr_data:
            expr_dict = {gene: np.log2(info['fpkm'] + 1) for gene, info in expr_data.items()}
            feats = PAM50_EXTRACTOR.compute_features(expr_dict)
            pam50_subtype = feats["subtype"]
            ror_score = feats["ror_score"]
            proliferation_score = feats["proliferation_score"]
            correlations = feats["correlations"]
        else:
            pam50_subtype = "Normal"
            ror_score = 0.0
            proliferation_score = 0.0
            correlations = {}

        # 7. TME Profiling
        tme = TMEAnalyzer.profile_immune_infiltration(expr_data) if expr_data else TMEProfile(
            til_score=0, cd8_t_cells=0, cd4_t_cells=0, macrophages=0, b_cells=0,
            mhc_expression=0, infiltration_status="unknown"
        )
        # Add immune checkpoint score (placeholder if not computed)
        if not hasattr(tme, 'immune_checkpoint_score'):
            tme.immune_checkpoint_score = 0.0

        # 8. Clinical parameters
        age = age if age is not None else 50
        stage = stage if stage is not None else 2

        # 9. Risk Stratification (uses real omics features)
        overall_risk, interpretation, recommendations, additive_score, lp, model_version = RiskStratifier.stratify(
            variants=variants,
            pam50_subtype=pam50_subtype,
            ror_score=ror_score,
            proliferation_score=proliferation_score,
            tme=tme,
            ctdna=ctdna_result,
            age=age,
            stage=stage
        )

        # 10. Prognosis (Ki‑67, proliferation, survival, follow‑up)
        ki67 = PrognosisCalculator.compute_ki67(expr_data) if expr_data else None
        prolif_score = PrognosisCalculator.compute_proliferation_score(expr_data) if expr_data else None

        # Build feature dict for survival prediction (same as in stratify)
        
        # Build feature dict for survival prediction (must match the production model)
        log_ctdna_vaf = -3.0
        if ctdna_result and ctdna_result.detected and ctdna_result.vaf_percent:
            log_ctdna_vaf = np.log10(ctdna_result.vaf_percent + 0.001)

        high_risk_genes = [v["gene"] for v in variants if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "high"]
        moderate_risk_genes = [v["gene"] for v in variants if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "moderate"]

        features = {
            "age": float(age),
            "high_risk_gene": 1.0 if high_risk_genes else 0.0,
            "moderate_risk_gene": 1.0 if moderate_risk_genes else 0.0,
            "til_score_cont": tme.til_score,
            "ror_score": ror_score,
            "proliferation_score": proliferation_score,
            "log_ctdna_vaf": log_ctdna_vaf,
            "subtype_LumA": 1.0 if pam50_subtype == "LumA" else 0.0,
            "subtype_LumB": 1.0 if pam50_subtype == "LumB" else 0.0,
            "subtype_Basal": 1.0 if pam50_subtype == "Basal" else 0.0,
            "subtype_Her2": 1.0 if pam50_subtype == "Her2" else 0.0,
        }
                
        # features.pop("subtype_Normal", None)

        # 5‑year survival probability
        predicted_dfs_5y = cox_model.predict_survival(features, time=5.0)
        # predicted_os_5y = predicted_dfs_5y   # placeholder; could be separate model

        # Follow‑up plan (risk‑based)
        follow_up = PrognosisCalculator.generate_follow_up(overall_risk.value, ctdna_result.detected if ctdna_result else False)

        # 11. Prepare response (exactly as requested)

        result_data = {
            "patient_id": patient_id,
            "model_version": model_version,
            "analysis_date": datetime.now().isoformat(),
            "variants": [
                GeneticVariant(**v, risk_level=RiskLevel.POPULATION).model_dump()
                for v in variants[:10]
            ],
            "pam50_result": {
                "subtype": pam50_subtype,               # string, e.g. "LumA"
                "ror_score": ror_score,
                "proliferation_score": proliferation_score,
                "correlations": correlations,
            },
            "tme_profile": tme.model_dump() if hasattr(tme, 'model_dump') else tme.dict(),
            "ctdna_result": ctdna_result.model_dump() if ctdna_result and hasattr(ctdna_result, 'model_dump') else (ctdna_result.dict() if ctdna_result else None),
            "additive_risk_score": additive_score,
            "linear_predictor": lp,
            "overall_risk": overall_risk.value,
            "risk_interpretation": interpretation,
            "recommendations": [rec.model_dump() for rec in recommendations],
            "statistics": {
                "total_variants": len(variants),
                "high_risk_count": len([v for v in variants if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "high"]),
                "moderate_risk_count": len([v for v in variants if BREAST_CANCER_GENES.get(v["gene"], {}).get("risk") == "moderate"]),
            },
            "ki67": ki67,
            "proliferation_score": prolif_score,
            "predicted_dfs_5y": predicted_dfs_5y,
            "predicted_os_5y": None,
            "follow_up_plan": follow_up,
        }

        # 12. Store result
        result = Result(analysis_id=analysis.id, result_data=result_data)
        analysis.status = "completed"  # type: ignore
        db.add(result)
        db.commit()

        return JSONResponse(content={
            "result_id": str(analysis.id),
            "status": "success",
            "data": result_data,
        })

    except Exception as e:
        import traceback
        traceback.print_exc()
        logger.error(traceback.format_exc())
        raise HTTPException(status_code=500, detail=str(e))

# ----------------------------------------------------------------------------
# Other endpoints (result retrieval, health)
# ----------------------------------------------------------------------------
@app.get("/api/result/{analysis_id}")
async def get_result(analysis_id: int, db: Session = Depends(get_db)):
    result = db.query(Result).filter(Result.analysis_id == analysis_id).first()
    if not result:
        raise HTTPException(status_code=404, detail="Result not found")
    return result.result_data

@app.get("/api/health")
async def health():
    return {"status": "healthy", "service": "Saudi Genome API"}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)