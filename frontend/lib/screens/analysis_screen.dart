import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/saudi_genome_provider.dart';

class AnalysisScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const AnalysisScreen({
    super.key,
    this.patientId = '',
    this.patientName = '',
  });

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  @override
  void initState() {
    super.initState();
    // Only auto-start if we have a patientId passed from the home screen
    if (widget.patientId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.read<SaudiGenomeProvider>().runAnalysis(widget.patientId);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Prevent back navigation during analysis
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Analyzing...'),
          automaticallyImplyLeading: false,
        ),
        body: Consumer<SaudiGenomeProvider>(
          builder: (context, provider, _) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Large animated progress circle
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.grey.shade300,
                              width: 8,
                            ),
                          ),
                          child: CircularProgressIndicator(
                            value: provider.progressState.percentProgress,
                            strokeWidth: 8,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              _getStepColor(provider.progressState.currentStep),
                            ),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${(provider.progressState.percentProgress * 100).toInt()}%',
                              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: _getStepColor(
                                  provider.progressState.currentStep,
                                ),
                              ),
                            ),
                            Text(
                              'Complete',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 48),

                    // Current step info card
                    Card(
                      elevation: 4,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.settings,
                                  color: _getStepColor(
                                    provider.progressState.currentStep,
                                  ),
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Current Step',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        provider.progressState.currentStep.displayName,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: _getStepColor(
                                            provider.progressState.currentStep,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Step ${provider.progressState.stepIndex + 1} of ${provider.progressState.totalSteps}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  '${(provider.progressState.percentProgress * 100).toInt()}%',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: _getStepColor(
                                      provider.progressState.currentStep,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: provider.progressState.percentProgress,
                                minHeight: 6,
                                backgroundColor: Colors.grey[200],
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  _getStepColor(
                                    provider.progressState.currentStep,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Step timeline
                    Text(
                      'Analysis Pipeline',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildStepTimeline(context, provider),

                    const SizedBox(height: 32),

                    // Status message
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        border: Border.all(color: Colors.blue.shade200),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info, color: Colors.blue.shade600),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Processing...',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue.shade700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Analyzing patient data across all omics layers',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                    color: Colors.blue.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStepTimeline(BuildContext context, SaudiGenomeProvider provider) {
    return Column(
      children: List.generate(
        provider.progressState.totalSteps,
        (index) {
          final step = AnalysisStep.values[index];
          final isActive = index <= provider.progressState.stepIndex;
          final isCurrent = index == provider.progressState.stepIndex;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCurrent
                        ? _getStepColor(step)
                        : isActive
                        ? Colors.blue.shade100
                        : Colors.grey.shade200,
                  ),
                  child: Center(
                    child: isCurrent
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                _getStepColor(step),
                              ),
                            ),
                          )
                        : isActive
                        ? Icon(
                            Icons.check,
                            color: Colors.blue.shade600,
                            size: 18,
                          )
                        : Text(
                            '${index + 1}',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.displayName,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                          color: isActive ? Colors.black : Colors.grey,
                        ),
                      ),
                      if (isCurrent) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Processing...',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: _getStepColor(step),
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Color _getStepColor(AnalysisStep step) {
    switch (step) {
      case AnalysisStep.selectFiles:
        return Colors.blue;
      case AnalysisStep.uploadVCF:
      case AnalysisStep.uploadExpression:
        return Colors.teal;
      case AnalysisStep.parseVCF:
        return Colors.purple;
      case AnalysisStep.pam50Classification:
        return Colors.orange;
      case AnalysisStep.tmeAnalysis:
        return Colors.green;
      case AnalysisStep.ctdnaAnalysis:
        return Colors.pink;
      case AnalysisStep.riskStratification:
        return Colors.red;
      case AnalysisStep.recommendations:
        return Colors.amber;
      case AnalysisStep.complete:
        return Colors.green.shade600;
    }
  }
}
