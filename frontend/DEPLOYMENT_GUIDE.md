# Saudi Genome Platform - Deployment & Integration Guide

## Overview

Saudi Genome is a comprehensive multi-omics breast cancer risk stratification platform combining:
- **Genomics** (VCF variant analysis)
- **Transcriptomics** (RNA-seq expression profiling)
- **Proteomics** (protein abundance)
- **Epigenomics** (methylation data)
- **Liquid Biopsy** (ctDNA/circulating tumor DNA)
- **Molecular Subtyping** (PAM50 classification)
- **Tumor Microenvironment (TME)** and immune profiling
- **Clinical Actionability** (ESCAT tier recommendations)

---

## Project Structure

```
saudi-genome/
├── backend/
│   ├── saudi_genome_backend.py        # FastAPI main application
│   ├── requirements.txt                # Python dependencies
│   ├── Dockerfile.backend              # Backend container config
│   ├── config.py                       # Configuration management
│   └── schemas/
│       ├── models.py                   # Pydantic data models
│       └── responses.py                # API response schemas
├── frontend/
│   ├── lib/
│   │   ├── main.dart                   # Flutter app entry
│   │   ├── providers/
│   │   │   └── saudi_genome_provider.dart
│   │   ├── screens/
│   │   │   ├── home_screen.dart
│   │   │   └── results_screen.dart
│   │   ├── widgets/
│   │   │   ├── saudi_genome_ui_widgets.dart
│   │   │   ├── progress_indicator.dart
│   │   │   └── file_manager.dart
│   │   └── services/
│   │       └── api_client.dart
│   ├── web/
│   ├── pubspec.yaml
│   └── Dockerfile.frontend
├── infra/
│   ├── docker-compose.yml              # Full stack orchestration
│   ├── nginx.conf                      # Web server config
│   ├── init-db.sql                     # Database initialization
│   └── ssl/                            # SSL certificates
├── docs/
│   ├── DEPLOYMENT.md                   # This file
│   ├── API_REFERENCE.md                # API documentation
│   ├── DATA_FORMATS.md                 # Input/output formats
│   └── CLINICAL_INTERPRETATION.md      # Risk assessment logic
└── tests/
    ├── test_vcf_parser.py
    ├── test_pam50.py
    └── test_api.py
```

---

## Deployment Modes

### Mode 1: Local Development (Docker Compose - Recommended)

#### Prerequisites
- Docker & Docker Compose
- Flutter SDK (for frontend dev)
- Git

#### Quick Start

```bash
# Clone repository
git clone https://github.com/your-org/saudi-genome.git
cd saudi-genome

# Copy example environment file
cp .env.example .env

# Build and start all services
docker-compose up -d

# Services will be available at:
# - Frontend:  http://localhost:80
# - Backend:   http://localhost:8000
# - pgAdmin:   http://localhost:5050
# - Redis:     localhost:6379
# - Postgres:  localhost:5432
```

#### Access Services

**Frontend (Flutter Web)**
```
URL: http://localhost
Features:
  - Multi-file upload (VCF, expression, ctDNA)
  - Real-time progress tracking with step indicators
  - Interactive results dashboard
  - PDF report export
```

**Backend API** (OpenAPI docs)
```
URL: http://localhost:8000/docs
Endpoints:
  POST   /api/analyze           - Submit analysis job
  GET    /api/result/{id}       - Retrieve results
  POST   /api/export-pdf/{id}   - Export report
  GET    /api/health            - Service health check
```

**Database (pgAdmin)**
```
URL: http://localhost:5050
Credentials:
  Email:    admin@saudi-genome.local
  Password: admin_password
```

---

### Mode 2: Production Kubernetes Deployment

#### Prerequisites
- Kubernetes cluster (EKS, GKE, AKS, or on-prem)
- kubectl configured
- Helm 3+
- Domain name & SSL certificates

#### Helm Chart

```bash
# Add Saudi Genome Helm repo
helm repo add saudi-genome https://charts.saudi-genome.sa
helm repo update

# Install chart
helm install saudi-genome saudi-genome/platform \
  --namespace saudi-genome --create-namespace \
  --values values-prod.yaml

# Verify deployment
kubectl get pods -n saudi-genome
kubectl logs deployment/saudi-genome-backend -n saudi-genome
```

