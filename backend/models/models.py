from sqlalchemy import Column, Integer, String, DateTime, Boolean, DECIMAL, ForeignKey, Text, JSON
from sqlalchemy.orm import relationship
from datetime import datetime, timezone
from database import Base

class User(Base):
    __tablename__ = "users"
    id = Column(Integer, primary_key=True)
    username = Column(String(100), unique=True, nullable=False)
    email = Column(String(100), unique=True, nullable=False)
    password_hash = Column(String(255), nullable=False)
    role = Column(String(50), default="clinician")
    created_at = Column(DateTime, default=datetime.now(timezone.utc))
    analyses = relationship("Analysis", back_populates="created_by_user")

class Patient(Base):
    __tablename__ = "patients"
    id = Column(Integer, primary_key=True)
    patient_id = Column(String(100), unique=True, nullable=False)
    first_name = Column(String(100))
    last_name = Column(String(100))
    created_at = Column(DateTime, default=datetime.now(timezone.utc))
    analyses = relationship("Analysis", back_populates="patient")

class Analysis(Base):
    __tablename__ = "analyses"
    id = Column(Integer, primary_key=True)
    model_version = Column(String(20), default="1.0.0")
    patient_id = Column(Integer, ForeignKey("patients.id"), nullable=False)
    analysis_date = Column(DateTime, default=datetime.now(timezone.utc))
    status = Column(String(50), default="pending")
    overall_risk = Column(String(50))
    pam50_subtype = Column(String(100))
    til_score = Column(DECIMAL(5, 2))
    infiltration_status = Column(String(50))
    ctdna_vaf = Column(DECIMAL(5, 3))
    created_by = Column(Integer, ForeignKey("users.id"))
    
    patient = relationship("Patient", back_populates="analyses")
    variants = relationship("Variant", back_populates="analysis", cascade="all, delete-orphan")
    result = relationship("Result", uselist=False, back_populates="analysis", cascade="all, delete-orphan")
    created_by_user = relationship("User", back_populates="analyses")

class Variant(Base):
    __tablename__ = "variants"
    id = Column(Integer, primary_key=True)
    analysis_id = Column(Integer, ForeignKey("analyses.id"), nullable=False)
    gene = Column(String(100))
    chromosome = Column(String(5))
    position = Column(Integer)
    ref = Column(String(255))
    alt = Column(String(255))
    consequence = Column(String(100))
    risk_level = Column(String(50))
    analysis = relationship("Analysis", back_populates="variants")

class Result(Base):
    __tablename__ = "results"
    id = Column(Integer, primary_key=True)
    analysis_id = Column(Integer, ForeignKey("analyses.id"), nullable=False)
    result_data = Column(JSON)
    pdf_path = Column(String(255))
    analysis = relationship("Analysis", back_populates="result")

class AuditLog(Base):
    __tablename__ = "audit_logs"
    id = Column(Integer, primary_key=True)
    user_id = Column(Integer, ForeignKey("users.id"))
    action = Column(String(100))
    patient_id = Column(Integer, ForeignKey("patients.id"))
    details = Column(Text)
    timestamp = Column(DateTime, default=datetime.now(timezone.utc))
    
class ValidationJob(Base):
    __tablename__ = "validation_jobs"
    id = Column(Integer, primary_key=True)
    status = Column(String(50), default="pending")   # pending, running, completed, failed
    progress = Column(Integer, default=0)            # 0-100
    current_step = Column(String(100))
    started_at = Column(DateTime, default=datetime.now(timezone.utc))
    completed_at = Column(DateTime, nullable=True)
    report_path = Column(String(255), nullable=True)   # path to PDF or markdown report
    metrics_json = Column(JSON, nullable=True)         # C-index, AUC, etc.
    error_message = Column(Text, nullable=True)