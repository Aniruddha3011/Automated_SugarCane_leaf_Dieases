import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class DiseaseInfo {
  final String apiName;
  final String displayName;
  final String shortSymptom;
  final String sampleAsset;
  final String meaningSummary;
  final List<FieldStep> nextSteps;
  final Color accentColor;

  const DiseaseInfo({
    required this.apiName,
    required this.displayName,
    required this.shortSymptom,
    required this.sampleAsset,
    required this.meaningSummary,
    required this.nextSteps,
    required this.accentColor,
  });
}

class FieldStep {
  final String title;
  final String subtitle;
  final String? badge;
  final IconData icon;

  const FieldStep({
    required this.title,
    required this.subtitle,
    this.badge,
    required this.icon,
  });
}

class DiseaseCatalog {
  static const List<DiseaseInfo> all = [
    DiseaseInfo(
      apiName: 'Rust',
      displayName: 'Leaf rust',
      shortSymptom: 'Orange pustules',
      sampleAsset: 'assets/samples/rust.jpg',
      accentColor: AppTheme.rustOrange,
      meaningSummary:
          'The orange-yellow marks resemble leaf rust. Check nearby leaves for similar raised spots; one photo cannot confirm how far it has spread.',
      nextSteps: [
        FieldStep(
          title: 'Inspect 5 nearby leaves',
          subtitle: 'Look for fresh orange pustules',
          badge: 'TODAY',
          icon: Icons.search_rounded,
        ),
        FieldStep(
          title: 'Keep fallen leaves aside',
          subtitle: 'Reduce movement of affected debris',
          icon: Icons.delete_outline_rounded,
        ),
        FieldStep(
          title: 'Ask a local crop advisor',
          subtitle: 'Confirm treatment before applying it',
          icon: Icons.chat_bubble_outline_rounded,
        ),
      ],
    ),
    DiseaseInfo(
      apiName: 'Mosaic',
      displayName: 'Mosaic',
      shortSymptom: 'Mottled bands',
      sampleAsset: 'assets/samples/mosaic.jpg',
      accentColor: AppTheme.mosaicAmber,
      meaningSummary:
          'Contrasting light and dark green mottling suggests Sugarcane Mosaic Virus. Aphid vectors can spread this quickly across young cane.',
      nextSteps: [
        FieldStep(
          title: 'Check young upper leaves',
          subtitle: 'Look for chlorotic streaks near base',
          badge: 'TODAY',
          icon: Icons.search_rounded,
        ),
        FieldStep(
          title: 'Monitor aphid presence',
          subtitle: 'Inspect leaf undersides for vectors',
          icon: Icons.pest_control_outlined,
        ),
        FieldStep(
          title: 'Mark infected stools',
          subtitle: 'Avoid using setts from affected plants',
          icon: Icons.flag_outlined,
        ),
      ],
    ),
    DiseaseInfo(
      apiName: 'Red Rot',
      displayName: 'Red rot',
      shortSymptom: 'Red midrib',
      sampleAsset: 'assets/samples/red_rot.jpg',
      accentColor: AppTheme.redRotCrimson,
      meaningSummary:
          'Reddening along the midrib with pale centers indicates Colletotrichum falcatum (Red Rot). Early rogueing helps protect neighboring stalks.',
      nextSteps: [
        FieldStep(
          title: 'Split a sample stalk',
          subtitle: 'Check for red internal tissue & sour odor',
          badge: 'URGENT',
          icon: Icons.search_rounded,
        ),
        FieldStep(
          title: 'Isolate drainage water',
          subtitle: 'Prevent runoff to healthy field blocks',
          icon: Icons.water_drop_outlined,
        ),
        FieldStep(
          title: 'Consult an agronomist',
          subtitle: 'Plan resistant variety replacement',
          icon: Icons.chat_bubble_outline_rounded,
        ),
      ],
    ),
    DiseaseInfo(
      apiName: 'Yellow Disease',
      displayName: 'Yellow disease',
      shortSymptom: 'Midrib yellowing',
      sampleAsset: 'assets/samples/yellow.jpg',
      accentColor: AppTheme.yellowGold,
      meaningSummary:
          'Pronounced midrib and laminar yellowing points to Yellow Leaf Disease. Verify whether nutrient stress or phytoplasma is present.',
      nextSteps: [
        FieldStep(
          title: 'Check lower leaf midribs',
          subtitle: 'Note yellowing spreading from tip inward',
          badge: 'TODAY',
          icon: Icons.search_rounded,
        ),
        FieldStep(
          title: 'Review soil moisture',
          subtitle: 'Rule out waterlogging or nitrogen deficit',
          icon: Icons.eco_outlined,
        ),
        FieldStep(
          title: 'Use clean seed cane',
          subtitle: 'Source tissue-cultured setts next cycle',
          icon: Icons.chat_bubble_outline_rounded,
        ),
      ],
    ),
    DiseaseInfo(
      apiName: 'Healthy',
      displayName: 'Healthy leaf',
      shortSymptom: 'No lesions',
      sampleAsset: 'assets/samples/healthy.jpg',
      accentColor: AppTheme.healthyGreen,
      meaningSummary:
          'The foliage appears vigorous with uniform green coloration and no visible pustules, necrotic lesions, or chlorotic mottling.',
      nextSteps: [
        FieldStep(
          title: 'Continue weekly scouting',
          subtitle: 'Sample 5–10 leaves across field edges',
          badge: 'ROUTINE',
          icon: Icons.check_circle_outline_rounded,
        ),
        FieldStep(
          title: 'Maintain balanced irrigation',
          subtitle: 'Keep field drainage clear after rain',
          icon: Icons.water_drop_outlined,
        ),
        FieldStep(
          title: 'Log healthy baseline',
          subtitle: 'Compare future scans against this reading',
          icon: Icons.history_rounded,
        ),
      ],
    ),
  ];

