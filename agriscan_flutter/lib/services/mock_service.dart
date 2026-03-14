

class MockService {
  Future<Map<String, dynamic>> getMockResult(String farmerName, String crop) async {
    // Simulate network delay
    await Future.delayed(const Duration(seconds: 3));

    return {
      "disease": "Early Blight",
      "confidence": 72.5,
      "severity": "high",
      "detected_crop": crop,
      "health_score": 27.5,
      "description": "Early Blight leads to brown spots on leaves.",
      "pathogen": "Alternaria solani",
      "treatment_steps": [
        "Affected patte kaat do",
        "Mancozeb 2g/L spray karo",
        "Water management thik karo"
      ],
      "pesticide": {
        "name": "Mancozeb 75% WP",
        "dose": "2g per litre",
        "frequency": "10 days",
        "timing": "Subah",
        "method": "Foliar spray"
      },
      "prevention": ["Crop rotation", "Drip irrigation"],
      "npk": {
        "nitrogen": 45.0,
        "phosphorus": 60.0,
        "potassium": 55.0,
        "n_status": "Sufficient",
        "p_status": "High",
        "k_status": "Sufficient",
        "recommendation": "NPK balance sahi hai"
      },
      "weather": {
        "temperature": 28.5,
        "humidity": 65,
        "wind_speed": 12.0,
        "spray_recommended": true,
        "spray_advice": "✅ Aaj spray ke liye accha din hai"
      },
      "soil_info": {
        "type": "Alluvial",
        "pH": "7.2",
        "best_crops": ["Wheat", "Rice", "Sugarcane"]
      },
      "waste_options": {
        "waste_type": "Wheat straw",
        "uses": [
          {"use": "Animal fodder", "price": "₹300/quintal"}
        ]
      },
      "youtube_query": "Early Blight treatment Hindi",
      "scan_id": 101,
      "status": "success",
    };
  }
}
