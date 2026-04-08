import 'package:flutter/foundation.dart';
import 'dart:typed_data';

// ============================================================================
// PROGRESS TRACKING MODEL
// ============================================================================

enum AnalysisStep {
  selectFiles("Select Files"),
  uploadVCF("Uploading VCF"),
  parseVCF("Parsing VCF Variants"),
  uploadExpression("Uploading Expression Data"),
  pam50Classification("PAM50 Classification"),
  tmeAnalysis("TME & Immune Profiling"),
  ctdnaAnalysis("ctDNA Analysis"),
  riskStratification("Risk Stratification"),
  recommendations("Generating Recommendations"),
  complete("Analysis Complete");

  final String displayName;
  const AnalysisStep(this.displayName);
}

class ProgressState {
  final AnalysisStep currentStep;
  final int stepIndex;
  final int totalSteps;
  final double percentProgress;

  ProgressState({
    required this.currentStep,
    required this.stepIndex,
    required this.totalSteps,
    required this.percentProgress,
  });

  factory ProgressState.initial() {
    return ProgressState(
      currentStep: AnalysisStep.selectFiles,
      stepIndex: 0,
      totalSteps: AnalysisStep.values.length,
      percentProgress: 0.0,
    );
  }

  ProgressState copyWith({
    AnalysisStep? currentStep,
    int? stepIndex,
    int? totalSteps,
    double? percentProgress,
  }) {
    return ProgressState(
      currentStep: currentStep ?? this.currentStep,
      stepIndex: stepIndex ?? this.stepIndex,
      totalSteps: totalSteps ?? this.totalSteps,
      percentProgress: percentProgress ?? this.percentProgress,
    );
  }
}

// ============================================================================
// MULTI-FILE UPLOAD MODELS
// ============================================================================

class OmicsFile {
  final String name;
  final Uint8List bytes;
  final OmicsFileType type;
  final int sizeBytes;
  final DateTime uploadedAt;

  OmicsFile({
    required this.name,
    required this.bytes,
    required this.type,
    required this.sizeBytes,
    required this.uploadedAt,
  });

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(2)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String get mimeType {
    switch (type) {
      case OmicsFileType.vcf:
        return 'text/plain';
      case OmicsFileType.expression:
        return 'text/csv';
      case OmicsFileType.protein:
        return 'text/csv';
      case OmicsFileType.methylation:
        return 'text/csv';
      case OmicsFileType.ctdna:
        return 'text/csv';
    }
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'type': type.name,
    'size_bytes': sizeBytes,
    'uploaded_at': uploadedAt.toIso8601String(),
  };
}

enum OmicsFileType {
  vcf("VCF", "Genomic Variants"),
  expression("Expression", "Transcriptomics (RNA-seq)"),
  protein("Proteomics", "Protein Abundance"),
  methylation("Methylation", "Epigenomics"),
  ctdna("ctDNA", "Liquid Biopsy (Cell-free DNA)");

  final String label;
  final String description;
  const OmicsFileType(this.label, this.description);
}

// ============================================================================
// ENHANCED ANALYSIS PROVIDER
// ============================================================================

class SaudiGenomeProvider with ChangeNotifier {
  // File management
  final Map<OmicsFileType, OmicsFile?> _uploadedFiles = {
    OmicsFileType.vcf: null,
    OmicsFileType.expression: null,
    OmicsFileType.protein: null,
    OmicsFileType.methylation: null,
    OmicsFileType.ctdna: null,
  };

  // Analysis state
  Map<String, dynamic>? _result;
  bool _isAnalyzing = false;
  String? _error;
  ProgressState _progressState = ProgressState.initial();

  // Getters
  Map<OmicsFileType, OmicsFile?> get uploadedFiles => _uploadedFiles;
  Map<String, dynamic>? get result => _result;
  bool get isAnalyzing => _isAnalyzing;
  String? get error => _error;
  ProgressState get progressState => _progressState;

  bool get hasVCFFile => _uploadedFiles[OmicsFileType.vcf] != null;
  bool get hasExpressionFile =>
      _uploadedFiles[OmicsFileType.expression] != null;
  bool get hasCtDNAFile => _uploadedFiles[OmicsFileType.ctdna] != null;

  int get uploadedFileCount =>
      _uploadedFiles.values.where((f) => f != null).length;

  List<OmicsFile> get uploadedFilesList =>
      _uploadedFiles.values.whereType<OmicsFile>().toList();

  // =========================================================================
  // FILE MANAGEMENT
  // =========================================================================

