import requests, base64, os

RF_KEY    = "rf_6mD59DdUZTavg16WJAEg9Ss1HfO2"
# Your trained model endpoint — update PROJECT_ID after training
RF_PROJECT = "plant-disease-detection-vpcbc"  # update with your project
RF_VERSION  = "1"
RF_URL = f"https://detect.roboflow.com/{RF_PROJECT}/{RF_VERSION}"

def detect_disease_roboflow(image_path: str) -> dict:
    """
    Use Roboflow YOLOv8 model to detect plant diseases.
    Returns highest confidence detection.
    """
    try:
        # Read and encode image
        with open(image_path, "rb") as f:
            img_b64 = base64.b64encode(f.read()).decode("utf-8")

        resp = requests.post(
            RF_URL,
            params={"api_key": RF_KEY},
            data=img_b64,
            headers={"Content-Type": "application/x-www-form-urlencoded"},
            timeout=15
        )

        if resp.status_code == 200:
            data = resp.json()
            predictions = data.get("predictions", [])

            if predictions:
                # Sort by confidence — take best
                best = sorted(predictions,
                    key=lambda x: x["confidence"],
                    reverse=True)[0]

                disease_name = best["class"].replace("_", " ").title()
                confidence   = round(best["confidence"] * 100, 1)

                return {
                    "disease":          disease_name,
                    "confidence":       confidence,
                    "severity":         _conf_to_severity(confidence),
                    "bounding_box":     {
                        "x": best.get("x"),
                        "y": best.get("y"),
                        "width": best.get("width"),
                        "height": best.get("height"),
                    },
                    "all_detections":   len(predictions),
                    "is_healthy":       disease_name.lower() == "healthy",
                    "treatment":        _get_treatment(disease_name),
                    "source":           "roboflow_yolov8",
                }

            # No detection = healthy
            return {
                "disease":    "Healthy",
                "confidence": 90.0,
                "severity":   "None",
                "is_healthy": True,
                "treatment":  ["No treatment needed"],
                "source":     "roboflow_yolov8",
            }

    except Exception as e:
        print(f"[ROBOFLOW] Error: {e}")

    return _demo_disease()

def _conf_to_severity(conf: float) -> str:
    if conf >= 80:   return "High"
    elif conf >= 60: return "Medium"
    return "Low"

def _get_treatment(disease: str) -> list:
    treatments = {
        "Early Blight":    ["Mancozeb 75% WP @ 2g/L", "Remove affected leaves"],
        "Late Blight":     ["Metalaxyl + Mancozeb @ 2.5g/L", "Avoid overhead irrigation"],
        "Leaf Spot":       ["Copper oxychloride 50% WP @ 3g/L"],
        "Rust":            ["Propiconazole 25% EC @ 1ml/L"],
        "Powdery Mildew":  ["Wettable sulfur 80% WP @ 3g/L"],
        "Bacterial Spot":  ["Copper hydroxide 77% WP @ 2g/L"],
    }
    for key in treatments:
        if key.lower() in disease.lower():
            return treatments[key]
    return ["Consult local agronomist", "Apply broad-spectrum fungicide"]

def _demo_disease() -> dict:
    return {
        "disease":    "Early Blight",
        "confidence": 74.5,
        "severity":   "High",
        "is_healthy": False,
        "treatment":  ["Mancozeb 75% WP @ 2g/L", "Remove affected leaves"],
        "source":     "demo",
    }
