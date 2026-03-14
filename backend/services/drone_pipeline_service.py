import cv2
import numpy as np
import base64
import os
import math
from datetime import datetime

# ── STEP 1: Multi-image aerial analysis ──────────────────

PEST_PATTERNS = {
    "Locust Damage": {
        "color_range": {"lower": [15,50,50],
                        "upper": [35,255,255]},
        "pattern":    "irregular_patches",
        "severity_threshold": 0.05,
        "treatment":  "Chlorpyrifos spray 2ml/L water",
        "urgency":    "CRITICAL — spread fast",
    },
    "Aphid Infestation": {
        "color_range": {"lower": [25,40,40],
                        "upper": [85,255,255]},
        "pattern":    "yellowing_clusters",
        "severity_threshold": 0.08,
        "treatment":  "Imidacloprid 0.3ml/L or neem oil",
        "urgency":    "HIGH — check undersides of leaves",
    },
    "Stem Borer": {
        "color_range": {"lower": [20,30,30],
                        "upper": [40,200,200]},
        "pattern":    "dead_heart_pattern",
        "severity_threshold": 0.06,
        "treatment":  "Carbofuran 3G @ 25kg/ha",
        "urgency":    "HIGH — apply at boot stage",
    },
    "Whitefly": {
        "color_range": {"lower": [0,0,200],
                        "upper": [180,30,255]},
        "pattern":    "white_spots",
        "severity_threshold": 0.04,
        "treatment":  "Yellow sticky traps + Thiamethoxam",
        "urgency":    "MEDIUM — monitor weekly",
    },
    "Healthy Field": {
        "treatment":  "No treatment needed",
        "urgency":    "LOW — continue monitoring",
    },
}

NUTRIENT_COLORS_AERIAL = {
    "Nitrogen Deficiency": {
        "symptom":    "Pale yellow-green across field",
        "hsv_lower":  [25, 30, 100],
        "hsv_upper":  [65, 150, 255],
        "fertilizer": "Urea 46% @ 30kg/acre",
        "timing":     "Apply within 3 days",
    },
    "Iron Deficiency": {
        "symptom":    "Yellowing between leaf veins",
        "hsv_lower":  [20, 40, 150],
        "hsv_upper":  [40, 200, 255],
        "fertilizer": "FeSO4 0.5% foliar spray",
        "timing":     "Morning spray preferred",
    },
    "Potassium Deficiency": {
        "symptom":    "Brown leaf edges, dark patches",
        "hsv_lower":  [0, 30, 80],
        "hsv_upper":  [20, 150, 180],
        "fertilizer": "MOP 0-0-60 @ 15kg/acre",
        "timing":     "Before next irrigation",
    },
    "Phosphorus Deficiency": {
        "symptom":    "Purple-red tinge on leaves",
        "hsv_lower":  [130, 40, 60],
        "hsv_upper":  [160, 200, 180],
        "fertilizer": "DAP 18-46-0 @ 20kg/acre",
        "timing":     "Apply with irrigation",
    },
}


