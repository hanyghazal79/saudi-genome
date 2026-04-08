import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'dart:typed_data';
import 'package:printing/printing.dart';

class ClinicalReportPDFGenerator {

  static String _getDisplayStatus(String status) {
    switch (status.toLowerCase()) {
      case 'hot': return 'HOT';
      case 'warm': return 'WARM';
      case 'cold': return 'COLD';
      default: return status.toUpperCase();
    }
  }

  static Future<Uint8List> generateReport({
    required Map<String, dynamic> analysisResult,
    required String patientName,
    required String patientAge,
    required String patientGender,
  }) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        header: (context) => _buildHeader(),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              'SAUDI GENOME - CLINICAL ANALYSIS REPORT',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 20),
          _buildSection('Patient Information', [
            _buildRow('Patient ID', analysisResult['patient_id'] ?? 'N/A'),
            _buildRow('Name', patientName.isNotEmpty ? patientName : 'Not provided'),
            _buildRow('Age', patientAge),
            _buildRow('Gender', patientGender),
            _buildRow(
              'Analysis Date',
              _formatDate(analysisResult['analysis_date']),
            ),
          ]),

          _buildSection('Clinical Summary', [
            _buildRow(
              'Overall Risk Assessment',
              analysisResult['overall_risk'] ?? 'Unknown',
              boldValue: true,
              valueColor: _getRiskColor(analysisResult['overall_risk']),
            ),
            _buildRow(
              'Molecular Subtype',
              analysisResult['pam50_subtype'] ?? 'Unknown',
            ),
            _buildRow(
              'ROR Score',
              analysisResult['ror_score'] != null
                  ? (analysisResult['ror_score'] as num).toStringAsFixed(1)
                  : 'N/A',
            ),
          ]),

          _buildSection('Molecular Profile', [
            _buildRow('ER Status', analysisResult['er_status'] ?? 'Unknown'),
            _buildRow('PR Status', analysisResult['pr_status'] ?? 'Unknown'),
            _buildRow(
              'HER2 Status',
              analysisResult['her2_status'] ?? 'Unknown',
            ),
            _buildRow('Ki67 Index', '${analysisResult['ki67'] ?? 'N/A'}%'),
            _buildRow(
              'Proliferation Score',
              analysisResult['proliferation_score']?.toStringAsFixed(2) ??
                  'N/A',
            ),
            _buildRow(
              'PAM50 Proliferation',
              analysisResult['pam50_proliferation']?.toStringAsFixed(2) ??
                  'N/A',
            ),
          ]),

          _buildSection('Genomic Findings', [
            _buildRow(
              'Total Variants',
              '${analysisResult['variants_count'] ?? 0}',
            ),
            _buildRow(
              'High-Risk Variants',
              '${analysisResult['high_risk_variants'] ?? 0}',
            ),
            _buildRow(
              'Moderate-Risk Variants',
              '${analysisResult['moderate_risk_variants'] ?? 0}',
            ),
            pw.SizedBox(height: 8),
            pw.Text('Detected Pathogenic Variants:', style: _boldStyle()),
            pw.SizedBox(height: 6),
            _buildVariantTable(
              analysisResult['pathogenic_variants'] as List<dynamic>? ?? [],
            ),
          ]),
          _buildSection('Tumor Microenvironment Analysis', [
            _buildRow(
              'TIL Score',
              '${(analysisResult['til_score'] as num?)?.toStringAsFixed(1) ?? 0}%',
            ),

            _buildRow(
              'Infiltration Status',
              _getDisplayStatus(analysisResult['infiltration_status']),
            ),

            pw.SizedBox(height: 8),
            pw.Text('Immune Cell Composition:', style: _boldStyle()),
            pw.SizedBox(height: 4),
            _buildRow(
              '• CD8+ T Cells',
              '${(analysisResult['cd8_cells'] as num?)?.toStringAsFixed(1) ?? 0}%',
            ),
            _buildRow(
              '• CD4+ T Cells',
              '${(analysisResult['cd4_cells'] as num?)?.toStringAsFixed(1) ?? 0}%',
            ),
            _buildRow(
              '• Macrophages',
              '${(analysisResult['macrophages'] as num?)?.toStringAsFixed(1) ?? 0}%',
            ),
            _buildRow(
              '• B Cells',
              '${(analysisResult['b_cells'] as num?)?.toStringAsFixed(1) ?? 0}%',
            ),
          ]),
          _buildSection('Liquid Biopsy (ctDNA) Analysis', [
            _buildRow(
              'ctDNA Detection',
              analysisResult['ctdna_detected'] == true
                  ? 'POSITIVE'
                  : 'NEGATIVE',
            ),
            _buildRow(
              'VAF',
              '${(analysisResult['ctdna_vaf'] as num?)?.toStringAsFixed(3) ?? 0}%',
            ),
            _buildRow('MRD Status', analysisResult['mrd_status'] ?? 'Unknown'),
          ]),
          _buildSection(
            'Clinical Recommendations (ESCAT Classification)',
            _buildRecommendations(
              analysisResult['recommendations'] as List<dynamic>? ?? [],
            ),
          ),
          // ===> New section for survival estimates
          _buildSection('Estimated Survival Outcomes', [
            _buildRow(
              '5‑Year Disease-Free Survival (DFS)',
              analysisResult['predicted_dfs_5y'] != null
                  ? '${(analysisResult['predicted_dfs_5y'] * 100).toStringAsFixed(1)}%'
                  : 'N/A',
            ),
            _buildRow(
              '5‑Year Overall Survival (OS)',
              analysisResult['predicted_os_5y'] != null
                  ? '${(analysisResult['predicted_os_5y'] * 100).toStringAsFixed(1)}%'
                  : 'N/A',
            ),
            pw.Text(
              'Model‑based prediction (Cox regression)',
              style: pw.TextStyle(fontSize: 9, color: PdfColors.grey),
            ),
          ]),

          // ==================================================
          _buildSection(
            'Follow-up Plan',
            _buildFollowUpPlan(
              analysisResult['follow_up_plan'] as List<dynamic>? ?? [],
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.orange),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'CLINICAL DISCLAIMER',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  'This analysis is for informational and clinical decision support purposes only. All clinical decisions must be reviewed by qualified oncologists, considering patient-specific factors including comorbidities, performance status, and patient preferences. This report does not constitute medical advice or clinical diagnosis.',
                  style: pw.TextStyle(fontSize: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return pdf.save();
  }

  static pw.Widget _buildHeader() => pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 20),
    padding: const pw.EdgeInsets.only(bottom: 10),
    decoration: pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.blue, width: 2)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'SAUDI GENOME',
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blue,
          ),
        ),
        pw.Text(
          'Multi-Omics Breast Cancer Profiler',
          style: pw.TextStyle(fontSize: 10, color: PdfColors.grey),
        ),
      ],
    ),
  );

  static pw.Widget _buildFooter(pw.Context context) => pw.Container(
    alignment: pw.Alignment.centerRight,
    margin: const pw.EdgeInsets.only(top: 10),
    padding: const pw.EdgeInsets.only(top: 10),
    decoration: pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: PdfColors.grey, width: 1)),
    ),
    child: pw.Text(
      'Page ${context.pageNumber} of ${context.pagesCount}',
      style: pw.TextStyle(fontSize: 8, color: PdfColors.grey),
    ),
  );

  static pw.Widget _buildSection(String title, List<pw.Widget> content) =>
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 10),
            padding: const pw.EdgeInsets.only(bottom: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.blue, width: 1),
              ),
            ),
            child: pw.Text(
              title,
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          ),
          ...content,
          pw.SizedBox(height: 16),
        ],
      );

  static pw.Widget _buildRow(
    String label,
    String value, {
    bool boldValue = false,
    PdfColor? valueColor,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 11)),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: boldValue ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: valueColor,
          ),
        ),
      ],
    ),
  );

  static pw.Widget _buildVariantTable(List<dynamic> variants) {
    if (variants.isEmpty)
      return pw.Text(
        'No pathogenic variants detected',
        style: pw.TextStyle(fontSize: 10, color: PdfColors.grey),
      );
    final rows = [
      [
        pw.Text('Gene', style: _boldStyle()),
        pw.Text('Position', style: _boldStyle()),
        pw.Text('HGVS', style: _boldStyle()),
        pw.Text('Type', style: _boldStyle()),
      ],
      ...variants.take(10).map((v) {
        final variant = v as Map<String, dynamic>;
        return [
          pw.Text(
            variant['gene'] ?? '',
            style: const pw.TextStyle(fontSize: 9),
          ),
          pw.Text(
            variant['position']?.toString() ?? '',
            style: const pw.TextStyle(fontSize: 9),
          ),
          pw.Text(
            variant['hgvs'] ?? '${variant['ref']}>${variant['alt']}',
            style: const pw.TextStyle(fontSize: 9),
          ),
          pw.Text(
            variant['consequence'] ?? '',
            style: const pw.TextStyle(fontSize: 9),
          ),
        ];
      }),
    ];
    return pw.Table(
      border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey),
      children: rows
          .map(
            (row) => pw.TableRow(
              children: row,
              decoration: pw.BoxDecoration(
                color: rows.indexOf(row) == 0 ? PdfColors.grey100 : null,
              ),
            ),
          )
          .toList(),
    );
  }

  static List<pw.Widget> _buildRecommendations(List<dynamic> recs) => recs.map((
    rec,
  ) {
    final r = rec as Map<String, dynamic>;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              r['title'] ?? '',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
            ),
            pw.Text(
              r['tier'] ?? '',
              style: pw.TextStyle(fontSize: 9, color: PdfColors.grey),
            ),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          r['description'] ?? '',
          style: const pw.TextStyle(fontSize: 10),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Rationale: ${r['rationale'] ?? ''}',
          style: pw.TextStyle(fontSize: 9, color: PdfColors.grey),
        ),
        pw.SizedBox(height: 12),
      ],
    );
  }).toList();

  static List<pw.Widget> _buildFollowUpPlan(List<dynamic> plan) => plan
      .asMap()
      .entries
      .map(
        (entry) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Text(
            '${entry.key + 1}. ${entry.value}',
            style: const pw.TextStyle(fontSize: 10),
          ),
        ),
      )
      .toList();

  static pw.TextStyle _boldStyle() =>
      pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11);
  static String _formatDate(String? dateStr) {
    if (dateStr == null) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    } catch (e) {
      return dateStr;
    }
  }

  static PdfColor _getRiskColor(String? risk) {
    if (risk?.contains('High') ?? false) return PdfColors.red;
    if (risk?.contains('Moderate') ?? false) return PdfColors.orange;
    return PdfColors.green;
  }
}

Future<void> exportReportToFile({
  required Map<String, dynamic> analysisResult,
  required String patientName,
  required String patientAge,
  required String patientGender,
}) async {
  try {
    final pdf = await ClinicalReportPDFGenerator.generateReport(
      analysisResult: analysisResult,
      patientName: patientName,
      patientAge: patientAge,
      patientGender: patientGender,
    );
    await Printing.sharePdf(
      bytes: pdf,
      filename:
          'SaudiGenome_Report_${analysisResult['patient_id']}_${DateTime.now().toString().split(' ')[0]}.pdf',
    );
  } catch (e) {
    throw Exception('PDF generation failed: $e');
  }
}
