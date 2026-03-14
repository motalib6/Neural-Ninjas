import requests
import base64
import json
import os
from datetime import datetime

OLLAMA_URL = "http://localhost:11434"

def encode_image_to_base64(image_path: str) -> str:
    """
    Image file ko base64 string mein convert karo.
    Ollama ko image is format mein chahiye.
    """
    with open(image_path, 'rb') as f:
        return base64.b64encode(f.read()).decode('utf-8')

def detect_disease_ollama(image_path: str, crop_type: str = "unknown") -> dict:
    """
    Ollama llava model use karke disease detect karo.
    """
    print(f"[DISEASE] Analyzing image with Ollama llava...")

    # Check if image exists
    if not os.path.exists(image_path):
        print(f"[DISEASE] ❌ Image not found: {image_path}")
        return _get_demo_disease(crop_type)

    # Check if Ollama is running
    if not _is_ollama_running():
        print("[DISEASE] ❌ Ollama not running — using demo data")
        return _get_demo_disease(crop_type)

    try:
        # Convert image to base64
        img_b64 = encode_image_to_base64(image_path)
        
        # Prompt for disease detection
        prompt = f"""You are an expert agricultural plant pathologist.
Analyze this {crop_type} crop image carefully.
Respond ONLY in this exact JSON format, nothing else:
{{
"disease": "disease name or Healthy",
"confidence": 85,
"severity": "High or Medium or Low or None",
"affected_area_pct": 30,
"symptoms": ["symptom 1", "symptom 2"],
"cause": "pathogen or cause",
"treatment": ["treatment 1", "treatment 2", "treatment 3"],
"prevention": ["prevention 1", "prevention 2"],
"is_healthy": false,
"urgency": "Immediate or Within 3 days or Within 1 week or No action"
}}
Rules:

If plant looks healthy, set disease to "Healthy" and is_healthy to true
confidence should be between 50-99
Be specific about Indian crop diseases
Treatment should use available Indian products"""
        
        # Call Ollama API
        payload = {
            "model": "llava",
            "prompt": prompt,
            "images": [img_b64],
            "stream": False,
            "options": {
                "temperature": 0.1,  # Low = more consistent
                "top_p": 0.9,
            }
        }
        
        resp = requests.post(
            f"{OLLAMA_URL}/api/generate",
            json=payload,
            timeout=60  # llava takes time for image analysis
        )
        
        if resp.status_code != 200:
            print(f"[DISEASE] ❌ Ollama error: {resp.status_code}")
            return _get_demo_disease(crop_type)
        
        # Parse response
        result_text = resp.json().get('response', '')
        print(f"[DISEASE] Raw response: {result_text[:200]}...")
        
        # Extract JSON from response
        disease_data = _parse_json_response(result_text)
        
        if disease_data:
            disease_data['source'] = 'ollama_llava'
            disease_data['model'] = 'llava'
            disease_data['crop'] = crop_type
            print(f"[DISEASE] ✅ Detected: {disease_data.get('disease')} "
                  f"({disease_data.get('confidence')}%)")
            return disease_data
        else:
            print("[DISEASE] ❌ Could not parse JSON — using demo")
            return _get_demo_disease(crop_type)
            
    except requests.Timeout:
        print("[DISEASE] ❌ Ollama timeout (60s) — using demo")
        return _get_demo_disease(crop_type)
    except Exception as e:
        print(f"[DISEASE] ❌ Error: {e}")
        return _get_demo_disease(crop_type)

def _parse_json_response(text: str) -> dict or None:
    """
    Extract JSON from Ollama response text.
    Ollama sometimes adds extra text around JSON.
    """
    # Try direct parse first
    try:
        return json.loads(text.strip())
    except:
        pass
    # Try finding JSON in text
    try:
        start = text.find('{')
        end = text.rfind('}') + 1
        if start != -1 and end > start:
            json_str = text[start:end]
            return json.loads(json_str)
    except:
        pass

    return None

def _is_ollama_running() -> bool:
    """Check if Ollama server is running."""
    try:
        resp = requests.get(f"{OLLAMA_URL}/api/tags", timeout=3)
        return resp.status_code == 200
    except:
        return False

def _get_demo_disease(crop_type: str) -> dict:
    """
    Demo disease data when Ollama not available.
    Used as fallback — never crashes app.
    """
    import random
    diseases = [
        {
            "disease": "Early Blight",
            "confidence": 74,
            "severity": "High",
            "affected_area_pct": 35,
            "symptoms": ["Brown circular spots", "Yellow halo around spots", "Lower leaves affected first"],
            "cause": "Fungal - Alternaria solani",
            "treatment": [
                "Apply Mancozeb 75% WP @ 2g/litre water",
                "Remove and destroy affected leaves",
                "Improve air circulation between plants"
            ],
            "prevention": ["Crop rotation", "Avoid overhead irrigation", "Plant resistant varieties"],
            "is_healthy": False,
            "urgency": "Within 3 days",
            "source": "demo",
        },
        {
            "disease": "Healthy",
            "confidence": 92,
            "severity": "None",
            "affected_area_pct": 0,
            "symptoms": [],
            "cause": "None",
            "treatment": ["No treatment needed", "Continue current farming practices"],
            "prevention": ["Regular monitoring", "Balanced fertilization"],
            "is_healthy": True,
            "urgency": "No action",
            "source": "demo",
        }
    ]
    result = random.choice(diseases)
    result['crop'] = crop_type
    result['model'] = 'demo'
    return result