  void setOmicsFile(OmicsFileType type, String name, Uint8List bytes) {
    _uploadedFiles[type] = OmicsFile(
      name: name,
      bytes: bytes,
      type: type,
      sizeBytes: bytes.length,
      uploadedAt: DateTime.now(),
    );
    _error = null;
    notifyListeners();
  }

  void removeOmicsFile(OmicsFileType type) {
    _uploadedFiles[type] = null;
    notifyListeners();
  }

  void clearAllFiles() {
    _uploadedFiles.clear();
    for (final type in OmicsFileType.values) {
      _uploadedFiles[type] = null;
    }
    notifyListeners();
  }

  // =========================================================================
  // PROGRESS TRACKING
  // =========================================================================

  void _updateProgress(AnalysisStep step) {
    final stepIndex = AnalysisStep.values.indexOf(step);
    final totalSteps = AnalysisStep.values.length;
    final percentProgress = ((stepIndex + 1) / totalSteps * 100).toInt();

    _progressState = _progressState.copyWith(
      currentStep: step,
      stepIndex: stepIndex,
      totalSteps: totalSteps,
      percentProgress: percentProgress / 100.0,
    );
    notifyListeners();
  }

  // =========================================================================
  // ANALYSIS EXECUTION
  // =========================================================================

  Future<void> analyzeOmics(String patientId) async {
    if (!hasVCFFile) {
      _error = 'VCF file is required';
      notifyListeners();
      return;
    }

    _isAnalyzing = true;
    _error = null;
    _progressState = ProgressState.initial();
    notifyListeners();

    try {
      // Step 1: Validate files
      _updateProgress(AnalysisStep.selectFiles);
      await Future.delayed(const Duration(milliseconds: 300));

      // Step 2: Upload VCF
      _updateProgress(AnalysisStep.uploadVCF);
      final vcfFile = _uploadedFiles[OmicsFileType.vcf]!;
      await Future.delayed(const Duration(milliseconds: 500));

      // Step 3: Parse VCF
      _updateProgress(AnalysisStep.parseVCF);
      // In production: call backend API
      // final variants = await _parseVCF(vcfFile);
      await Future.delayed(const Duration(milliseconds: 800));

      // Step 4: Process Expression Data
      if (hasExpressionFile) {
        _updateProgress(AnalysisStep.uploadExpression);
        await Future.delayed(const Duration(milliseconds: 400));
      }

      // Step 5: PAM50 Classification
      _updateProgress(AnalysisStep.pam50Classification);
      // In production: call backend PAM50 service
      await Future.delayed(const Duration(milliseconds: 600));

      // Step 6: TME Analysis
      _updateProgress(AnalysisStep.tmeAnalysis);
      // In production: call backend TME service
      await Future.delayed(const Duration(milliseconds: 700));

      // Step 7: ctDNA Analysis (if file provided)
      if (hasCtDNAFile) {
        _updateProgress(AnalysisStep.ctdnaAnalysis);
        await Future.delayed(const Duration(milliseconds: 500));
      }

      // Step 8: Risk Stratification
      _updateProgress(AnalysisStep.riskStratification);
      // In production: aggregate results from all services
      await Future.delayed(const Duration(milliseconds: 800));

      // Step 9: Generate Recommendations
      _updateProgress(AnalysisStep.recommendations);
      // In production: call backend recommendations service
      await Future.delayed(const Duration(milliseconds: 600));

      // Step 10: Complete
      _updateProgress(AnalysisStep.complete);

      // Mock result (replace with actual API call in production)
      _result = {
        'patient_id': patientId,
        'analysis_date': DateTime.now().toIso8601String(),
        'overall_risk': 'Moderate Risk',
        'pam50_subtype': 'Luminal A',
        'til_score': 45.3,
        'infiltration_status': 'warm',
        'variants_count': 12,
        'high_risk_variants': 2,
        'recommendations': [
          {
            'priority': 'high',
            'title': 'Hormone Therapy',
            'description': 'Consider tamoxifen or aromatase inhibitors',
          },
          {
            'priority': 'medium',
            'title': 'Surveillance Schedule',
            'description': 'Clinical follow-up every 3-6 months',
          },
        ],
      };

      notifyListeners();
    } catch (e, stackTrace) {
      _error = 'Analysis failed: ${e.toString()}';
      // In production: log to error tracking service
      debugPrint('Error: $e\n$stackTrace');
    } finally {
      _isAnalyzing = false;
      notifyListeners();
    }
  }

  void clearAnalysis() {
    _result = null;
    _progressState = ProgressState.initial();
    _error = null;
    notifyListeners();
  }

  void reset() {
    clearAllFiles();
    clearAnalysis();
  }
}
