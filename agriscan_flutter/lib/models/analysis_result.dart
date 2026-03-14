class AnalysisResult {
  final String status;
  final Farm farm;
  final List<DiseaseDetection> diseaseDetection;
  final PlantHealth plantHealth;
  final Weather weather;
  final Recommendations recommendations;
  final YieldPrediction yieldPrediction;
  final Summary summary;

  final Map<String, dynamic> soilAnalysis;
  final Map<String, dynamic> climateData;
  final Map<String, dynamic> mandiPrices;
  final Map<String, dynamic> fertilizerPlan;

  AnalysisResult({
    required this.status,
    required this.farm,
    required this.diseaseDetection,
    required this.plantHealth,
    required this.weather,
    required this.recommendations,
    required this.yieldPrediction,
    required this.summary,
    required this.soilAnalysis,
    required this.climateData,
    required this.mandiPrices,
    required this.fertilizerPlan,
  });

  factory AnalysisResult.fromJson(Map<String, dynamic> json) {
    dynamic summaryVal = json['summary'];
    Map<String, dynamic> summaryMap = {};
    if (summaryVal is Map) {
      summaryMap = summaryVal as Map<String, dynamic>;
    } else if (summaryVal is String) {
      summaryMap = {
        'urgency': summaryVal,
        'action_count': 0,
        'health_score': 0.0,
        'predicted_yield': 0.0,
        'loss_pct': 0.0,
        'urgency_color': 'orange',
      };
    }

    return AnalysisResult(
      status: json['status'] ?? '',
      farm: Farm.fromJson(json['farm'] ?? {}),
      diseaseDetection: (json['disease_detection'] as List? ?? [])
          .map((e) => DiseaseDetection.fromJson(e))
          .toList(),
      plantHealth: PlantHealth.fromJson(json['plant_health'] ?? {}),
      weather: Weather.fromJson(json['weather'] ?? {}),
      recommendations: Recommendations.fromJson(json['recommendations'] ?? {}),
      yieldPrediction: YieldPrediction.fromJson(json['yield_prediction'] ?? {}),
      summary: Summary.fromJson(summaryMap),
      soilAnalysis: json['soil_analysis'] as Map<String, dynamic>? ?? {},
      climateData: json['climate_data'] as Map<String, dynamic>? ?? {},
      mandiPrices: json['mandi_prices'] as Map<String, dynamic>? ?? {},
      fertilizerPlan: json['fertilizer_plan'] as Map<String, dynamic>? ?? {},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'status': status,
      'farm': farm.toJson(),
      'disease_detection': diseaseDetection.map((e) => e.toJson()).toList(),
      'plant_health': plantHealth.toJson(),
      'weather': weather.toJson(),
      'recommendations': recommendations.toJson(),
      'yield_prediction': yieldPrediction.toJson(),
      'summary': summary.toJson(),
      'soil_analysis': soilAnalysis,
      'climate_data': climateData,
      'mandi_prices': mandiPrices,
      'fertilizer_plan': fertilizerPlan,
    };
  }
}

class Farm {
  final String farmerName;
  final String cropType;
  final String location;

  Farm(
      {required this.farmerName,
      required this.cropType,
      required this.location});

