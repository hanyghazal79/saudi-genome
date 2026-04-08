# Saudi Genome Project Structure

```
saudi_genome/
├── deploy.sh                          # Main deployment script
├── docker-compose.yml                 # Docker Compose configuration
├── README.md                          # Project documentation
│
├── backend/                           # Python FastAPI Backend
│   ├── __init__.py
│   ├── database.py                    # Database configuration
│   ├── Dockerfile                     # Backend Docker image
│   ├── requirements.txt               # Python dependencies
│   │
│   ├── api/                           # API Routes
│   │   ├── __init__.py
│   │   └── main.py                    # FastAPI application entry point
│   │
│   ├── core/                          # Core business logic
│   │   ├── __init__.py
│   │   ├── reference_data.py          # Reference data handling
│   │   ├── analysis/                  # Analysis modules
│   │   ├── clinical/                  # Clinical data handling
│   │   ├── genomics/                  # Genomic analysis
│   │   ├── risk/                      # Risk scoring models
│   │   ├── survival/                  # Survival analysis
│   │   └── validation/                # Validation logic
│   │
│   ├── data/                          # Data files and datasets
│   │   ├── combined_study_clinical_data.tsv
│   │   ├── enhanced_cohort_with_clinical.csv
│   │   ├── enhanced_cohort_with_os.csv
│   │   ├── enhanced_cohort.csv
│   │   ├── expression_matrix.csv
│   │   ├── ror_quantiles.json
│   │   ├── test_cohort.csv
│   │   ├── train_cohort.csv
│   │   ├── validation_cohort.csv
│   │   ├── metabric_extracted/        # METABRIC dataset
│   │   └── tcga_extracted/            # TCGA dataset
│   │
│   ├── models/                        # ML Models
│   │   ├── __init__.py
│   │   ├── models.py                  # Model definitions
│   │   ├── schemas.py                 # Data schemas
│   │   ├── multitask_survival_model.pt # Trained model weights
│   │   └── training_lp_distribution.npy
│   │
│   ├── reports/                       # Analysis reports and outputs
│   │   ├── os_metrics.json            # Overall survival metrics
│   │   ├── production_metrics.json
│   │   ├── os_train_log
│   │   ├── os_validation_report.html
│   │   ├── production_validation_report.html
│   │   ├── os_plots/                  # Survival plots
│   │   └── production_plots/          # Production plots
│   │
│   └── scripts/                       # Data processing and training scripts
│       ├── build_enhanced_cohort.py
│       ├── build_expression_matrix.py
│       ├── build_validation_cohort.py
│       ├── compute_ror_quantiles.py
│       ├── train_validate_risk_model_final.py
│       └── validate_model.py
│
├── frontend/                          # Flutter Mobile Application
│   ├── 00_INDEX_START_HERE.md
│   ├── README.md
│   ├── DEPLOYMENT_GUIDE.md
│   ├── SAUDI_GENOME_MVP_SUMMARY.md
│   ├── pubspec.yaml                   # Flutter dependencies
│   ├── Dockerfile                     # Frontend Docker image
│   ├── docker-compose.yml
│   ├── deploy.sh
│   ├── analysis_options.yaml
│   ├── devtools_options.yaml
│   ├── frontend.iml
│   │
│   ├── android/                       # Android build configuration
│   │   ├── build.gradle.kts
│   │   ├── settings.gradle.kts
│   │   ├── gradle.properties
│   │   ├── local.properties
│   │   ├── gradlew
│   │   ├── gradlew.bat
│   │   ├── app/
│   │   └── gradle/
│   │
│   ├── ios/                           # iOS build configuration
│   │   ├── Runner.xcodeproj/
│   │   ├── Runner.xcworkspace/
│   │   ├── Runner/
│   │   ├── RunnerTests/
│   │   └── Flutter/
│   │
│   ├── linux/                         # Linux build configuration
│   │   ├── CMakeLists.txt
│   │   ├── flutter/
│   │   └── runner/
│   │
│   ├── macos/                         # macOS build configuration
│   │   ├── Runner.xcodeproj/
│   │   ├── Runner.xcworkspace/
│   │   ├── Runner/
│   │   ├── RunnerTests/
│   │   └── Flutter/
│   │
│   ├── windows/                       # Windows build configuration
│   │
│   ├── web/                           # Web build configuration
│   │
│   ├── lib/                           # Dart/Flutter source code
│   │   ├── main.dart                  # Application entry point
│   │   ├── saudi_genome_provider_old.dart
│   │   ├── config/                    # Configuration
│   │   ├── providers/                 # State management
│   │   ├── screens/                   # UI screens
│   │   ├── services/                  # Business logic services
│   │   └── widgets/                   # Reusable UI components
│   │
│   ├── assets/                        # Static assets
│   │   └── images/
│   │
│   ├── test/                          # Tests
│   │   └── widget_test.dart
│   │
│   └── build/                         # Build output
│       └── reports/
│
├── infra/                             # Infrastructure configuration
│   ├── init-db.sql                    # Database initialization script
│   ├── nginx.conf                     # Nginx web server configuration
│   └── ssl/                           # SSL certificates
│
├── scripts/                           # Project-level scripts
│   └── deploy.sh                      # Deployment script
│
├── test_data/                         # Test datasets
│   ├── P001_LuminalA/
│   ├── P002_HER2Plus/
│   ├── P002_LuminalB/
│   └── P003_TNBC/
│
├── uploads/                           # User uploaded files
│
└── logs/                              # Application logs
```

## Project Overview

**Saudi Genome** is a full-stack genomic analysis and risk prediction platform with:

### Backend (Python)
- **Type**: FastAPI REST API
- **Purpose**: Genomic data processing, clinical analysis, and ML model serving
- **Key Features**: 
  - Risk scoring and survival prediction models
  - Clinical and genomic data integration
  - Multi-task learning models
  - Data validation and analysis

### Frontend (Flutter)
- **Type**: Cross-platform mobile application
- **Platforms**: Android, iOS, Web, macOS, Linux, Windows
- **Purpose**: User interface for genomic analysis and clinical decision support

### Infrastructure
- **Containerization**: Docker & Docker Compose for orchestration
- **Database**: SQL-based (MySQL/PostgreSQL)
- **Web Server**: Nginx with SSL support

### Data
- **Datasets**: METABRIC, TCGA
- **Cohorts**: Train, validation, test cohorts with clinical enrichment
- **Format**: CSV, TSV, JSON

### Models
- **Primary Model**: Multitask Survival Prediction Model
- **Outputs**: Risk scores, survival metrics, clinical recommendations