#### values-prod.yaml Example
```yaml
backend:
  replicas: 3
  image:
    repository: your-registry/saudi-genome-backend
    tag: 1.0.0
  resources:
    requests:
      cpu: 500m
      memory: 1Gi
    limits:
      cpu: 2000m
      memory: 4Gi
  env:
    DATABASE_URL: postgresql://user:pass@postgres-svc:5432/saudi_genome
    REDIS_URL: redis://redis-svc:6379
    ENVIRONMENT: production

frontend:
  replicas: 2
  image:
    repository: your-registry/saudi-genome-frontend
    tag: 1.0.0

postgres:
  enabled: true
  persistence:
    size: 100Gi

redis:
  enabled: true
  persistence:
    size: 10Gi

ingress:
  enabled: true
  host: saudi-genome.sa
  tls: true
  certIssuer: letsencrypt-prod
```

---

## Integration Guide: Flutter Frontend ↔ FastAPI Backend

### 1. API Client Setup (Flutter)

**File: `lib/services/api_client.dart`**

```dart
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class SaudiGenomeAPIClient {
  late final Dio _dio;
  final String baseUrl = dotenv.env['BACKEND_URL'] ?? 'http://localhost:8000';

  SaudiGenomeAPIClient() {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        contentType: Headers.multipartFormDataContentType,
      ),
    );
    
    // Add interceptors
    _dio.interceptors.add(LoggingInterceptor());
  }

  /// Submit analysis job with multi-omics files
  Future<AnalysisResponse> submitAnalysis({
    required String patientId,
    required Uint8List vcfBytes,
    Uint8List? expressionBytes,
    Uint8List? ctdnaBytes,
  }) async {
    try {
      FormData formData = FormData.fromMap({
        'patient_id': patientId,
        'vcf_file': MultipartFile.fromBytes(vcfBytes, filename: 'sample.vcf'),
        if (expressionBytes != null)
          'expression_file': MultipartFile.fromBytes(
            expressionBytes,
            filename: 'expression.csv',
          ),
        if (ctdnaBytes != null)
          'ctdna_file': MultipartFile.fromBytes(
            ctdnaBytes,
            filename: 'ctdna.csv',
          ),
      });

      final response = await _dio.post(
        '/api/analyze',
        data: formData,
        onSendProgress: (int sent, int total) {
          // Emit upload progress
          print('Upload progress: ${(sent / total * 100).toStringAsFixed(0)}%');
        },
      );

      return AnalysisResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// Retrieve analysis results
  Future<AnalysisResult> getResult(String resultId) async {
    try {
      final response = await _dio.get('/api/result/$resultId');
      return AnalysisResult.fromJson(response.data);
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// Export result as PDF
  Future<Uint8List> exportPDF(String resultId) async {
    try {
      final response = await _dio.get(
        '/api/export-pdf/$resultId',
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data);
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  String _handleDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
        return 'Connection timeout - check backend availability';
      case DioExceptionType.sendTimeout:
        return 'Request timeout - file may be too large';
      case DioExceptionType.receiveTimeout:
        return 'Response timeout - analysis taking longer than expected';
      case DioExceptionType.badResponse:
        return 'Server error: ${e.response?.statusCode}';
      default:
        return 'Network error: ${e.message}';
    }
  }
}
```

### 2. Provider Integration

**File: `lib/providers/saudi_genome_provider.dart`** (Enhanced snippet)

```dart
class SaudiGenomeProvider with ChangeNotifier {
  late final SaudiGenomeAPIClient _apiClient;
  
  SaudiGenomeProvider() {
    _apiClient = SaudiGenomeAPIClient();
  }

  Future<void> analyzeOmics(String patientId) async {
    // ... validation code ...
    
    try {
      // Call backend
      final response = await _apiClient.submitAnalysis(
        patientId: patientId,
        vcfBytes: _uploadedFiles[OmicsFileType.vcf]!.bytes,
        expressionBytes: _uploadedFiles[OmicsFileType.expression]?.bytes,
        ctdnaBytes: _uploadedFiles[OmicsFileType.ctdna]?.bytes,
      );

      // Poll for results
      final resultId = response.resultId;
      int pollAttempts = 0;
      while (pollAttempts < 120) { // 2 minute timeout
        _updateProgress(AnalysisStep.riskStratification);
        
        try {
          _result = await _apiClient.getResult(resultId);
          _updateProgress(AnalysisStep.complete);
          notifyListeners();
          break;
        } on Exception {
          await Future.delayed(const Duration(seconds: 1));
          pollAttempts++;
        }
      }
    } catch (e) {
      _error = 'Analysis error: $e';
    } finally {
      _isAnalyzing = false;
      notifyListeners();
    }
  }

  Future<void> downloadReport(String resultId) async {
    try {
      final pdfBytes = await _apiClient.exportPDF(resultId);
      // Save to device or share
      await _saveFileToDownloads('report_$resultId.pdf', pdfBytes);
    } catch (e) {
      _error = 'Report export failed: $e';
      notifyListeners();
    }
  }
}
```