  factory Farm.fromJson(Map<String, dynamic> json) {
    return Farm(
      farmerName: json['farmer_name'] ?? '',
      cropType: json['crop_type'] ?? '',
      location: json['location'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'farmer_name': farmerName,
        'crop_type': cropType,
        'location': location,
      };
}

class DiseaseDetection {
  final String label;
  final double confidence;
  final String severity;
  final String treatment;

  DiseaseDetection({
    required this.label,
    required this.confidence,
    required this.severity,
    required this.treatment,
  });

  factory DiseaseDetection.fromJson(Map<String, dynamic> json) {
    return DiseaseDetection(
      label: json['label'] ?? '',
      confidence: (json['confidence'] ?? 0).toDouble(),
      severity: json['severity'] ?? '',
      treatment: json['treatment'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'confidence': confidence,
        'severity': severity,
        'treatment': treatment,
      };
}

class PlantHealth {
  final double healthScore;
  final double chlorophyllPct;
  final String stressLevel;
  final Npk npk;

  PlantHealth({
    required this.healthScore,
    required this.chlorophyllPct,
    required this.stressLevel,
    required this.npk,
  });

  factory PlantHealth.fromJson(Map<String, dynamic> json) {
    return PlantHealth(
      healthScore: (json['health_score'] ?? 0).toDouble(),
      chlorophyllPct: (json['chlorophyll_pct'] ?? 0).toDouble(),
      stressLevel: json['stress_level'] ?? '',
      npk: Npk.fromJson(json['npk'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() => {
        'health_score': healthScore,
        'chlorophyll_pct': chlorophyllPct,
        'stress_level': stressLevel,
        'npk': npk.toJson(),
      };
}

class Npk {
  final NpkValue nitrogen;
  final NpkValue phosphorus;
  final NpkValue potassium;

  Npk(
      {required this.nitrogen,
      required this.phosphorus,
      required this.potassium});

  factory Npk.fromJson(Map<String, dynamic> json) {
    return Npk(
      nitrogen: NpkValue.fromJson(json['nitrogen'] ?? {}),
      phosphorus: NpkValue.fromJson(json['phosphorus'] ?? {}),
      potassium: NpkValue.fromJson(json['potassium'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() => {
        'nitrogen': nitrogen.toJson(),
        'phosphorus': phosphorus.toJson(),
        'potassium': potassium.toJson(),
      };
}

class NpkValue {
  final String status;
  final double valueEstimate;
  final String action;

  NpkValue(
      {required this.status,
      required this.valueEstimate,
      required this.action});

  factory NpkValue.fromJson(Map<String, dynamic> json) {
    return NpkValue(
      status: json['status'] ?? '',
      valueEstimate: (json['value_estimate'] ?? 0).toDouble(),
      action: json['action'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'status': status,
        'value_estimate': valueEstimate,
        'action': action,
      };
}

class Weather {
  final String city;
  final double tempC;
  final int humidityPct;
  final bool isRaining;
  final String condition;
  final String growingCondition;
  final List<AgronomicRisk> agronomicRisks;

  Weather({
    required this.city,
    required this.tempC,
    required this.humidityPct,
    required this.isRaining,
    required this.condition,
    required this.growingCondition,
    required this.agronomicRisks,
  });

  factory Weather.fromJson(Map<String, dynamic> json) {
    return Weather(
      city: json['city'] ?? '',
      tempC: (json['temp_c'] ?? 0).toDouble(),
      humidityPct: json['humidity_pct'] ?? 0,
      isRaining: json['is_raining'] ?? false,
      condition: json['condition'] ?? '',
      growingCondition: json['growing_condition'] ?? '',
      agronomicRisks: (json['agronomic_risks'] as List? ?? [])
          .map((e) => AgronomicRisk.fromJson(e))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'city': city,
        'temp_c': tempC,
        'humidity_pct': humidityPct,
        'is_raining': isRaining,
        'condition': condition,
        'growing_condition': growingCondition,
        'agronomic_risks': agronomicRisks.map((e) => e.toJson()).toList(),
      };
}

class AgronomicRisk {
  final String type;
  final String severity;
  final String action;

  AgronomicRisk(
      {required this.type, required this.severity, required this.action});

  factory AgronomicRisk.fromJson(Map<String, dynamic> json) {
    return AgronomicRisk(
      type: json['type'] ?? '',
      severity: json['severity'] ?? '',
      action: json['action'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        'severity': severity,
        'action': action,
      };
}

class Recommendations {
  final List<RecommendationAction> actions;
  final String overallStatus;
  final String urgencyColor;

  Recommendations({
    required this.actions,
    required this.overallStatus,
    required this.urgencyColor,
  });

  factory Recommendations.fromJson(Map<String, dynamic> json) {
    return Recommendations(
      actions: (json['actions'] as List? ?? [])
          .map((e) => RecommendationAction.fromJson(e))
          .toList(),
      overallStatus: json['overall_status'] ?? '',
      urgencyColor: json['urgency_color'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'actions': actions.map((e) => e.toJson()).toList(),
        'overall_status': overallStatus,
        'urgency_color': urgencyColor,
      };
}

class RecommendationAction {
  final String priority;
  final String title;
  final String detail;
  final String timing;
  bool done;

  RecommendationAction({
    required this.priority,
    required this.title,
    required this.detail,
    required this.timing,
    required this.done,
  });

  factory RecommendationAction.fromJson(Map<String, dynamic> json) {
    return RecommendationAction(
      priority: json['priority'] ?? '',
      title: json['title'] ?? '',
      detail: json['detail'] ?? '',
      timing: json['timing'] ?? '',
      done: json['done'] ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'priority': priority,
        'title': title,
        'detail': detail,
        'timing': timing,
        'done': done,
      };
}

class YieldPrediction {
  final double predictedYield;
  final double baseYield;
  final String unit;
  final double potentialLossPct;
  final double economicLossInr;
  final String formula;

  YieldPrediction({
    required this.predictedYield,
    required this.baseYield,
    required this.unit,
    required this.potentialLossPct,
    required this.economicLossInr,
    required this.formula,
  });

  factory YieldPrediction.fromJson(Map<String, dynamic> json) {
    return YieldPrediction(
      predictedYield: (json['predicted_yield'] ?? 0).toDouble(),
      baseYield: (json['base_yield'] ?? 0).toDouble(),
      unit: json['unit'] ?? '',
      potentialLossPct: (json['potential_loss_pct'] ?? 0).toDouble(),
      economicLossInr: (json['economic_loss_inr'] ?? 0).toDouble(),
      formula: json['formula'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'predicted_yield': predictedYield,
        'base_yield': baseYield,
        'unit': unit,
        'potential_loss_pct': potentialLossPct,
        'economic_loss_inr': economicLossInr,
        'formula': formula,
      };
}

class Summary {
  final double healthScore;
  final double predictedYield;
  final double lossPct;
  final String urgency;
  final String urgencyColor;
  final int actionCount;

  Summary({
    required this.healthScore,
    required this.predictedYield,
    required this.lossPct,
    required this.urgency,
    required this.urgencyColor,
    required this.actionCount,
  });

  factory Summary.fromJson(Map<String, dynamic> json) {
    return Summary(
      healthScore: (json['health_score'] ?? 0).toDouble(),
      predictedYield: (json['predicted_yield'] ?? 0).toDouble(),
      lossPct: (json['loss_pct'] ?? 0).toDouble(),
      urgency: json['urgency'] ?? '',
      urgencyColor: json['urgency_color'] ?? '',
      actionCount: json['action_count'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'health_score': healthScore,
        'predicted_yield': predictedYield,
        'loss_pct': lossPct,
        'urgency': urgency,
        'urgency_color': urgencyColor,
        'action_count': actionCount,
      };
}
