import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../providers/saudi_genome_provider.dart';
import '../services/pdf_report_generator.dart';

// Add this at the top of results_screen.dart, after imports
String getDisplayStatus(String status) {
  switch (status.toLowerCase()) {
    case 'hot':
      return 'HOT';
    case 'warm':
      return 'WARM';
    case 'cold':
      return 'COLD';
    default:
      return status.toUpperCase();
  }
}

class ResultsScreen extends StatefulWidget {
  final String resultId;
  final Map<String, dynamic> initialResult;
  final String? patientName;
  final String? patientAge;
  final String? patientGender;

  const ResultsScreen({
    super.key,
    required this.resultId,
    required this.initialResult,
    this.patientName,
    this.patientAge,
    this.patientGender,
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late Future<Map<String, dynamic>> _enrichedResultFuture;

  @override
  void initState() {
    super.initState();
    if (int.tryParse(widget.resultId) == null) {
      _enrichedResultFuture = Future.error(
        'Invalid result ID: ${widget.resultId}',
      );
    } else {
      _enrichedResultFuture = _fetchEnrichedResults();
    }
  }

  Future<Map<String, dynamic>> _fetchEnrichedResults() async {
    try {
      final rawResult = await _callBackendAPI(widget.resultId);
      return _flattenResult(rawResult);
    } catch (e) {
      debugPrint('API failed: $e');
      throw Exception('Failed to load analysis results. Please try again.');
    }
  }

  Future<Map<String, dynamic>> _callBackendAPI(String resultId) async {
    final response = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}/api/result/$resultId'),
          headers: {'Content-Type': 'application/json'},
        )
        .timeout(ApiConfig.requestTimeout);
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('API Error: ${response.statusCode}');
    }
  }

  // Map<String, dynamic> _flattenResult(Map<String, dynamic> raw) {
  //   final pam50 = raw['pam50_result'] as Map<String, dynamic>? ?? {};
  //   final tme = raw['tme_profile'] as Map<String, dynamic>? ?? {};
  //   final ct = raw['ctdna_result'] as Map<String, dynamic>? ?? {};
  //   final stats = raw['statistics'] as Map<String, dynamic>? ?? {};
  //
  //   final subtype = pam50['subtype'] ?? 'Unknown';
  //   final rorScore = pam50['ror_score'] ?? 0.0;
  //   final pam50Proliferation = pam50['proliferation_score'] ?? 0.0;
  //
  //   // Ki67 and proliferation_score are at top level
  //   final ki67 = raw['ki67'] ?? 'Unknown';
  //   final topProliferationScore = raw['proliferation_score'] ?? 0.0;
  //
  //   final predictedDfs5y = raw['predicted_dfs_5y'] ?? 0.0;
  //   final predictedOs5y = raw['predicted_os_5y'] ?? 0.0;
  //   final followUpPlan = raw['follow_up_plan'] ?? [];
  //
  //   // Derive ER/PR/HER2 status from PAM50 subtype (clinical approximation)
  //   String erStatus = 'Unknown';
  //   String prStatus = 'Unknown';
  //   String her2Status = 'Unknown';
  //   if (subtype == 'LumA' || subtype == 'LumB') {
  //     erStatus = 'Positive';
  //     prStatus = 'Positive';
  //     her2Status = 'Negative';
  //   } else if (subtype == 'Her2') {
  //     erStatus = 'Negative';
  //     prStatus = 'Negative';
  //     her2Status = 'Positive';
  //   } else if (subtype == 'Basal') {
  //     erStatus = 'Negative';
  //     prStatus = 'Negative';
  //     her2Status = 'Negative';
  //   } else {
  //     erStatus = 'Unknown';
  //     prStatus = 'Unknown';
  //     her2Status = 'Unknown';
  //   }
  //
  //   // Process variants (ensure HGVS)
  //   final rawVariants = (raw['variants'] as List<dynamic>?) ?? [];
  //   final processedVariants = rawVariants.map((v) {
  //     final variant = Map<String, dynamic>.from(v as Map);
  //     if (variant['hgvs'] == null || variant['hgvs'] == '') {
  //       final ref = variant['ref'] ?? '';
  //       final alt = variant['alt'] ?? '';
  //       variant['hgvs'] = 'c.$ref>$alt';
  //     }
  //     return variant;
  //   }).toList();
  //
  //   return {
  //     ...raw,
  //     'pam50_subtype': subtype,
  //     'ror_score': rorScore,
  //     'pam50_proliferation': pam50Proliferation,
  //     'er_status': erStatus,
  //     'pr_status': prStatus,
  //     'her2_status': her2Status,
  //     'til_score': (tme['til_score'] ?? 0).toDouble(),
  //     'infiltration_status': tme['infiltration_status'] ?? 'Unknown',
  //     'cd8_cells': (tme['cd8_t_cells'] ?? 0).toDouble(),
  //     'cd4_cells': (tme['cd4_t_cells'] ?? 0).toDouble(),
  //     'macrophages': (tme['macrophages'] ?? 0).toDouble(),
  //     'b_cells': (tme['b_cells'] ?? 0).toDouble(),
  //     'ctdna_detected': ct['detected'] ?? false,
  //     'ctdna_vaf': (ct['vaf_percent'] ?? 0.0).toDouble(),
  //     'mrd_status': ct['mrd_status'] ?? 'Unknown',
  //     'variants_count': stats['total_variants'] ?? 0,
  //     'high_risk_variants': stats['high_risk_count'] ?? 0,
  //     'moderate_risk_variants': stats['moderate_risk_count'] ?? 0,
  //     'pathogenic_variants': processedVariants,
  //     'ki67': ki67,
  //     'proliferation_score': topProliferationScore,
  //     'predicted_dfs_5y': predictedDfs5y,
  //     'predicted_os_5y': predictedOs5y,
  //     'follow_up_plan': followUpPlan,
  //   };
  // }

  Map<String, dynamic> _flattenResult(Map<String, dynamic> raw) {
    final pam50 = raw['pam50_result'] as Map<String, dynamic>? ?? {};
    final tme = raw['tme_profile'] as Map<String, dynamic>? ?? {};
    final ct = raw['ctdna_result'] as Map<String, dynamic>? ?? {};
    final stats = raw['statistics'] as Map<String, dynamic>? ?? {};

    final subtype = pam50['subtype'] ?? 'Unknown';
    final rorScore = pam50['ror_score'] ?? 0.0;
    final pam50Proliferation = pam50['proliferation_score'] ?? 0.0;

    // Ki67 and proliferation_score are at top level
    final ki67 = raw['ki67'] ?? 'Unknown';
    final topProliferationScore = raw['proliferation_score'] ?? 0.0;

    final predictedDfs5y = raw['predicted_dfs_5y'] ?? 0.0;
    final predictedOs5y = raw['predicted_os_5y'] ?? 0.0;
    final followUpPlan = raw['follow_up_plan'] ?? [];

    // Derive ER/PR/HER2 status from PAM50 subtype (clinical approximation)
    String erStatus = 'Unknown';
    String prStatus = 'Unknown';
    String her2Status = 'Unknown';
    if (subtype == 'LumA' || subtype == 'LumB') {
      erStatus = 'Positive';
      prStatus = 'Positive';
      her2Status = 'Negative';
    } else if (subtype == 'Her2') {
      erStatus = 'Negative';
      prStatus = 'Negative';
      her2Status = 'Positive';
    } else if (subtype == 'Basal') {
      erStatus = 'Negative';
      prStatus = 'Negative';
      her2Status = 'Negative';
    }

    // Process variants
    final rawVariants = (raw['variants'] as List<dynamic>?) ?? [];
    final processedVariants = rawVariants.map((v) {
      final variant = Map<String, dynamic>.from(v as Map);
      if (variant['hgvs'] == null || variant['hgvs'] == '') {
        final ref = variant['ref'] ?? '';
        final alt = variant['alt'] ?? '';
        variant['hgvs'] = 'c.$ref>$alt';
      }
      return variant;
    }).toList();

    return {
      ...raw,
      'pam50_subtype': subtype,
      'ror_score': rorScore,
      'pam50_proliferation': pam50Proliferation,
      'er_status': erStatus,
      'pr_status': prStatus,
      'her2_status': her2Status,
      'til_score': (tme['til_score'] ?? 0).toDouble(),
      'infiltration_status': tme['infiltration_status'] ?? 'Unknown',
      'cd8_cells': (tme['cd8_t_cells'] ?? 0).toDouble(),
      'cd4_cells': (tme['cd4_t_cells'] ?? 0).toDouble(),
      'macrophages': (tme['macrophages'] ?? 0).toDouble(),
      'b_cells': (tme['b_cells'] ?? 0).toDouble(),
      'ctdna_detected': ct['detected'] ?? false,
      'ctdna_vaf': (ct['vaf_percent'] ?? 0.0).toDouble(),
      'mrd_status': ct['mrd_status'] ?? 'Unknown',
      'variants_count': stats['total_variants'] ?? 0,
      'high_risk_variants': stats['high_risk_count'] ?? 0,
      'moderate_risk_variants': stats['moderate_risk_count'] ?? 0,
      'pathogenic_variants': processedVariants,
      'ki67': ki67,
      'proliferation_score': topProliferationScore,
      'predicted_dfs_5y': predictedDfs5y,
      'predicted_os_5y': predictedOs5y,
      'follow_up_plan': followUpPlan,
    };
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _enrichedResultFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Loading Results...')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Error')),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text('Error: ${snapshot.error}'),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Go Back'),
                  ),
                ],
              ),
            ),
          );
        }
        final enrichedResult = snapshot.data!;
        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Analysis Results',
                    style: TextStyle(fontSize: 18),
                  ),
                  Text(
                    'Patient: ${enrichedResult['patient_id'] ?? 'Unknown'}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
              bottom: const TabBar(
                tabs: [
                  Tab(icon: Icon(Icons.dashboard), text: 'Overview'),
                  Tab(icon: Icon(Icons.biotech), text: 'Genomics'),
                  Tab(icon: Icon(Icons.show_chart), text: 'Profiling'),
                  Tab(icon: Icon(Icons.description), text: 'Report'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _OverviewTab(result: enrichedResult),
                _GenomicsTab(result: enrichedResult),
                _ProfilingTab(result: enrichedResult),
                _ReportTab(
                  result: enrichedResult,
                  patientName: widget.patientName,
                  patientAge: widget.patientAge,
                  patientGender: widget.patientGender,
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () {
                context.read<SaudiGenomeProvider>().clearAnalysis();
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              label: const Text('New Analysis'),
              icon: const Icon(Icons.add),
            ),
          ),
        );
      },
    );
  }
}

