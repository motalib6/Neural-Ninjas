import requests, json, time

BASE = "http://localhost:5000"

def test_all():
    results = {}
    
    # 1. Chat Init
    try:
        r = requests.post(f"{BASE}/chat/init", json={
            "farmer_name": "Rajesh",
            "crop": "Wheat",
            "health_score": 52.3,
            "disease": "Early Blight",
            "npk": {"nitrogen": "Low", "phosphorus": "Optimal", "potassium": "Low"},
            "yield": 3.18,
            "language": "hindi"
        })
        data = r.json()
        session_id = data.get("session_id")
        results["chat_init"] = "✅ PASS" if session_id and data.get("greeting") else "❌ FAIL"
        results["quick_tips"] = "✅ PASS" if len(data.get("quick_tips", [])) == 3 else "❌ FAIL"
        
        # 2. Chat Message
        r = requests.post(f"{BASE}/chat/message", json={
            "session_id": session_id,
            "message": "Mujhe nitrogen deficiency ke baare mein batao"
        })
        results["chat_message"] = "✅ PASS" if r.json().get("response") else "❌ FAIL"
    except Exception as e:
        results["chat_init"] = f"❌ Error: {e}"
    
    # 3. Voice TTS
    try:
        r = requests.post(f"{BASE}/voice/tts", json={
            "text": "Namaste Rajesh, aapke khet ka report tayyar hai",
            "language": "hindi"
        })
        results["voice_tts"] = "✅ PASS" if r.headers.get("Content-Type") == "audio/mpeg" else "❌ FAIL"
    except Exception as e:
        results["voice_tts"] = f"❌ Error: {e}"
        
    # 4. PDF Report
    mock_data = {
        "farmer": "Rajesh", "crop": "Wheat",
        "timestamp": "2026-02-27 14:00:00",
        "gps": {"lat": 20.5937, "lon": 78.9629},
        "disease_detection": [{"disease": "Early_Blight", "confidence": 74.5, "severity": "High", "treatment": "Apply Mancozeb"}],
        "plant_health": {"health_score": 52.3, "chlorophyll_pct": 38.7, "nitrogen": "Low", "phosphorus": "Optimal", "potassium": "Low"},
        "weather": {"temp_c": 34.2, "humidity_pct": 84, "condition": "Light Rain", "city": "Nagpur"},
        "npk_recommendations": {"actions": ["Apply Urea 15kg/acre"], "risks": ["Heat Stress"]},
        "yield_prediction": {"predicted_yield": 3.18, "unit": "Tons/Ha", "potential_loss_pct": 29.3, "economic_loss_inr": 61530, "formula": "4.5 x 0.58 = 3.18"}
    }
    try:
        r = requests.post(f"{BASE}/report/pdf", json=mock_data)
        results["pdf_report"] = "✅ PASS" if r.headers.get("Content-Type") == "application/pdf" else f"❌ FAIL ({r.status_code})"
    except Exception as e:
        results["pdf_report"] = f"❌ Error: {e}"
        
    # 5. Notifications Generate
    try:
        r = requests.post(f"{BASE}/notifications/generate", json={
            "farmer_name": "Rajesh",
            "crop": "Wheat",
            "weather": {"temp_c": 36, "humidity_pct": 88, "is_raining": True, "rain_probability": 80},
            "disease": "Early Blight",
            "confidence": 74.5
        })
        results["notifications_generate"] = "✅ PASS" if r.json().get("success") else "❌ FAIL"
        
        # 6. Get Notifications
        r = requests.get(f"{BASE}/notifications/Rajesh")
        notifs = r.json().get("notifications", [])
        results["notifications_get"] = "✅ PASS" if len(notifs) > 0 else "❌ FAIL"
    except Exception as e:
        results["notifications_generate"] = f"❌ Error: {e}"
        
    # Print results
    print("\n" + "="*50)
    print("  AgriScan AI — New Features Test")
    print("="*50)
    passed = sum(1 for v in results.values() if "PASS" in v)
    for test, result in results.items():
        print(f"  {result} \t {test}")
    print("="*50)
    print(f"  TOTAL: {passed}/{len(results)} PASSED")
    if passed == len(results):
        print("  System: ALL NEW FEATURES WORKING 🚀")
    else:
        print("  System: SOME FIXES NEEDED ⚠️")
    print("="*50 + "\n")

if __name__ == "__main__":
    test_all()
