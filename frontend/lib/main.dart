import 'package:flutter/material.dart';
import 'package:frontend/screens/home_screen.dart';
import 'package:provider/provider.dart';
import 'screens/analysis_screen.dart';
import 'screens/results_screen.dart';
import 'providers/saudi_genome_provider.dart';

void main() {
  runApp(const SaudiGenomeApp());
}

class SaudiGenomeApp extends StatelessWidget {
  const SaudiGenomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => SaudiGenomeProvider())],
      child: MaterialApp(
        title: 'Saudi Genome',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.light,
          ),
          appBarTheme: AppBarTheme(
            centerTitle: true,
            elevation: 0,
            backgroundColor: Colors.blue.shade600,
            foregroundColor: Colors.white,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              backgroundColor: Colors.blue.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        home: const SaudiGenomeHome(),
      ),
    );
  }
}

class SaudiGenomeHome extends StatelessWidget {
  const SaudiGenomeHome({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SaudiGenomeProvider>(
      builder: (context, provider, _) {
        // Show results screen if analysis complete and we have a resultId
        if (provider.result != null &&
            !provider.isAnalyzing &&
            provider.resultId != null) {
          return ResultsScreen(
            resultId: provider.resultId!,
            initialResult: provider.result!,
            patientName: provider.patientName,
            patientAge: provider.patientAge,
            patientGender: provider.patientGender,
          );
        }

        // Show analysis screen if analyzing
        if (provider.isAnalyzing) {
          return const AnalysisScreen(patientId: '', patientName: '');
        }

        // Show home screen for file upload
        return const HomeScreen();
      },
    );
  }
}
