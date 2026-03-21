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
  });

  // ── FROM JSON (Backend response) ─────────────
  factory ScanResult.fromJson(Map<String,dynamic> j) {
    return ScanResult(
      disease:      _str(j['disease'],    'Unknown Disease'),
      confidence:   _dbl(j['confidence'], 0),
      severity:     _str(j['severity'],   'medium'),
      detectedCrop: _str(j['detected_crop'] ?? j['crop_type'], 'Crop'),
      healthScore:  _dbl(j['health_score'],50),
      description:  _str(j['description'],''),
      pathogen:     _str(j['pathogen'],   ''),
      symptoms:     _str(j['symptoms'],   ''),
      treatmentSteps: _strList(
          j['treatment_steps'] ?? j['treatment']),
      pesticide:    j['pesticide'] as Map<String,dynamic>?,
      prevention:   _strList(j['prevention']),
      youtubeQuery: _str(
          j['youtube_query'],
          '${j['disease'] ?? ''} treatment hindi'),
      npk:          j['npk']          as Map<String,dynamic>?,
      weather:      j['weather']      as Map<String,dynamic>?,
      soilInfo:     j['soil_info']    as Map<String,dynamic>?,
      wasteOptions: j['waste_options'] as Map<String,dynamic>?,
      source:       _str(j['source'], 'phone'),
    );
  }

  // ── MANUAL (Fallback when fromJson fails) ─────
  factory ScanResult.manual({
    required String disease,
    required double confidence,
    required String severity,
    required String crop,
    required double health,
    required List<String> steps,
    required String description,
  }) {
    return ScanResult(
      disease:       disease,
      confidence:    confidence,
      severity:      severity,
      detectedCrop:  crop,
      healthScore:   health,
      description:   description,
      pathogen:      '',
      symptoms:      '',
      treatmentSteps:steps.isNotEmpty ? steps
          : ['Mancozeb spray karo', '7 din baad check karo'],
      prevention:    [],
      youtubeQuery:  '$disease treatment hindi',
      source:        'manual',
    );
  }

  // ── SAFE HELPERS ──────────────────────────────
  static String _str(dynamic v, String def) =>
      (v != null && v.toString().isNotEmpty)
          ? v.toString() : def;

  static double _dbl(dynamic v, double def) {
    if (v == null) return def;
    return double.tryParse(v.toString()) ?? def;
  }

  static List<String> _strList(dynamic v) {
    if (v == null) return [];
    if (v is List) return v.map((e) => e.toString()).toList();
    return [];
  }

  // ── DISPLAY HELPERS ───────────────────────────
  String get severityLabel {
    switch (severity.toLowerCase()) {
      case 'critical': return '🔴 Bahut Khatarnak — TURANT KARO';
      case 'high':     return '🟠 Zyada Gambhir';
      case 'medium':   return '🟡 Madhyam';
      case 'low':      return '🟢 Thoda — Monitor Karo';
      case 'healthy':  return '✅ Bilkul Swasth!';
      default:         return '⚪ ${severity.toUpperCase()}';
    }
  }

  Color get severityColor {
    switch (severity.toLowerCase()) {
      case 'critical': return const Color(0xFFB71C1C);
      case 'high':     return const Color(0xFFE65100);
      case 'medium':   return const Color(0xFFF57F17);
      case 'low':      return const Color(0xFF33691E);
      case 'healthy':  return const Color(0xFF1B5E20);
      default:         return Colors.grey;
    }
  }

  List<Color> get gradientColors {
    switch (severity.toLowerCase()) {
      case 'critical':
        return [const Color(0xFFB71C1C), const Color(0xFFE53935)];
      case 'high':
        return [const Color(0xFFE65100), const Color(0xFFFF6D00)];
      case 'healthy':
        return [const Color(0xFF1B5E20), const Color(0xFF43A047)];
      default:
        return [const Color(0xFF37474F), const Color(0xFF546E7A)];
    }
  }
}