### 3. UI Integration

**File: `lib/screens/home_screen.dart`** (Integration snippet)

```dart
class HomeScreen extends StatefulWidget {
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer<SaudiGenomeProvider>(
        builder: (context, provider, _) {
          return SingleChildScrollView(
            child: Column(
              children: [
                // File Manager Widget
                MultiOmicsFileManager(provider: provider),
                
                const SizedBox(height: 24),
                
                // Progress Indicator (visible during analysis)
                if (provider.isAnalyzing)
                  AnalysisProgressIndicator(
                    progressState: provider.progressState,
                    isAnalyzing: provider.isAnalyzing,
                  ),
                
                const SizedBox(height: 24),
                
                // Analyze Button
                ElevatedButton.icon(
                  onPressed: provider.isAnalyzing
                      ? null
                      : () {
                    provider.analyzeOmics(_patientIdController.text);
                    
                    // Navigate to results when complete
                    Future.delayed(const Duration(seconds: 1), () {
                      if (mounted && provider.result != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ResultsScreen(
                              result: provider.result!,
                            ),
                          ),
                        );
                      }
                    });
                  },
                  icon: const Icon(Icons.analytics),
                  label: Text(
                    provider.isAnalyzing ? 'Analyzing...' : 'Start Analysis',
                  ),
                ),
                
                // Error display
                if (provider.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: SnackBar(
                      content: Text(provider.error!),
                      backgroundColor: Colors.red,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
```

---

## Input File Formats

### VCF (Variant Call Format)
```
##fileformat=VCFv4.2
#CHROM	POS	ID	REF	ALT	QUAL	FILTER	INFO
17	43044295	rs1234567	A	T	100	PASS	CONSEQUENCE=missense_variant;AF=0.001
13	32889611	.	C	G	150	PASS	CSQ=frameshift_variant;CLNSIG=Pathogenic
```

### Expression Data (CSV)
```
gene,fpkm,log2_expression
ESR1,45.3,5.51
BRCA1,2.1,1.07
TP53,8.5,3.09
ERBB2,12.3,3.62
...
```

### ctDNA (Liquid Biopsy) Data
```
mutation,vaf_percent,coverage
BRCA1:p.Tyr188Stop,2.3,5000
TP53:p.Arg248Gln,0.45,4800
...
```

---

## Testing

### Unit Tests (Python)

```bash
cd backend
pytest tests/ -v --cov=. --cov-report=html

# Run specific test
pytest tests/test_pam50.py::test_luminal_a_classification -v
```

### Integration Tests (Dart)

```bash
cd frontend
flutter test test/integration/ -v
```

### E2E Test Workflow

```bash
# 1. Start services
docker-compose up -d

# 2. Run E2E tests
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/full_workflow_test.dart

# 3. Verify result
curl http://localhost:8000/api/health
```

---

## Performance Optimization

### Backend Optimization

1. **Database Indexing**
   ```sql
   CREATE INDEX idx_variants_gene_patient ON variants(gene, patient_id);
   CREATE INDEX idx_results_patient_date ON results(patient_id, analysis_date);
   ```

2. **Caching Strategy**
   ```python
   @cached(cache=RedisCache(), ttl=3600)
   async def get_gene_reference_data(gene: str):
       # Cache gene metadata for 1 hour
       return await fetch_from_database(gene)
   ```

