import 'package:flutter/material.dart';
import '../services/api_client.dart';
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
  ctdna("ctDNA", "Liquid Biopsy (Cell-free DNA)"),
  methylation("Methylation", "Epigenomics"),
  protein("Proteomics", "Protein Abundance");

  final String label;
  final String description;
  const OmicsFileType(this.label, this.description);
}

// ============================================================================
// ENHANCED ANALYSIS PROVIDER
// ============================================================================

class SaudiGenomeProvider with ChangeNotifier {
  final SaudiGenomeAPIClient _apiClient = SaudiGenomeAPIClient();

  // File management
  final Map<OmicsFileType, OmicsFile?> _uploadedFiles = {
    OmicsFileType.vcf: null,
    OmicsFileType.expression: null,
    OmicsFileType.protein: null,
    OmicsFileType.methylation: null,
    OmicsFileType.ctdna: null,
  };

  // Patient Info
  String? _patientId;
  String? _patientName;
  String? _patientAge;
  String? _patientGender;

  // Analysis state
  bool _isAnalyzing = false;
  Map<String, dynamic>? _result;
  String? _error;
  ProgressState _progressState = ProgressState.initial();

  String? _resultId;
  String? get resultId => _resultId;
  // Getters
  bool get isAnalyzing => _isAnalyzing;
  Map<String, dynamic>? get result => _result;
  String? get error => _error;
  ProgressState get progressState => _progressState;
  Map<OmicsFileType, OmicsFile?> get uploadedFiles => _uploadedFiles;

  String? get patientId => _patientId;
  String? get patientName => _patientName;
  String? get patientAge => _patientAge;
  String? get patientGender => _patientGender;

  bool get hasVCFFile => _uploadedFiles[OmicsFileType.vcf] != null;
  bool get hasExpressionFile =>
      _uploadedFiles[OmicsFileType.expression] != null;
  bool get hasCtDNAFile => _uploadedFiles[OmicsFileType.ctdna] != null;

  int get uploadedFileCount =>
      _uploadedFiles.values.where((f) => f != null).length;

  List<OmicsFile> get uploadedFilesList =>
      _uploadedFiles.values.whereType<OmicsFile>().toList();

  // =========================================================================
  // PATIENT INFO MANAGEMENT
  // =========================================================================
  void setPatientInfo({String? name, String? age, String? gender}) {
    _patientName = name;
    _patientAge = age;
    _patientGender = gender;
    notifyListeners();
  }

  void setPatientId(String value) {
    _patientId = value;
    notifyListeners();
  }

  void setPatientName(String value) {
    _patientName = value;
    notifyListeners();
  }

  void setPatientAge(String value) {
    _patientAge = value;
    notifyListeners();
  }

  void setPatientGender(String value) {
    _patientGender = value;
    notifyListeners();
  }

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
    final progress = (stepIndex + 1) / totalSteps;

    _progressState = _progressState.copyWith(
      currentStep: step,
      stepIndex: stepIndex,
      totalSteps: totalSteps,
      percentProgress: progress,
    );
    notifyListeners();
  }

  // =========================================================================
  // ANALYSIS EXECUTION
  // =========================================================================

  Future<void> runAnalysis(String patientId) async {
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
      // Initial steps
      _updateProgress(AnalysisStep.selectFiles);
      await Future.delayed(const Duration(milliseconds: 300));

      _updateProgress(AnalysisStep.uploadVCF);
      final vcfFile = _uploadedFiles[OmicsFileType.vcf]!;
      final expressionFile = _uploadedFiles[OmicsFileType.expression];
      final ctdnaFile = _uploadedFiles[OmicsFileType.ctdna];

      _updateProgress(AnalysisStep.parseVCF);
      final response = await _apiClient.submitAnalysis(
        patientId: patientId,
        vcfBytes: vcfFile.bytes,
        expressionBytes: expressionFile?.bytes,
        ctdnaBytes: ctdnaFile?.bytes,
      );

      final String resultId = response['result_id'].toString();
      final Map<String, dynamic> resultData = response['data'];

      // Store resultData and resultId for later retrieval
      _result = resultData;
      _resultId = resultId;   // add a new variable in the provider

      // Simulate progress for clinical analysis steps while backend processes/polling occurs
      _updateProgress(AnalysisStep.uploadExpression);
      await Future.delayed(const Duration(milliseconds: 400));
      _updateProgress(AnalysisStep.pam50Classification);
      await Future.delayed(const Duration(milliseconds: 600));
      _updateProgress(AnalysisStep.tmeAnalysis);
      await Future.delayed(const Duration(milliseconds: 500));
      _updateProgress(AnalysisStep.ctdnaAnalysis);
      await Future.delayed(const Duration(milliseconds: 400));
      _updateProgress(AnalysisStep.riskStratification);
      await Future.delayed(const Duration(milliseconds: 700));
      _updateProgress(AnalysisStep.recommendations);
      await Future.delayed(const Duration(milliseconds: 500));

      // Polling for persistent database result
      int attempts = 0;
      while (attempts < 30) {
        _result = await _apiClient.getResult(resultId);
        if (_result != null) break;
        await Future.delayed(const Duration(seconds: 2));
        attempts++;
      }

      if (_result != null) {
        _updateProgress(AnalysisStep.complete);
      } else {
        throw Exception("Analysis timeout: Result not found");
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isAnalyzing = false;
      notifyListeners();
    }
  }


  // In clearAnalysis() and reset():
  void clearAnalysis() {
    _result = null;
    _resultId = null;   // <-- add
    _progressState = ProgressState.initial();
    _error = null;
    notifyListeners();
  }

  void reset() {
    clearAllFiles();
    clearAnalysis();
    _resultId = null;   // <-- add
    _patientId = null;
    _patientName = null;
    _patientAge = null;
    _patientGender = null;
  }
}