// ============================================================================
// OVERVIEW TAB
// ============================================================================
class _OverviewTab extends StatelessWidget {
  final Map<String, dynamic> result;
  const _OverviewTab({required this.result});

  @override
  Widget build(BuildContext context) {
    final riskColor = _getRiskColor(result['overall_risk']);
    final riskIcon = _getRiskIcon(result['overall_risk']);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            elevation: 4,
            color: riskColor.withValues(alpha: 0.08),
            shape: RoundedRectangleBorder(
              side: BorderSide(
                color: riskColor.withValues(alpha: 0.3),
                width: 2,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(riskIcon, size: 64, color: riskColor),
                  const SizedBox(height: 16),
                  Text(
                    result['overall_risk'] ?? 'Unknown',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: riskColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Patient: ${result['patient_id'] ?? 'N/A'}',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Subtype: ${result['pam50_subtype'] ?? 'N/A'}',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Infiltration Status: ${getDisplayStatus(result['infiltration_status'])}',
                    style: TextStyle(
                      color: riskColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Key Metrics',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.0,
            children: [
              _buildMetricTile(
                context,
                'Total',
                '${result['variants_count'] ?? 0}',
                'Variants',
                Colors.blue,
              ),
              _buildMetricTile(
                context,
                'High\nRisk',
                '${result['high_risk_variants'] ?? 0}',
                'Vars',
                Colors.red,
              ),
              _buildMetricTile(
                context,
                'TIL\nScore',
                '${(result['til_score'] as num?)?.toStringAsFixed(0) ?? 0}%',
                '',
                Colors.green,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Molecular Profile',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildProfileRow(
                    'ER Status',
                    result['er_status'] ?? 'Unknown',
                    result['er_fpkm'] as num? ?? 0,
                    Colors.pink,
                  ),
                  const Divider(height: 16),
                  _buildProfileRow(
                    'PR Status',
                    result['pr_status'] ?? 'Unknown',
                    result['pr_fpkm'] as num? ?? 0,
                    Colors.purple,
                  ),
                  const Divider(height: 16),
                  _buildProfileRow(
                    'HER2 Status',
                    result['her2_status'] ?? 'Unknown',
                    result['her2_fpkm'] as num? ?? 0,
                    Colors.orange,
                  ),
                  const Divider(height: 16),
                  _buildProfileRow(
                    'Proliferation',
                    '${result['proliferation_score'] ?? 'N/A'} (Ki67: ${result['ki67'] ?? '?'}%)',
                    result['ki67'] as num? ?? 0,
                    Colors.deepOrange,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Primary Recommendations',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...(result['recommendations'] as List<dynamic>? ?? [])
              .take(2)
              .map(
                (rec) => _buildRecommendationCard(
                  context,
                  rec as Map<String, dynamic>,
                ),
              ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildMetricTile(
    BuildContext context,
    String label,
    String value,
    String unit,
    Color color,
  ) {
    return Card(
      color: color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: color.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            if (unit.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                unit,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(fontSize: 10, color: color),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProfileRow(String label, String status, num fpkm, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Text(
              status,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '${fpkm.toStringAsFixed(1)} FPKM',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecommendationCard(
    BuildContext context,
    Map<String, dynamic> rec,
  ) {
    final color = rec['priority'] == 'high' ? Colors.red : Colors.orange;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: color.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: color.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  rec['title'] ?? '',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    (rec['tier'] ?? '').split(' ').first,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              rec['description'] ?? '',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Color _getRiskColor(String? risk) {
    if (risk == null) return Colors.grey;
    if (risk.contains('High')) return Colors.red;
    if (risk.contains('Moderate')) return Colors.orange;
    if (risk.contains('Low')) return Colors.green;
    return Colors.grey;
  }

  IconData _getRiskIcon(String? risk) {
    if (risk == null) return Icons.help;
    if (risk.contains('High')) return Icons.warning;
    if (risk.contains('Moderate')) return Icons.info;
    return Icons.check_circle;
  }
}

// ============================================================================
// GENOMICS TAB – FIXED: always shows something (never white)
// ============================================================================
class _GenomicsTab extends StatelessWidget {
  final Map<String, dynamic> result;
  const _GenomicsTab({required this.result});

  @override
  Widget build(BuildContext context) {
    final variants = (result['pathogenic_variants'] as List<dynamic>?) ?? [];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _buildMetricCard(
                  context,
                  'Total',
                  '${result['variants_count'] ?? 0}',
                  Colors.blue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricCard(
                  context,
                  'High Risk',
                  '${result['high_risk_variants'] ?? 0}',
                  Colors.red,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricCard(
                  context,
                  'Moderate',
                  '${result['moderate_risk_variants'] ?? 0}',
                  Colors.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Variant Risk Distribution',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                height: 200,
                child: PieChart(
                  PieChartData(
                    sections: [
                      PieChartSectionData(
                        value:
                            (result['high_risk_variants'] as num?)
                                ?.toDouble() ??
                            0,
                        title: 'High',
                        color: Colors.red,
                        radius: 50,
                      ),
                      PieChartSectionData(
                        value:
                            (result['moderate_risk_variants'] as num?)
                                ?.toDouble() ??
                            0,
                        title: 'Moderate',
                        color: Colors.orange,
                        radius: 50,
                      ),
                    ],
                    centerSpaceRadius: 40,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Detected Pathogenic Variants',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: variants.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No pathogenic variants detected.'),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('Gene')),
                        DataColumn(label: Text('Position')),
                        DataColumn(label: Text('HGVS')),
                        DataColumn(label: Text('Consequence')),
                      ],
                      rows: variants.map((v) {
                        final variant = v as Map<String, dynamic>;
                        return DataRow(
                          cells: [
                            DataCell(
                              Text(
                                variant['gene'] ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(variant['position']?.toString() ?? ''),
                            ),
                            DataCell(
                              Text(
                                variant['hgvs'] ??
                                    '${variant['ref']}>${variant['alt']}',
                              ),
                            ),
                            DataCell(Text(variant['consequence'] ?? '')),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildMetricCard(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    return Card(
      color: color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: color.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PROFILING TAB (unchanged, safe)
// ============================================================================
class _ProfilingTab extends StatelessWidget {
  final Map<String, dynamic> result;
  const _ProfilingTab({required this.result});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tumor Microenvironment (TME)',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'TIL Score',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${(result['til_score'] as num?)?.toStringAsFixed(1) ?? 0}%',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _getTMEColor(result['infiltration_status']),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value:
                          ((result['til_score'] as num?)?.toDouble() ?? 0) /
                          100,
                      minHeight: 10,
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _getTMEColor(result['infiltration_status']),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _getTMEColor(
                        result['infiltration_status'],
                      ).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Infiltration Status: ${getDisplayStatus(result['infiltration_status'])}',
                      style: TextStyle(
                        color: _getTMEColor(result['infiltration_status']),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 200,
                    child: BarChart(
                      BarChartData(
                        barGroups: [
                          BarChartGroupData(
                            x: 0,
                            barRods: [
                              BarChartRodData(
                                toY:
                                    (result['cd8_cells'] as num?)?.toDouble() ??
                                    0,
                                color: Colors.red,
                                width: 18,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ],
                          ),
                          BarChartGroupData(
                            x: 1,
                            barRods: [
                              BarChartRodData(
                                toY:
                                    (result['cd4_cells'] as num?)?.toDouble() ??
                                    0,
                                color: Colors.blue,
                                width: 18,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ],
                          ),
                          BarChartGroupData(
                            x: 2,
                            barRods: [
                              BarChartRodData(
                                toY:
                                    (result['macrophages'] as num?)
                                        ?.toDouble() ??
                                    0,
                                color: Colors.orange,
                                width: 18,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ],
                          ),
                          BarChartGroupData(
                            x: 3,
                            barRods: [
                              BarChartRodData(
                                toY:
                                    (result['b_cells'] as num?)?.toDouble() ??
                                    0,
                                color: Colors.green,
                                width: 18,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ],
                          ),
                        ],
                        titlesData: FlTitlesData(
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                const titles = [
                                  'CD8+',
                                  'CD4+',
                                  'Macrophages',
                                  'B Cells',
                                ];
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    titles[value.toInt()],
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                );
                              },
                            ),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) => Text(
                                '${value.toInt()}',
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ),
                        ),
                        gridData: FlGridData(
                          show: true,
                          horizontalInterval: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Circulating Tumor DNA (ctDNA)',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildRow(
                    'Detection',
                    result['ctdna_detected'] == true ? 'POSITIVE' : 'NEGATIVE',
                    Colors.red,
                  ),
                  const Divider(),
                  _buildRow(
                    'VAF',
                    '${(result['ctdna_vaf'] as num?)?.toStringAsFixed(3) ?? 0}%',
                    Colors.orange,
                  ),
                  const Divider(),
                  _buildRow(
                    'MRD Status',
                    result['mrd_status'] ?? 'Unknown',
                    Colors.purple,
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info, size: 16, color: Colors.blue.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ctDNA status indicates minimal residual disease burden and prognosis',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Colors.blue.shade700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(String label, String value, Color color) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: const TextStyle(fontSize: 13, color: Colors.grey)),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    ],
  );

  Color _getTMEColor(String? status) {
    switch (status?.toUpperCase()) {
      case 'HOT':
        return Colors.red;
      case 'WARM':
        return Colors.orange;
      case 'COLD':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }
}

// ============================================================================
// REPORT TAB – FIXED PDF EXPORT
// ============================================================================
class _ReportTab extends StatelessWidget {
  final Map<String, dynamic> result;
  final String? patientName;
  final String? patientAge;
  final String? patientGender;
  const _ReportTab({
    required this.result,
    this.patientName,
    this.patientAge,
    this.patientGender,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: Colors.blue.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SAUDI GENOME CLINICAL ANALYSIS',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Divider(color: Colors.blue.shade200),
                  const SizedBox(height: 12),
                  _buildField('Patient ID', result['patient_id']),
                  _buildField(
                    'Analysis Date',
                    _formatDate(result['analysis_date']),
                  ),
                  _buildField('Molecular Subtype', result['pam50_subtype']),
                  _buildField('Overall Risk', result['overall_risk']),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Clinical Recommendations',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...(result['recommendations'] as List<dynamic>? ?? []).map(
            (rec) => _buildRecommendation(rec as Map<String, dynamic>, context),
          ),
          const SizedBox(height: 20),
          Text(
            'Estimated Survival Outcomes',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildSurvivalRow(
                    '5‑Year Disease-Free Survival (DFS)',
                    result['predicted_dfs_5y'] != null && result['predicted_dfs_5y'] is num
                        ? '${(result['predicted_dfs_5y'] * 100).toStringAsFixed(1)}%'
                        : 'N/A',
                  ),
                  _buildSurvivalRow(
                    '5‑Year Overall Survival (OS)',
                    result['predicted_os_5y'] != null && result['predicted_os_5y'] is num
                        ? '${(result['predicted_os_5y'] * 100).toStringAsFixed(1)}%'
                        : 'N/A',
                  ),
                  const Divider(),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Model‑based prediction (Cox regression)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          Text(
            'Follow-up Plan',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: (result['follow_up_plan'] as List<dynamic>? ?? [])
                    .asMap()
                    .entries
                    .map((entry) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.blue,
                              ),
                              child: Center(
                                child: Text(
                                  '${entry.key + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                entry.value.toString(),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      );
                    })
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => _exportPDF(context, result),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('Export as PDF Report'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              backgroundColor: Colors.red.shade600,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Share functionality - coming soon'),
              ),
            ),
            icon: const Icon(Icons.share),
            label: const Text('Share Report'),
          ),
          const SizedBox(height: 20),
          _buildDisclaimer(context),
        ],
      ),
    );
  }

  Widget _buildField(String label, String? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        Text(
          value ?? 'N/A',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    ),
  );

  Widget _buildRecommendation(Map<String, dynamic> rec, BuildContext context) {
    final color = rec['priority'] == 'high' ? Colors.red : Colors.orange;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: color.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: color.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  rec['title'] ?? '',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    (rec['tier'] ?? '').split(' ').first,
                    style: const TextStyle(
                      fontSize: 9,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              rec['description'] ?? '',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Rationale: ${rec['rationale'] ?? ''}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurvivalRow(String metric, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(metric, style: const TextStyle(fontSize: 13, color: Colors.grey)),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.green,
          ),
        ),
      ],
    ),
  );

  Widget _buildDisclaimer(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.amber.shade50,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.amber.shade200),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.warning, color: Colors.amber.shade700),
            const SizedBox(width: 8),
            Text(
              'Clinical Disclaimer',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.amber.shade900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'This analysis is for informational purposes. All clinical decisions must be reviewed by qualified oncologists considering patient-specific factors.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: Colors.amber.shade900),
        ),
      ],
    ),
  );

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    } catch (e) {
      return dateStr;
    }
  }

  void _exportPDF(BuildContext context, Map<String, dynamic> result) async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    scaffoldMessenger.showSnackBar(
      const SnackBar(
        content: Text('📄 PDF export initiated...'),
        duration: Duration(seconds: 2),
      ),
    );
    try {
      await exportReportToFile(
        analysisResult: result,
        patientName: patientName ?? 'Not provided',
        patientAge: patientAge ?? 'Not provided',
        patientGender: patientGender ?? 'Not provided',
      );
      if (!context.mounted) return;
      scaffoldMessenger.showSnackBar(
        const SnackBar(content: Text('✓ PDF exported successfully')),
      );
    } catch (e) {
      if (!context.mounted) return;
      scaffoldMessenger.showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }
}