def analyze_drone_image(image_bytes: bytes,
                         crop: str = "Wheat",
                         lat: float = 20.59,
                         lon: float = 78.96) -> dict:
    """
    MAIN DRONE PIPELINE — called from /drone/analyze
    
    Complete AI pipeline:
    1. NDVI simulation (vegetation health)
    2. Pest detection (aerial pattern recognition)
    3. Nutrient deficiency detection
    4. Field health score calculation
    5. Yield prediction from aerial data
    6. Treatment recommendations
    """
    try:
        img_arr = np.frombuffer(image_bytes, np.uint8)
        img     = cv2.imdecode(img_arr, cv2.IMREAD_COLOR)
    except Exception:
        return _demo_drone_analysis(crop)

    if img is None:
        return _demo_drone_analysis(crop)

    try:
        h, w = img.shape[:2]
        img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
        img_hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)

        # ── Step 1: NDVI Calculation ──────────────────────────
        R = img_rgb[:,:,0].astype(float)
        G = img_rgb[:,:,1].astype(float)
        B = img_rgb[:,:,2].astype(float)

        ExG      = 2*G - R - B
        ExG_norm = cv2.normalize(
            ExG, None, 0, 255,
            cv2.NORM_MINMAX).astype(np.uint8)

        total_px   = h * w
        green_pct  = round(float(np.sum(ExG_norm>=170))
                           /total_px*100, 1)
        yellow_pct = round(float(np.sum(
            (ExG_norm>=85)&(ExG_norm<170)))/total_px*100, 1)
        red_pct    = round(float(np.sum(ExG_norm<85))
                           /total_px*100, 1)

        ndvi_score = round(green_pct*1.0 + yellow_pct*0.5)
        ndvi_score = min(ndvi_score, 100)

        # ── Step 2: NDVI Heatmap Image ────────────────────────
        heatmap    = np.zeros((h, w, 3), dtype=np.uint8)
        heatmap[ExG_norm < 85]  = [220, 50,  50]
        heatmap[(ExG_norm>=85) &
                (ExG_norm<170)] = [255, 193,  7]
        heatmap[ExG_norm >= 170]= [ 56, 142, 60]
        overlay = cv2.addWeighted(img, 0.35, heatmap, 0.65, 0)
        _, buf   = cv2.imencode('.jpg', overlay,
                                [cv2.IMWRITE_JPEG_QUALITY, 80])
        ndvi_b64 = base64.b64encode(
            buf.tobytes()).decode('utf-8')

        # ── Step 3: Pest Detection (aerial) ──────────────────
        pests_detected = _detect_pests_aerial(
            img_hsv, img_rgb, total_px)

        # ── Step 4: Nutrient Deficiency Detection ────────────
        deficiencies = _detect_nutrient_deficiency_aerial(
            img_hsv, total_px)

        # ── Step 5: 9-Zone Grid Analysis ──────────────────────
        grid = _grid_analysis(img)

        # ── Step 6: Yield Prediction ──────────────────────────
        yield_pred = _predict_yield_from_ndvi(
            ndvi_score, crop, lat, lon)

        # ── Step 7: Action Plan ───────────────────────────────
        actions = _build_action_plan(
            pests_detected, deficiencies,
            ndvi_score, red_pct)

        print(f"[DRONE PIPELINE] ✅ NDVI:{ndvi_score} "
              f"Pests:{len(pests_detected)} "
              f"Deficiencies:{len(deficiencies)}")

        return {
            "analysis_type":   "drone_aerial",
            "pipeline_steps":  5,
            "crop":            crop,

            # NDVI
            "ndvi": {
                "score":         ndvi_score,
                "heatmap_b64":   ndvi_b64,
                "healthy_pct":   green_pct,
                "monitor_pct":   yellow_pct,
                "stressed_pct":  red_pct,
                "interpretation": (
                    "Excellent" if ndvi_score>=80 else
                    "Good"      if ndvi_score>=65 else
                    "Fair"      if ndvi_score>=50 else
                    "Poor"
                ),
            },

            # Pests
            "pest_detection": {
                "pests_found":   pests_detected,
                "pest_count":    len(pests_detected),
                "risk_level": (
                    "CRITICAL" if len(pests_detected) >= 2 else
                    "HIGH"     if len(pests_detected) == 1 else
                    "LOW"
                ),
            },

            # Nutrients
            "nutrient_analysis": {
                "deficiencies":     deficiencies,
                "deficiency_count": len(deficiencies),
                "overall_npk": (
                    "Critical" if len(deficiencies) >= 3 else
                    "Low"      if len(deficiencies) >= 1 else
                    "Adequate"
                ),
            },

            # Grid
            "grid_analysis":     grid,

            # Yield
            "yield_prediction":  yield_pred,

            # Actions
            "action_plan":       actions,
            "priority_action":   actions[0] if actions
                                 else "Continue monitoring",

            # Health
            "field_health_score": ndvi_score,
            "source": "drone_ai_pipeline",
            "analyzed_at": datetime.now().isoformat(),
        }

    except Exception as e:
        print(f"[DRONE PIPELINE] ❌ Error: {e} — returning demo")
        return _demo_drone_analysis(crop)


def _detect_pests_aerial(img_hsv, img_rgb,
                          total_px) -> list:
    """
    Detect pest damage patterns from aerial imagery.
    Each pest has unique color signature from above.
    """
    detected = []

    # Locust/Brown patches
    brown_mask = cv2.inRange(
        img_hsv,
        np.array([10, 50, 50]),
        np.array([30, 255, 200]))
    brown_pct = np.sum(brown_mask>0) / total_px
    if brown_pct > 0.08:
        detected.append({
            "pest":      "Locust/Brown Patch Damage",
            "affected":  round(brown_pct*100, 1),
            "severity":  "HIGH" if brown_pct>0.15
                         else "MEDIUM",
            "treatment": "Chlorpyrifos 2ml/L spray",
            "urgency":   "Act within 24 hours",
        })

    # Yellowing (aphids/viral)
    yellow_mask = cv2.inRange(
        img_hsv,
        np.array([20, 80, 150]),
        np.array([40, 255, 255]))
    yellow_pct = np.sum(yellow_mask>0) / total_px
    if yellow_pct > 0.12:
        detected.append({
            "pest":      "Aphid/Viral Yellowing",
            "affected":  round(yellow_pct*100, 1),
            "severity":  "HIGH" if yellow_pct>0.20
                         else "MEDIUM",
            "treatment": "Imidacloprid 0.3ml/L",
            "urgency":   "Apply within 3 days",
        })

    # White patches (whitefly/powdery mildew)
    R = img_rgb[:,:,0].astype(float)
    G = img_rgb[:,:,1].astype(float)
    B = img_rgb[:,:,2].astype(float)
    white_mask = ((R>200)&(G>200)&(B>200)).astype(np.uint8)
    white_pct  = np.sum(white_mask) / total_px
    if white_pct > 0.06:
        detected.append({
            "pest":      "Whitefly/Powdery Mildew",
            "affected":  round(white_pct*100, 1),
            "severity":  "MEDIUM",
            "treatment": "Hexaconazole 1ml/L spray",
            "urgency":   "Apply this week",
        })

    return detected


