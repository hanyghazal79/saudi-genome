-- Saudi Genome Platform - PostgreSQL Initialization Script
-- Creates tables for storing analysis results and patient data

CREATE SCHEMA IF NOT EXISTS genome;

-- Patient data table
CREATE TABLE IF NOT EXISTS genome.patients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    patient_id VARCHAR(100) UNIQUE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Analysis results table
CREATE TABLE IF NOT EXISTS genome.analysis_results (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    patient_id VARCHAR(100) NOT NULL REFERENCES genome.patients(patient_id),
    analysis_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    overall_risk VARCHAR(50),
    pam50_subtype VARCHAR(50),
    til_score FLOAT,
    infiltration_status VARCHAR(20),
    result_data JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Variant data table
CREATE TABLE IF NOT EXISTS genome.variants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    analysis_id UUID NOT NULL REFERENCES genome.analysis_results(id),
    chromosome VARCHAR(2),
    position INTEGER,
    gene VARCHAR(50),
    risk_level VARCHAR(50),
    consequence VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create indices for faster queries
CREATE INDEX IF NOT EXISTS idx_patient_id ON genome.patients(patient_id);
CREATE INDEX IF NOT EXISTS idx_analysis_patient ON genome.analysis_results(patient_id);
CREATE INDEX IF NOT EXISTS idx_variant_analysis ON genome.variants(analysis_id);
CREATE INDEX IF NOT EXISTS idx_analysis_date ON genome.analysis_results(analysis_date);

-- Create views for common queries
CREATE OR REPLACE VIEW genome.recent_analyses AS
SELECT 
    p.patient_id,
    ar.overall_risk,
    ar.pam50_subtype,
    ar.til_score,
    ar.analysis_date
FROM genome.analysis_results ar
JOIN genome.patients p ON ar.patient_id = p.patient_id
ORDER BY ar.analysis_date DESC
LIMIT 100;