3. **Async Processing**
   ```python
   # Use Celery for long-running tasks
   @app.post("/api/analyze-async")
   async def analyze_async(patient_id: str, files: List[UploadFile]):
       task = analyze_task.delay(patient_id, files)
       return {"task_id": task.id}
   ```

### Frontend Optimization

1. **Lazy Loading**
   ```dart
   final resultsFuture = _apiClient.getResult(resultId);
   // Use FutureBuilder for lazy UI rendering
   ```

2. **Progressive Upload**
   ```dart
   // Upload files sequentially to prevent memory exhaustion
   for (final file in files) {
     await _uploadFile(file);
   }
   ```

---

## Monitoring & Logging

### Backend Logs

```bash
# View backend logs
docker logs -f saudi-genome-backend

# Structure logging (JSON output)
# Logs include: timestamp, level, service, user_id, request_id, duration_ms
```

### Frontend Analytics

```dart
// Log analysis completion
FirebaseAnalytics.instance.logEvent(
  name: 'analysis_complete',
  parameters: {
    'patient_id': patientId,
    'duration_seconds': analysisTime,
    'file_count': uploadedFileCount,
    'overall_risk': result.overallRisk,
  },
);
```

---

## Security Considerations

### Data Protection

1. **HIPAA Compliance**
   - All patient data encrypted at rest (AES-256)
   - TLS 1.3 for data in transit
   - Audit logging for all data access
   - No data stored in logs

2. **Input Validation**
   ```python
   # Validate file sizes
   if len(file_content) > 50 * 1024 * 1024:  # 50 MB limit
       raise HTTPException(status_code=413, detail="File too large")
   
   # Validate VCF format
   if not content.startswith("##fileformat=VCFv4"):
       raise ValueError("Invalid VCF format")
   ```

3. **API Authentication** (Production)
   ```python
   from fastapi.security import HTTPBearer, HTTPAuthCredential
   
   security = HTTPBearer()
   
   @app.post("/api/analyze")
   async def analyze(credentials: HTTPAuthCredential = Depends(security)):
       token = credentials.credentials
       # Verify JWT token
       payload = jwt.decode(token, SECRET_KEY, algorithms=["HS256"])
       return await process_analysis(payload['patient_id'])
   ```

---

## Troubleshooting

### Common Issues

**Issue: Frontend cannot connect to backend**
```bash
# Check backend is running
curl http://localhost:8000/api/health

# Check CORS configuration
docker logs saudi-genome-backend | grep -i cors

# Verify network
docker network ls
docker network inspect saudi-genome-net
```

**Issue: Analysis hangs or times out**
```bash
# Monitor backend resources
docker stats saudi-genome-backend

# Check database performance
docker exec saudi-genome-postgres \
  psql -U genomics -d saudi_genome -c "SELECT * FROM pg_stat_statements ORDER BY total_time DESC LIMIT 5;"

# Increase timeouts if needed
# Edit docker-compose.yml: adjust timeout values
```

**Issue: Database migration errors**
```bash
# Reset database
docker-compose down -v
docker-compose up -d postgres
docker exec saudi-genome-postgres psql -U genomics -d saudi_genome < init-db.sql
```

---

## Release Management

### Version Bumping
```bash
# Automated versioning
git tag -a v1.0.0 -m "Saudi Genome v1.0.0 - Multi-omics release"
git push origin v1.0.0
```

### CI/CD Pipeline (GitHub Actions)
```yaml
name: Deploy Saudi Genome
on:
  push:
    tags: ['v*']
jobs:
  build-and-push:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - uses: docker/build-push-action@v5
        with:
          push: true
          tags: your-registry/saudi-genome:${{ github.ref_name }}
```

---

## Support & Documentation

- **API Reference**: `docs/API_REFERENCE.md`
- **Clinical Interpretation**: `docs/CLINICAL_INTERPRETATION.md`
- **Data Formats**: `docs/DATA_FORMATS.md`
- **Contributing**: `CONTRIBUTING.md`
- **License**: Apache 2.0

---

## Next Steps

1. ✅ Deploy using Docker Compose
2. ✅ Upload sample VCF/expression files
3. ✅ Run test analysis
4. ✅ Review results dashboard
5. ⏳ Configure production environment
6. ⏳ Set up monitoring and alerting
7. ⏳ Establish data governance policies

**Support**: support@saudi-genome.sa
