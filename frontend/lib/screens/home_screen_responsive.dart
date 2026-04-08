// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../providers/saudi_genome_provider.dart';
// import '../widgets/home_screen_widgets.dart';
// import '../widgets/responsive_layout_widget.dart';
// import 'analysis_screen.dart';
//
// class HomeScreen extends StatelessWidget {
//   const HomeScreen({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return const ResponsiveLayout(
//       mobile: HomeMobile(),
//       tablet: HomeTablet(),
//       desktop: HomeDesktop(),
//     );
//   }
// }
//
// class HomeMobile extends StatelessWidget {
//   const HomeMobile({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     final provider = context.watch<SaudiGenomeProvider>();
//     return Scaffold(
//       backgroundColor: Colors.white,
//       body: SingleChildScrollView(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.stretch,
//           children: [
//             const LogoHeader(),
//             const WelcomeCard(),
//             const SizedBox(height: 24),
//             const PatientInfoCard(),
//             const SizedBox(height: 24),
//             MultiOmicsFileManager(provider: provider),
//             const SizedBox(height: 24),
//             if (provider.error != null) ErrorMessage(provider.error!),
//             StartAnalysisButton(provider: provider),
//             const SizedBox(height: 16),
//             const ClearAllButton(),
//             const SizedBox(height: 32),
//             const InfoFooter(),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// class HomeTablet extends StatelessWidget {
//   const HomeTablet({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     final provider = context.watch<SaudiGenomeProvider>();
//     return Scaffold(
//       backgroundColor: Colors.white,
//       body: Row(
//         children: [
//           Expanded(
//             flex: 2,
//             child: SingleChildScrollView(
//               padding: const EdgeInsets.all(24),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.stretch,
//                 children: [
//                   const LogoHeader(),
//                   const WelcomeCard(),
//                   const SizedBox(height: 24),
//                   const PatientInfoCard(),
//                   const SizedBox(height: 24),
//                   MultiOmicsFileManager(provider: provider),
//                   const SizedBox(height: 24),
//                   if (provider.error != null) ErrorMessage(provider.error!),
//                   StartAnalysisButton(provider: provider),
//                   const SizedBox(height: 16),
//                   const ClearAllButton(),
//                   const SizedBox(height: 32),
//                   const InfoFooter(),
//                 ],
//               ),
//             ),
//           ),
//           Expanded(
//             flex: 1,
//             child: Container(
//               color: Colors.blue.shade50,
//               child: const Center(
//                 child: Text(
//                   'Multi-Omics Decision Support',
//                   style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// class HomeDesktop extends StatelessWidget {
//   const HomeDesktop({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     final provider = context.watch<SaudiGenomeProvider>();
//     return Scaffold(
//       backgroundColor: Colors.white,
//       body: Row(
//         children: [
//           Container(
//             width: 350,
//             color: Colors.grey.shade50,
//             child: SingleChildScrollView(
//               padding: const EdgeInsets.all(24),
//               child: Column(
//                 children: [
//                   const LogoHeader(),
//                   const SizedBox(height: 24),
//                   MultiOmicsFileManager(provider: provider),
//                   const SizedBox(height: 24),
//                   if (provider.error != null) ErrorMessage(provider.error!),
//                   const SizedBox(height: 16),
//                   StartAnalysisButton(provider: provider),
//                   const SizedBox(height: 16),
//                   const ClearAllButton(),
//                 ],
//               ),
//             ),
//           ),
//           Expanded(
//             child: SingleChildScrollView(
//               padding: const EdgeInsets.all(32),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   const WelcomeCard(),
//                   const SizedBox(height: 32),
//                   const PatientInfoCard(),
//                   const SizedBox(height: 32),
//                   const InfoFooter(),
//                 ],
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// class LogoHeader extends StatelessWidget {
//   const LogoHeader({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return Center(
//       child: Column(
//         children: [
//           const Icon(Icons.biotech, size: 80, color: Colors.blue),
//           const SizedBox(height: 8),
//           Text(
//             'SAUDI GENOME',
//             style: Theme.of(context).textTheme.headlineSmall?.copyWith(
//               fontWeight: FontWeight.bold,
//               color: Colors.blue.shade800,
//               letterSpacing: 2,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// class WelcomeCard extends StatelessWidget {
//   const WelcomeCard({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return Card(
//       elevation: 4,
//       child: Padding(
//         padding: const EdgeInsets.all(20),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Row(
//               children: [
//                 Container(
//                   padding: const EdgeInsets.all(12),
//                   decoration: BoxDecoration(
//                     color: Colors.blue.shade100,
//                     borderRadius: BorderRadius.circular(12),
//                   ),
//                   child: Icon(
//                     Icons.info,
//                     color: Colors.blue.shade600,
//                     size: 24,
//                   ),
//                 ),
//                 const SizedBox(width: 16),
//                 Expanded(
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       Text(
//                         'Precision Oncology Platform',
//                         style: Theme.of(context).textTheme.titleLarge?.copyWith(
//                           fontWeight: FontWeight.bold,
//                         ),
//                       ),
//                       const SizedBox(height: 4),
//                       Text(
//                         'Saudi Genome - Multi-Omics Analysis',
//                         style: Theme.of(context).textTheme.bodySmall?.copyWith(
//                           color: Colors.grey[600],
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//               ],
//             ),
//             const SizedBox(height: 16),
//             Text(
//               'Upload patient genomic and omics data to generate a comprehensive breast cancer risk profile, molecular subtype, and personalized treatment recommendations.',
//               style: Theme.of(context).textTheme.bodyMedium,
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// class PatientInfoCard extends StatefulWidget {
//   const PatientInfoCard({super.key});
//
//   @override
//   State<PatientInfoCard> createState() => _PatientInfoCardState();
// }
//
// class _PatientInfoCardState extends State<PatientInfoCard> {
//   late TextEditingController _patientIdController;
//   late TextEditingController _patientNameController;
//   late TextEditingController _ageController;
//   final List<String> _genderOptions = ['Female', 'Male', 'Other'];
//   String? _selectedGender;
//
//   @override
//   void initState() {
//     super.initState();
//     final provider = context.read<SaudiGenomeProvider>();
//     _patientIdController = TextEditingController(text: provider.patientId);
//     _patientNameController = TextEditingController(text: provider.patientName);
//     _ageController = TextEditingController(text: provider.patientAge);
//     _selectedGender = provider.patientGender ?? _genderOptions[0];
//   }
//
//   @override
//   void dispose() {
//     _patientIdController.dispose();
//     _patientNameController.dispose();
//     _ageController.dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final provider = context.read<SaudiGenomeProvider>();
//     return Card(
//       elevation: 2,
//       child: Padding(
//         padding: const EdgeInsets.all(20),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Row(
//               children: [
//                 Icon(Icons.person, color: Colors.blue.shade600),
//                 const SizedBox(width: 12),
//                 Text(
//                   'Patient Information',
//                   style: Theme.of(context).textTheme.titleMedium?.copyWith(
//                     fontWeight: FontWeight.bold,
//                   ),
//                 ),
//               ],
//             ),
//             const SizedBox(height: 16),
//             TextField(
//               controller: _patientIdController,
//               decoration: InputDecoration(
//                 labelText: 'Patient ID *',
//                 prefixIcon: const Icon(Icons.badge),
//                 border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
//               ),
//               onChanged: (value) => provider.setPatientId(value),
//             ),
//             const SizedBox(height: 12),
//             TextField(
//               controller: _patientNameController,
//               decoration: InputDecoration(
//                 labelText: 'Patient Name',
//                 prefixIcon: const Icon(Icons.person_outline),
//                 border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
//               ),
//               onChanged: (value) => provider.setPatientName(value),
//             ),
//             const SizedBox(height: 12),
//             Row(
//               children: [
//                 Expanded(
//                   child: TextField(
//                     controller: _ageController,
//                     keyboardType: TextInputType.number,
//                     decoration: InputDecoration(
//                       labelText: 'Age',
//                       prefixIcon: const Icon(Icons.cake),
//                       border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
//                     ),
//                     onChanged: (value) => provider.setPatientAge(value),
//                   ),
//                 ),
//                 const SizedBox(width: 12),
//                 Expanded(
//                   child: DropdownButtonFormField<String>(
//                     value: _selectedGender,
//                     items: _genderOptions.map((gender) => DropdownMenuItem(value: gender, child: Text(gender))).toList(),
//                     onChanged: (value) {
//                       setState(() => _selectedGender = value);
//                       provider.setPatientGender(value ?? '');
//                     },
//                     decoration: InputDecoration(
//                       labelText: 'Gender',
//                       prefixIcon: const Icon(Icons.wc),
//                       border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// class ErrorMessage extends StatelessWidget {
//   final String message;
//   const ErrorMessage(this.message, {super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.all(16),
//       margin: const EdgeInsets.only(bottom: 16),
//       decoration: BoxDecoration(
//         color: Colors.red.shade50,
//         border: Border.all(color: Colors.red),
//         borderRadius: BorderRadius.circular(12),
//       ),
//       child: Row(
//         children: [
//           const Icon(Icons.error, color: Colors.red, size: 20),
//           const SizedBox(width: 12),
//           Expanded(child: Text(message, style: TextStyle(color: Colors.red.shade700))),
//         ],
//       ),
//     );
//   }
// }
//
// class StartAnalysisButton extends StatelessWidget {
//   final SaudiGenomeProvider provider;
//   const StartAnalysisButton({required this.provider, super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return ElevatedButton.icon(
//       onPressed: provider.isAnalyzing
//           ? null
//           : () async {
//               if (provider.patientId == null || provider.patientId!.isEmpty) {
//                 ScaffoldMessenger.of(context).showSnackBar(
//                   const SnackBar(content: Text('Please enter a Patient ID')),
//                 );
//                 return;
//               }
//               if (!provider.hasVCFFile) {
//                 ScaffoldMessenger.of(context).showSnackBar(
//                   const SnackBar(content: Text('Please upload a VCF file')),
//                 );
//                 return;
//               }
//
//               Navigator.push(
//                 context,
//                 MaterialPageRoute(
//                   builder: (context) => AnalysisScreen(
//                     patientId: provider.patientId!,
//                     patientName: provider.patientName ?? 'N/A',
//                   ),
//                 ),
//               );
//             },
//       icon: provider.isAnalyzing
//           ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
//           : const Icon(Icons.analytics),
//       label: Text(provider.isAnalyzing ? 'Analyzing...' : 'Start Clinical Analysis'),
//       style: ElevatedButton.styleFrom(
//         padding: const EdgeInsets.symmetric(vertical: 18),
//         backgroundColor: Colors.blue.shade700,
//         foregroundColor: Colors.white,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       ),
//     );
//   }
// }
//
// class ClearAllButton extends StatelessWidget {
//   const ClearAllButton({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return OutlinedButton.icon(
//       onPressed: () {
//         context.read<SaudiGenomeProvider>().reset();
//         ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('All data cleared')));
//       },
//       icon: const Icon(Icons.refresh),
//       label: const Text('Reset Application'),
//       style: OutlinedButton.styleFrom(
//         padding: const EdgeInsets.symmetric(vertical: 12),
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       ),
//     );
//   }
// }
//
// class InfoFooter extends StatelessWidget {
//   const InfoFooter({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         const Divider(),
//         const SizedBox(height: 12),
//         Text('Workflow Guide', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
//         const SizedBox(height: 12),
//         _buildStep(1, 'Enter Patient Demographics'),
//         _buildStep(2, 'Upload Required VCF & Optional Omics'),
//         _buildStep(3, 'Initiate Computational Analysis'),
//         _buildStep(4, 'Review Clinically Validated Results'),
//       ],
//     );
//   }
//
//   Widget _buildStep(int i, String text) {
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 8),
//       child: Row(
//         children: [
//           CircleAvatar(radius: 10, backgroundColor: Colors.blue.shade700, child: Text('$i', style: const TextStyle(fontSize: 10, color: Colors.white))),
//           const SizedBox(width: 12),
//           Text(text, style: const TextStyle(fontSize: 13, color: Colors.black87)),
//         ],
//       ),
//     );
//   }
// }
