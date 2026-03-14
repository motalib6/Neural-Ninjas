import 'package:flutter/material.dart';

class ScanResult {
  final String disease;
  final double confidence;
  final String severity;
  final String detectedCrop;
  final double healthScore;
  final String description;
  final String pathogen;
  final String symptoms;
  final List<String> treatmentSteps;
  final Map<String,dynamic>? pesticide;
  final List<String> prevention;
  final String youtubeQuery;
  final Map<String,dynamic>? npk;
  final Map<String,dynamic>? weather;
  final Map<String,dynamic>? soilInfo;
  final Map<String,dynamic>? wasteOptions;
  final String source;
  final String imageType;

  const ScanResult({
    required this.disease,
    required this.confidence,
    required this.severity,
    required this.detectedCrop,
    required this.healthScore,
    required this.description,
    required this.pathogen,
    required this.symptoms,
    required this.treatmentSteps,
    this.pesticide,
    required this.prevention,
    required this.youtubeQuery,
    this.npk,
    this.weather,
    this.soilInfo,
    this.wasteOptions,
    required this.source,
    required this.imageType,
  });

  factory ScanResult.fromJson(Map<String,dynamic> j) =>
      ScanResult(
        disease:        j['disease'] ?? 'Unknown',
        confidence:     (j['confidence'] ?? 0).toDouble(),
        severity:       j['severity'] ?? 'medium',
        detectedCrop:   j['detected_crop'] ?? 'Unknown',
        healthScore:    (j['health_score'] ?? 50).toDouble(),
        description:    j['description'] ?? '',
        pathogen:       j['pathogen'] ?? '',
        symptoms:       j['symptoms'] ?? '',
        treatmentSteps: List<String>.from(
            j['treatment_steps'] ?? []),
        pesticide:      j['pesticide'] as Map<String,dynamic>?,
        prevention:     List<String>.from(j['prevention'] ?? []),
        youtubeQuery:   j['youtube_query'] ?? '',
        npk:            j['npk'] as Map<String,dynamic>?,
        weather:        j['weather'] as Map<String,dynamic>?,
        soilInfo:       j['soil_info'] as Map<String,dynamic>?,
        wasteOptions:   j['waste_options'] as Map<String,dynamic>?,
        source:         j['source'] ?? 'phone',
        imageType:      j['image_type'] ?? 'general_farm',
      );

  String get severityLabel {
    switch (severity) {
      case 'critical': return '🔴 Bahut Khatarnak — TURANT KARO';
      case 'high':     return '🟠 Zyada Gambhir';
      case 'medium':   return '🟡 Madhyam';
      case 'low':      return '🟢 Thoda — Monitor Karo';
      case 'healthy':  return '✅ Bilkul Swasth!';
      default:         return '⚪ Unknown';
    }
  }

  Color get severityColor {
    switch (severity) {
      case 'critical': return const Color(0xFFB71C1C);
      case 'high':     return const Color(0xFFE65100);
      case 'medium':   return const Color(0xFFF57F17);
      case 'low':      return const Color(0xFF33691E);
      case 'healthy':  return const Color(0xFF1B5E20);
      default:         return Colors.grey;
    }
  }

  List<Color> get gradientColors {
    switch (severity) {
      case 'critical':
        return [const Color(0xFFB71C1C),const Color(0xFFE53935)];
      case 'high':
        return [const Color(0xFFE65100),const Color(0xFFFF6D00)];
      case 'healthy':
        return [const Color(0xFF1B5E20),const Color(0xFF43A047)];
      default:
        return [const Color(0xFF37474F),const Color(0xFF546E7A)];
    }
  }
}