  static DiseaseInfo byApiName(String name) {
    final lower = name.toLowerCase().trim();
    return all.firstWhere(
      (d) =>
          d.apiName.toLowerCase() == lower ||
          d.displayName.toLowerCase() == lower,
      orElse: () => all.first,
    );
  }
}

class PredictionResult {
  final int? predictionId;
  final String imageName;
  final String predictedClass;
  final double confidence;
  final String modelName;
  final Map<String, double> probabilities;
  final String? gradcamBase64;
  final DateTime createdAt;
  final bool isLiveApi;

  const PredictionResult({
    this.predictionId,
    required this.imageName,
    required this.predictedClass,
    required this.confidence,
    required this.modelName,
    required this.probabilities,
    this.gradcamBase64,
    required this.createdAt,
    this.isLiveApi = true,
  });

  factory PredictionResult.fromJson(Map<String, dynamic> json) {
    final rawProbs = json['probabilities'] as Map<String, dynamic>? ?? {};
    final parsedProbs = <String, double>{};
    rawProbs.forEach((k, v) {
      parsedProbs[k] = (v as num).toDouble();
    });

    return PredictionResult(
      predictionId: json['prediction_id'] as int?,
      imageName: json['image_name'] as String? ?? 'leaf.jpg',
      predictedClass: json['predicted_class'] as String? ?? 'Healthy',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      modelName: json['model_name'] as String? ?? 'ResNet50',
      probabilities: parsedProbs,
      gradcamBase64: json['gradcam_base64'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isLiveApi: true,
    );
  }
}

class PredictionHistoryItem {
  final int id;
  final String imageName;
  final String predictedClass;
  final double confidence;
  final String modelName;
  final DateTime createdAt;
  final bool isOfflineSample;

  const PredictionHistoryItem({
    required this.id,
    required this.imageName,
    required this.predictedClass,
    required this.confidence,
    required this.modelName,
    required this.createdAt,
    this.isOfflineSample = false,
  });

  factory PredictionHistoryItem.fromJson(Map<String, dynamic> json) {
    return PredictionHistoryItem(
      id: json['id'] as int? ?? 0,
      imageName: json['image_name'] as String? ?? 'leaf.jpg',
      predictedClass: json['predicted_class'] as String? ?? 'Healthy',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      modelName: json['model_name'] as String? ?? 'ResNet50',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isOfflineSample: false,
    );
  }
}
