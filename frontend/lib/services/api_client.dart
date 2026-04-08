import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class SaudiGenomeAPIClient {
  late final Dio _dio;
  final String baseUrl = 'http://localhost:8000';

  SaudiGenomeAPIClient() {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
      ),
    );
  }

  Future<Map<String, dynamic>> submitAnalysis({
    required String patientId,
    required Uint8List vcfBytes,
    Uint8List? expressionBytes,
    Uint8List? ctdnaBytes,
  }) async {
    if (kDebugMode) {
      print('Sending VCF: ${vcfBytes.length} bytes');
      if (expressionBytes != null) print('Sending Expression: ${expressionBytes.length} bytes');
      if (ctdnaBytes != null) print('Sending ctDNA: ${ctdnaBytes.length} bytes');
    }
    FormData formData = FormData.fromMap({
      'patient_id': patientId,
      'vcf_file': MultipartFile.fromBytes(
        vcfBytes,
        filename: '${patientId}_sample.vcf',
      ),
      if (expressionBytes != null)
        'expression_file': MultipartFile.fromBytes(
          expressionBytes,
          filename: '${patientId}_expression.csv',
        ),
      if (ctdnaBytes != null)
        'ctdna_file': MultipartFile.fromBytes(
          ctdnaBytes,
          filename: '${patientId}_ctdna.csv',
        ),
    });

    final response = await _dio.post('/api/analyze', data: formData);
    return response.data;
  }

  Future<Map<String, dynamic>> getResult(String resultId) async {
    final response = await _dio.get('/api/result/$resultId');
    return response.data;
  }
}
