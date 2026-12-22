import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/disease_info.dart';
import '../theme/app_theme.dart';
import '../utils/leaf_image_analyzer.dart';

class ResultScreen extends StatefulWidget {
  final Uint8List imageBytes;
  final PredictionResult result;

  const ResultScreen({
    super.key,
    required this.imageBytes,
    required this.result,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _showHeatmap = false;
  bool _hasLeafFoliage = true;

  @override
  void initState() {
    super.initState();
    _checkFoliage();
  }

  Future<void> _checkFoliage() async {
    final check = await LeafImageAnalyzer.analyze(widget.imageBytes);
    if (mounted && check.hasLeafFoliage != _hasLeafFoliage) {
      setState(() {
        _hasLeafFoliage = check.hasLeafFoliage;
      });
    }
  }

  Uint8List? get _gradcamBytes {
    final b64 = widget.result.gradcamBase64;
    if (b64 == null || b64.isEmpty) return null;
    try {
      final clean = b64.contains(',') ? b64.split(',').last : b64;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = DiseaseCatalog.byApiName(widget.result.predictedClass);
    final matchPct = (widget.result.confidence * 100).round();

    // Sort probabilities descending for "What the model considered"
    final sortedProbs = widget.result.probabilities.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final visibleProbs = sortedProbs.take(4).toList();
    final gradBytes = _gradcamBytes;

    final double topProb = sortedProbs.isNotEmpty
        ? sortedProbs[0].value
        : widget.result.confidence;
    final double secondProb = sortedProbs.length > 1 ? sortedProbs[1].value : 0.0;
    final double margin = topProb - secondProb;

    // Out-of-distribution / uncertainty guard:
    // - If no leaf foliage is detected, always reject as non-leaf.
    // - If leaf foliage IS present, only reject if near-uniform random (< 35%).
    final bool isNonLeaf = !_hasLeafFoliage;
    final bool isLowConfidence = topProb < 0.35;
    final bool isUncertain = isNonLeaf || isLowConfidence;
    final String matchHeading = isNonLeaf
        ? 'No sugarcane leaf\ndetected'
        : (isLowConfidence
            ? 'Uncertain / blurry\nleaf'
            : (topProb >= 0.85 && margin >= 0.15
                ? 'Strong symptom\nmatch'
                : (topProb >= 0.60
                    ? 'Moderate symptom\nmatch'
                    : 'Possible symptom\nmatch')));
    final Color ringColor = isUncertain
        ? AppTheme.mosaicAmber
        : (topProb >= 0.85 && margin >= 0.15
            ? AppTheme.limeAccent
            : const Color(0xFFFACC15));

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Bar (matches result.png)
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppTheme.forestDark,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your leaf reading',
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.forestDark,
                          ),
                        ),
                        Text(
                          widget.result.isLiveApi
                              ? 'Riverbend farm · live result'
                              : 'Riverbend farm · sample result',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        Navigator.of(context).popUntil((r) => r.isFirst),
                    icon: const Icon(
                      Icons.more_horiz_rounded,
                      color: AppTheme.forestDark,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // Hero Result Image Card
              SizedBox(
                height: 205,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.memory(widget.imageBytes, fit: BoxFit.cover),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.15),
                              Colors.black.withValues(alpha: 0.72),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 14,
                        left: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            isUncertain
                                ? 'LOW CONFIDENCE'
                                : (widget.result.isLiveApi
                                    ? 'LIVE RESULT'
                                    : 'SAMPLE RESULT'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isUncertain ? 'UNCERTAIN INPUT' : 'MOST LIKELY',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isUncertain ? 'Not a clear leaf' : info.displayName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isUncertain
                                  ? "This doesn't look like a sugarcane leaf"
                                  : '${info.shortSymptom} along the leaf',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Dark Green Match Confidence Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.forestDark,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 74,
                          height: 74,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CircularProgressIndicator(
                                value: isUncertain
                                    ? 0.0
                                    : widget.result.confidence.clamp(0.0, 1.0),
                                strokeWidth: 5.5,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.16),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  ringColor,
                                ),
                              ),
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      isUncertain ? '--' : '$matchPct%',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      isUncertain ? 'N/A' : 'MATCH',
                                      style: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.75),
                                        fontSize: 9,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      matchHeading,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    widget.result.isLiveApi ? 'LIVE' : 'SAMPLE',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.7),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isUncertain
                                    ? (isNonLeaf
                                        ? 'This image lacks sugarcane leaf foliage. Please retake a clear photo of a sugarcane leaf.'
                                        : 'Confidence is too low to identify a sugarcane disease. Please retake a clear photo of a single sugarcane leaf.')
                                    : 'Analyzed by ${widget.result.modelName} comparing visible leaf clues across 5 sugarcane classes.',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.82),
                                  fontSize: 12.5,
                                  height: 1.38,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (isUncertain) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.camera_alt_outlined, size: 18),
                          label: const Text(
                            'Retake leaf photo',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.limeAccent,
                            foregroundColor: AppTheme.forestDark,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              if (!isUncertain) ...[
                const SizedBox(height: 22),

                // What the model considered
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'What the model considered',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.forestDark,
                      ),
                    ),
                    Text(
                      widget.result.isLiveApi ? 'MODEL OUTPUT' : 'SAMPLE DATA',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                ...visibleProbs.map((entry) {
                  final itemInfo = DiseaseCatalog.byApiName(entry.key);
                  final pct = (entry.value * 100).round();
                  final isTop = entry.key == visibleProbs.first.key;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              itemInfo.displayName,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.forestDark,
                              ),
                            ),
                            Text(
                              '$pct%',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight:
                                    isTop ? FontWeight.w700 : FontWeight.w500,
                                color: isTop
                                    ? AppTheme.forestDark
                                    : AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: entry.value.clamp(0.0, 1.0),
                            minHeight: 5,
                            backgroundColor: AppTheme.mintSubtle,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppTheme.limeAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],

              const SizedBox(height: 14),

              // See what stood out (Original vs AI heatmap)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'See what stood out',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.forestDark,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.cardWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: const Text(
                      'AI VIEW',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.forestDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.mintSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _ViewToggleTab(
                        label: 'Original',
                        selected: !_showHeatmap,
                        onTap: () => setState(() => _showHeatmap = false),
                      ),
                    ),
                    Expanded(
                      child: _ViewToggleTab(
                        label: 'AI heatmap',
                        selected: _showHeatmap,
                        onTap: () => setState(() => _showHeatmap = true),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              Container(
                decoration: BoxDecoration(
                  color: AppTheme.cardWhite,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 190,
                      width: double.infinity,
                      child: _showHeatmap && gradBytes != null
                          ? Image.memory(gradBytes, fit: BoxFit.cover)
                          : Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(widget.imageBytes,
                                    fit: BoxFit.cover),
                                if (_showHeatmap && gradBytes == null)
                                  Container(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        colors: [
                                          Colors.red.withValues(alpha: 0.45),
                                          Colors.yellow.withValues(alpha: 0.3),
                                          Colors.transparent,
                                        ],
                                        radius: 0.75,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _showHeatmap
                            ? (gradBytes != null
                                ? 'Grad-CAM saliency overlay · highlighted lesion regions'
                                : 'Simulated attention overlay · connect FastAPI for live Grad-CAM')
                            : 'Original leaf image · visible ${info.displayName.toLowerCase()} symptoms',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // What this may mean (Mint / Warning Card)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isUncertain
                      ? const Color(0xFFFEF3C7)
                      : AppTheme.mintSurface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isUncertain
                              ? Icons.warning_amber_rounded
                              : Icons.spa_outlined,
                          color: isUncertain
                              ? const Color(0xFF92400E)
                              : AppTheme.forestDark,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isUncertain
                              ? 'Why this was flagged'
                              : 'What this may mean',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isUncertain
                                ? const Color(0xFF92400E)
                                : AppTheme.forestDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isUncertain
                          ? (isNonLeaf
                              ? 'ResNet50 is trained only on 5 sugarcane leaf classes and will still output a score for non-leaf objects (like fabric, bottles, or backgrounds). No sugarcane foliage was detected in this photo.'
                              : 'ResNet50 always splits 100% across 5 sugarcane leaf classes. Because the top score is under 60% or nearly tied with another class, this photo likely shows a non-leaf object, heavy blur, or poor lighting.')
                          : info.meaningSummary,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: isUncertain
                            ? const Color(0xFF78350F)
                            : AppTheme.forestMedium,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // Next steps for this field
              Text(
                isUncertain
                    ? 'Tips for a clear reading'
                    : 'Next steps for this field',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.forestDark,
                ),
              ),
              const SizedBox(height: 12),

              ...(isUncertain
                      ? const [
                          FieldStep(
                            title: 'Frame a single sugarcane leaf',
                            subtitle: 'Fill the reticle with the leaf surface',
                            badge: 'RETRY',
                            icon: Icons.center_focus_strong_outlined,
                          ),
                          FieldStep(
                            title: 'Use even daylight',
                            subtitle: 'Avoid harsh glare, shadows, or indoor objects',
                            icon: Icons.wb_sunny_outlined,
                          ),
                          FieldStep(
                            title: 'Hold steady for sharp focus',
                            subtitle: 'Make sure spots or streaks are clearly visible',
                            icon: Icons.camera_alt_outlined,
                          ),
                        ]
                      : info.nextSteps)
                  .map((step) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.cardWhite,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Row(
                    children: [
                      Icon(step.icon, color: AppTheme.forestDark, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              step.title,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.forestDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              step.subtitle,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (step.badge != null)
                        Text(
                          step.badge!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                    ],
                  ),
                );
              }),

              const SizedBox(height: 14),
              const Center(
                child: Text(
                  "AI-assisted diagnosis · Use an agronomist's advice before treatment.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewToggleTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ViewToggleTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppTheme.cardWhite : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppTheme.forestDark : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