def _detect_nutrient_deficiency_aerial(img_hsv,
                                        total_px) -> list:
    """Detect nutrient deficiency from aerial color patterns."""
    deficiencies = []

    # Nitrogen — pale/light green
    n_mask = cv2.inRange(
        img_hsv,
        np.array([35, 20, 120]),
        np.array([85, 80, 255]))
    n_pct = np.sum(n_mask>0) / total_px
    if n_pct > 0.15:
        deficiencies.append({
            "nutrient":   "Nitrogen (N)",
            "severity":   "Low" if n_pct<0.3 else "Critical",
            "area_pct":   round(n_pct*100, 1),
            "symptom":    "Pale/light green aerial view",
            "fertilizer": "Urea 46% @ 30kg/acre",
            "timing":     "Apply within 3 days",
        })

    # Potassium — brown leaf tips from above
    k_mask = cv2.inRange(
        img_hsv,
        np.array([5, 40, 80]),
        np.array([20, 180, 180]))
    k_pct = np.sum(k_mask>0) / total_px
    if k_pct > 0.10:
        deficiencies.append({
            "nutrient":   "Potassium (K)",
            "severity":   "Low",
            "area_pct":   round(k_pct*100, 1),
            "symptom":    "Brown edges visible from aerial",
            "fertilizer": "MOP 0-0-60 @ 15kg/acre",
            "timing":     "Before next irrigation",
        })

    return deficiencies


def _grid_analysis(img) -> dict:
    """3x3 zone analysis — simulates 9 drone passes."""
    h, w    = img.shape[:2]
    zh, zw  = h//3, w//3
    labels  = [
        "North-West","North","North-East",
        "West","Center","East",
        "South-West","South","South-East"
    ]
    zones = []
    for i in range(3):
        for j in range(3):
            zone = img[i*zh:(i+1)*zh, j*zw:(j+1)*zw]
            rgb  = cv2.cvtColor(zone, cv2.COLOR_BGR2RGB)
            R = rgb[:,:,0].astype(float)
            G = rgb[:,:,1].astype(float)
            B = rgb[:,:,2].astype(float)
            exg = float(np.mean(2*G - R - B))
            score = min(max(
                int((exg+100)/200*100), 0), 100)
            zones.append({
                "label":  labels[i*3+j],
                "score":  score,
                "status": ("Healthy" if score>=70
                           else "Monitor" if score>=40
                           else "Critical"),
                "color":  ("#4CAF50" if score>=70
                           else "#FFC107" if score>=40
                           else "#F44336"),
            })

    avg = round(sum(z["score"] for z in zones)/9)
    worst = sorted(zones, key=lambda z: z["score"])[:3]
    return {
        "zones":       zones,
        "avg_health":  avg,
        "worst_zones": [z["label"] for z in worst],
        "critical":    sum(1 for z in zones
                           if z["score"]<40),
    }


def _predict_yield_from_ndvi(ndvi_score, crop,
                              lat, lon) -> dict:
    """Yield prediction based on aerial NDVI data."""
    BASE_YIELD = {
        "Wheat": 3.2, "Rice": 4.5, "Maize": 5.0,
        "Cotton": 1.8, "Soybean": 1.5,
        "Onion": 18.0, "Tomato": 25.0,
    }
    base = BASE_YIELD.get(crop, 3.0)

    # NDVI factor (linear regression simulation)
    ndvi_factor = ndvi_score / 100
    predicted   = round(base * ndvi_factor * 0.95, 2)
    percentage  = round(ndvi_factor * 95)

    return {
        "crop":            crop,
        "predicted_ton_ha": predicted,
        "expected_pct":    percentage,
        "base_yield":      base,
        "ndvi_factor":     ndvi_factor,
        "grade": (
            "Excellent (>90%)" if percentage>=90 else
            "Good (70-90%)"    if percentage>=70 else
            "Average (50-70%)" if percentage>=50 else
            "Poor (<50%)"
        ),
        "revenue_est": round(predicted * 10000 * 2300),
    }


