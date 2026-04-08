import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../providers/saudi_genome_provider.dart';

// ============================================================================
// PROGRESS INDICATOR WITH STEP TRACKING
// ============================================================================

class AnalysisProgressIndicator extends StatelessWidget {
  final ProgressState progressState;
  final bool isAnalyzing;

  const AnalysisProgressIndicator({
    super.key,
    required this.progressState,
    required this.isAnalyzing,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Analysis Progress',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      progressState.currentStep.displayName,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.blue,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${(progressState.percentProgress * 100).toInt()}%',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                    ),
                    Text(
                      '${progressState.stepIndex + 1}/${progressState.totalSteps}',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Linear progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progressState.percentProgress,
                minHeight: 10,
                backgroundColor: Colors.grey[200],
                valueColor: AlwaysStoppedAnimation<Color>(
                  _getStepColor(progressState.currentStep),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Step timeline
            _buildStepTimeline(context),
          ],
        ),
      ),
    );
  }

  Widget _buildStepTimeline(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(progressState.totalSteps, (index) {
          final step = AnalysisStep.values[index];
          final isActive = index <= progressState.stepIndex;
          final isCurrent = index == progressState.stepIndex;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCurrent
                        ? _getStepColor(step)
                        : isActive
                        ? Colors.blue.shade100
                        : Colors.grey[300],
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: TextStyle(
                        color: isCurrent
                            ? Colors.white
                            : isActive
                            ? Colors.blue
                            : Colors.grey,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 40,
                  child: Text(
                    step.displayName.split(' ').first,
                    style: TextStyle(
                      fontSize: 10,
                      color: isActive ? Colors.black : Colors.grey,
                      fontWeight: isActive ? FontWeight.w500 : FontWeight.w400,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        }),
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

// ============================================================================
// MULTI-OMICS FILE MANAGER
// ============================================================================

class MultiOmicsFileManager extends StatelessWidget {
  final SaudiGenomeProvider provider;

  const MultiOmicsFileManager({super.key, required this.provider});

  Future<void> _pickOmicsFile(
    BuildContext context,
    OmicsFileType fileType,
  ) async {
    try {
      // final result = await FilePicker.platform.pickFiles(
      final result = await FilePicker.pickFiles(

        type: FileType.custom,
        allowedExtensions: _getAllowedExtensions(fileType),
        withData: true,
      );

      if (result != null && result.files.single.bytes != null) {
        provider.setOmicsFile(
          fileType,
          result.files.single.name,
          result.files.single.bytes!,
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Uploaded: ${result.files.single.name} (${fileType.label})',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  List<String> _getAllowedExtensions(OmicsFileType type) {
    switch (type) {
      case OmicsFileType.vcf:
        return ['vcf', 'gz'];
      default:
        return ['csv', 'txt', 'tsv'];
    }
  }

  String _getFileTypeIcon(OmicsFileType type) {
    switch (type) {
      case OmicsFileType.vcf:
        return '🧬';
      case OmicsFileType.expression:
        return '📊';
      case OmicsFileType.protein:
        return '🔬';
      case OmicsFileType.methylation:
        return '🧪';
      case OmicsFileType.ctdna:
        return '💧';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.upload_file, color: Colors.blue),
                const SizedBox(width: 12),
                Text(
                  'Patient Files',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                if (provider.uploadedFileCount > 0)
                  Chip(
                    label: Text('${provider.uploadedFileCount} file(s)'),
                    backgroundColor: Colors.blue.shade50,
                    labelStyle: const TextStyle(color: Colors.blue),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            // File upload grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.2,
              ),
              itemCount: OmicsFileType.values.length,
              itemBuilder: (context, index) {
                final fileType = OmicsFileType.values[index];
                final uploadedFile = provider.uploadedFiles[fileType];

                return _buildFileCard(context, fileType, uploadedFile);
              },
            ),
            const SizedBox(height: 12),
            Text(
              'VCF file is required. Other formats are optional for enhanced analysis.',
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

  Widget _buildFileCard(
    BuildContext context,
    OmicsFileType type,
    OmicsFile? file,
  ) {
    final isRequired = type == OmicsFileType.vcf;
    final hasFile = file != null;

    return GestureDetector(
      onTap: () => _pickOmicsFile(context, type),
      child: Card(
        elevation: hasFile ? 4 : 1,
        color: hasFile ? Colors.blue.shade50 : Colors.grey.shade50,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                _getFileTypeIcon(type),
                style: const TextStyle(fontSize: 28),
              ),
              const SizedBox(height: 8),
              Text(
                type.label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              if (hasFile)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle, size: 16, color: Colors.green),
                    const SizedBox(height: 4),
                    Text(
                      file.name.length > 16
                          ? '${file.name.substring(0, 13)}...'
                          : file.name,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.green,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                    ),
                    Text(
                      file.formattedSize,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                        fontSize: 10,
                      ),
                    ),
                  ],
                )
              else
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_circle_outline,
                      size: 16,
                      color: isRequired ? Colors.red : Colors.grey,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isRequired ? 'Required' : 'Optional',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isRequired ? Colors.red : Colors.grey,
                        fontSize: 9,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// FILE SUMMARY WIDGET
// ============================================================================

class FileDataSummary extends StatelessWidget {
  final OmicsFile file;

  const FileDataSummary({super.key, required this.file});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  _getFileTypeIcon(file.type),
                  style: const TextStyle(fontSize: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.name,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        file.type.description,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                      Text('File Bytes: ${file.bytes.length}')
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildInfoChip(context, 'Size', file.formattedSize),
                _buildInfoChip(
                  context,
                  'Uploaded',
                  '${file.uploadedAt.hour}:${file.uploadedAt.minute.toString().padLeft(2, '0')}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(BuildContext context, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.grey[600],
              fontSize: 10,
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.blue,
            ),
          ),
        ],
      ),
    );
  }

  String _getFileTypeIcon(OmicsFileType type) {
    switch (type) {
      case OmicsFileType.vcf:
        return '🧬';
      case OmicsFileType.expression:
        return '📊';
      case OmicsFileType.ctdna:
        return '💧';
      case OmicsFileType.methylation:
        return '🧪';
      case OmicsFileType.protein:
        return '🔬';
    }
  }
}
