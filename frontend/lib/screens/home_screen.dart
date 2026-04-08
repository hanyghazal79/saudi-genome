import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/saudi_genome_provider.dart';
import '../widgets/home_screen_widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _patientIdController = TextEditingController(text: 'P001');
  final _patientNameController = TextEditingController();
  final _ageController = TextEditingController();

  final List<String> _genderOptions = ['Female', 'Male', 'Other'];
  String? _selectedGender;

  @override
  void initState() {
    super.initState();
    _selectedGender = _genderOptions[0];
  }

  @override
  void dispose() {
    _patientIdController.dispose();
    _patientNameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _startAnalysis() async {
    final provider = context.read<SaudiGenomeProvider>();

    if (provider.uploadedFileCount == 0 || !provider.hasVCFFile) {
      _showSnackBar('Please upload at least a VCF file', isError: true);
      return;
    }

    provider.setPatientInfo(
      name: _patientNameController.text,
      age: _ageController.text,
      gender: _selectedGender,
    );

    // Start analysis
    await provider.runAnalysis(_patientIdController.text);
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      // appBar: AppBar(
      //   title: Row(
      //     mainAxisAlignment: MainAxisAlignment.center,
      //     children: [
      //       const Icon(Icons.biotech, size: 28),
      //       const SizedBox(width: 12),
      //       Column(
      //         crossAxisAlignment: CrossAxisAlignment.start,
      //         children: [
      //           const Text(
      //             'Saudi Genome',
      //             style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      //           ),
      //           Text(
      //             'Multi-Omics Breast Cancer Profiler',
      //             style: TextStyle(fontSize: 12, color: Colors.blue.shade100),
      //           ),
      //         ],
      //       ),
      //     ],
      //   ),
      //   elevation: 4,
      // ),
      body: Consumer<SaudiGenomeProvider>(
        builder: (context, provider, _) {
          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, top: 0, bottom: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo and Title
                  Image.network(
                    'assets/images/saudi-genome-logo-2.png',
                    height: MediaQuery.of(context).size.height * 0.3,
                    width: MediaQuery.of(context).size.width * 0.25,
                  ),
                  // Welcome Section
                  _buildWelcomeCard(),
                  const SizedBox(height: 24),

                  // Patient Information Section
                  _buildPatientInfoCard(),
                  const SizedBox(height: 24),

                  // Multi-Omics File Manager
                  MultiOmicsFileManager(provider: provider),
                  const SizedBox(height: 24),

                  // // Analysis Features
                  // _buildFeaturesCard(),
                  // const SizedBox(height: 24),

                  // Start Analysis Button
                  if (provider.error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        border: Border.all(color: Colors.red),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error, color: Colors.red, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              provider.error!,
                              style: TextStyle(color: Colors.red.shade700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  ElevatedButton.icon(
                    onPressed: provider.isAnalyzing ? null : _startAnalysis,
                    icon: provider.isAnalyzing
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.blue.shade600,
                              ),
                            ),
                          )
                        : const Icon(Icons.play_arrow),
                    label: Text(
                      provider.isAnalyzing ? 'Analyzing...' : 'Start Analysis',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.blue.shade600,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Quick Reset Button
                  OutlinedButton.icon(
                    onPressed: () {
                      _patientIdController.clear();
                      _patientNameController.clear();
                      _ageController.clear();
                      provider.reset();
                      _showSnackBar('Data cleared');
                    },
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Clear All'),
                  ),

                  const SizedBox(height: 32),

                  // Information Footer
                  _buildInfoFooter(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWelcomeCard() {
    return Card(
      color: Color.fromARGB(255, 204,243,207),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.info,
                    color: Colors.blue.shade600,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome to Saudi Genome',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Advanced precision oncology platform',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Upload your patient\'s genomic and omics data to get comprehensive breast cancer risk stratification, molecular subtyping, and personalized treatment recommendations.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientInfoCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.person, color: Colors.blue.shade600),
                const SizedBox(width: 12),
                Text(
                  'Patient Information',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Patient ID (Required)
            TextField(
              controller: _patientIdController,
              decoration: InputDecoration(
                labelText: 'Patient ID *',
                hintText: 'e.g., P001, PATIENT-2024-001',
                prefixIcon: const Icon(Icons.badge),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Name (Optional)
            TextField(
              controller: _patientNameController,
              decoration: InputDecoration(
                labelText: 'Patient Name (Optional)',
                hintText: 'e.g., John Doe',
                prefixIcon: const Icon(Icons.person_outline),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Age and Gender Row
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ageController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Age (Optional)',
                      hintText: 'e.g., 45',
                      prefixIcon: const Icon(Icons.cake),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedGender,
                    items: _genderOptions.map((gender) {
                      return DropdownMenuItem(
                        value: gender,
                        child: Text(gender),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() => _selectedGender = value);
                    },
                    decoration: InputDecoration(
                      labelText: 'Gender (Optional)',
                      prefixIcon: const Icon(Icons.wc),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            Text(
              'Patient ID is required. Other fields are optional and will be included in the report.',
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

  Widget _buildFeaturesCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Analysis Features',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.5,
              children: [
                _buildFeatureItem(
                  icon: Icons.biotech,
                  title: 'VCF Analysis',
                  subtitle: '15 genes',
                  color: Colors.blue,
                ),
                _buildFeatureItem(
                  icon: Icons.show_chart,
                  title: 'PAM50',
                  subtitle: 'Subtyping',
                  color: Colors.purple,
                ),
                _buildFeatureItem(
                  icon: Icons.analytics,
                  title: 'Expression',
                  subtitle: 'Profiling',
                  color: Colors.orange,
                ),
                _buildFeatureItem(
                  icon: Icons.shield,
                  title: 'TME',
                  subtitle: 'Immune analysis',
                  color: Colors.green,
                ),
                _buildFeatureItem(
                  icon: Icons.water_drop,
                  title: 'ctDNA',
                  subtitle: 'Liquid biopsy',
                  color: Colors.pink,
                ),
                _buildFeatureItem(
                  icon: Icons.recommend,
                  title: 'Risk Score',
                  subtitle: 'ESCAT tiers',
                  color: Colors.red,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        border: Border.all(color: color.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(color: color.withOpacity(0.7), fontSize: 10),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoFooter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Divider(color: Colors.grey.shade300),
        const SizedBox(height: 12),
        Text(
          'How it works',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        _buildInfoRow(1, 'Upload VCF and optional omics data'),
        _buildInfoRow(2, 'Enter patient information'),
        _buildInfoRow(3, 'Click "Start Analysis"'),
        _buildInfoRow(4, 'View results with recommendations'),
        _buildInfoRow(5, 'Export PDF clinical report'),
      ],
    );
  }

  Widget _buildInfoRow(int step, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.blue.shade600,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                step.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