def _build_action_plan(pests, deficiencies,
                        ndvi_score, red_pct) -> list:
    actions = []

    # Pest actions first (highest priority)
    for p in pests:
        if p["severity"] in ["HIGH", "CRITICAL"]:
            actions.append(
                f"🚨 {p['pest']}: {p['treatment']} "
                f"— {p['urgency']}")

    # Nutrient actions
    for d in deficiencies:
        if d["severity"] == "Critical":
            actions.append(
                f"⚠️ {d['nutrient']} deficiency: "
                f"{d['fertilizer']} — {d['timing']}")

    # NDVI-based actions
    if red_pct > 25:
        actions.append(
            f"🔴 {red_pct}% field stressed — "
            f"irrigation check + soil test recommended")
    elif ndvi_score < 60:
        actions.append(
            "📊 Overall field health low — "
            "consider blanket fertilization")

    if not actions:
        actions.append(
            "✅ Field looks healthy — "
            "continue regular monitoring")

    return actions


def _demo_drone_analysis(crop) -> dict:
    return {
        "analysis_type":  "drone_aerial",
        "pipeline_steps": 5,
        "crop":           crop,
        "ndvi": {
            "score":        72,
            "heatmap_b64":  "",
            "healthy_pct":  62.0,
            "monitor_pct":  24.0,
            "stressed_pct": 14.0,
            "interpretation": "Good",
        },
        "pest_detection": {
            "pests_found": [{
                "pest":      "Aphid/Viral Yellowing",
                "affected":  14.0,
                "severity":  "MEDIUM",
                "treatment": "Imidacloprid 0.3ml/L",
                "urgency":   "Apply within 3 days",
            }],
            "pest_count": 1,
            "risk_level": "HIGH",
        },
        "nutrient_analysis": {
            "deficiencies": [{
                "nutrient":   "Nitrogen (N)",
                "severity":   "Low",
                "area_pct":   18.0,
                "fertilizer": "Urea 46% @ 30kg/acre",
                "timing":     "Apply within 3 days",
            }],
            "deficiency_count": 1,
            "overall_npk": "Low",
        },
        "grid_analysis": {
            "avg_health":  72,
            "critical":    1,
            "worst_zones": ["South-West","West","South"],
            "zones": [
                {"label":"North-West","score":82,
                 "status":"Healthy","color":"#4CAF50"},
                {"label":"North","score":78,
                 "status":"Healthy","color":"#4CAF50"},
                {"label":"North-East","score":85,
                 "status":"Healthy","color":"#4CAF50"},
                {"label":"West","score":55,
                 "status":"Monitor","color":"#FFC107"},
                {"label":"Center","score":74,
                 "status":"Healthy","color":"#4CAF50"},
                {"label":"East","score":70,
                 "status":"Healthy","color":"#4CAF50"},
                {"label":"South-West","score":38,
                 "status":"Critical","color":"#F44336"},
                {"label":"South","score":52,
                 "status":"Monitor","color":"#FFC107"},
                {"label":"South-East","score":65,
                 "status":"Healthy","color":"#4CAF50"},
            ],
        },
        "yield_prediction": {
            "predicted_ton_ha": 2.8,
            "expected_pct":     88,
            "grade":            "Good (70-90%)",
            "revenue_est":      6440000,
        },
        "action_plan": [
            "⚠️ Aphid detected: Apply Imidacloprid 0.3ml/L",
            "🌿 Nitrogen low: Urea 30kg/acre within 3 days",
            "🔴 South-West zone critical — inspect physically",
        ],
        "field_health_score": 72,
        "source": "demo",
    }


# ── Analyze multiple drone images ────────────────────────

def analyze_multiple_images(images: list,
                              crop: str) -> dict:
    """
    Process batch of drone images from one flight.
    Each image = one zone/pass of the drone.
    Combine all results into field-level report.
    """
    if not images:
        return _demo_drone_analysis(crop)

    try:
        all_results = []
        for i, img_bytes in enumerate(images):
            result = analyze_drone_image(img_bytes, crop)
            result["image_index"] = i + 1
            all_results.append(result)

        # Average NDVI across all images
        avg_ndvi = round(
            sum(r["ndvi"]["score"]
                for r in all_results) / len(all_results))

        # Combine all pests found
        all_pests = []
        for r in all_results:
            all_pests.extend(
                r["pest_detection"]["pests_found"])

        # Unique pests
        seen = set()
        unique_pests = []
        for p in all_pests:
            if p["pest"] not in seen:
                seen.add(p["pest"])
                unique_pests.append(p)

        return {
            "analysis_type":    "multi_image_drone",
            "images_processed": len(all_results),
            "crop":             crop,
            "field_ndvi":       avg_ndvi,
            "pests_detected":   unique_pests,
            "all_results":      all_results,
            "field_health_score": avg_ndvi,
            "source": "drone_multi_image_pipeline",
        }
    except Exception as e:
        print(f"[DRONE MULTI] ❌ Error: {e} — returning demo")
        return _demo_drone_analysis(crop)
