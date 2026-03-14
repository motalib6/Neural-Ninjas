"""
decision_engine.py — Agronomic Recommendation Engine
AgriScan AI | HYPERSPACE INNOVATION HACKATHON 2026
------------------------------------------------------
Combines pest detection + health analysis + weather risks
into a prioritised action plan.

Priority levels: URGENT → HIGH → MEDIUM → LOW → INFO
"""

import logging
from datetime import datetime

logger = logging.getLogger(__name__)

# ── Disease → Treatment knowledge base ───────────────────────────────────────
DISEASE_TREATMENTS = {
    "Tomato_Late_blight": {
        "action":    "Apply copper-based fungicide (Bordeaux mixture) immediately",
        "chemical":  "Mancozeb 75 WP @ 2.5 g/L",
        "organic":   "Neem oil spray 3 mL/L + baking soda 5g/L",
        "interval":  "Every 7 days",
    },
    "Tomato_Early_blight": {
        "action":    "Remove infected leaves, apply chlorothalonil fungicide",
        "chemical":  "Chlorothalonil 75 WP @ 2 g/L",
        "organic":   "Copper oxychloride 3 g/L",
        "interval":  "Every 10 days",
    },
    "Tomato_Bacterial_spot": {
        "action":    "Copper-based bactericide spray; avoid overhead irrigation",
        "chemical":  "Copper hydroxide @ 3 g/L",
        "organic":   "Bacillus subtilis bio-fungicide",
        "interval":  "Every 7 days",
    },
    "Tomato_YellowLeaf_Curl_Virus": {
        "action":    "Remove infected plants; control whitefly vector",
        "chemical":  "Imidacloprid 17.8 SL @ 0.5 mL/L for whitefly",
        "organic":   "Yellow sticky traps + neem oil 5 mL/L",
        "interval":  "Immediate; repeat weekly",
    },
    "Tomato_mosaic_virus": {
        "action":    "Remove infected plants; sanitise tools; avoid tobacco use near crop",
        "chemical":  "No curative chemical; control aphid vector with thiamethoxam",
        "organic":   "Garlic extract 10 mL/L spray",
        "interval":  "Immediate",
    },
    "Potato_Late_blight": {
        "action":    "Apply systemic fungicide immediately; hill up plants",
        "chemical":  "Metalaxyl-M + Mancozeb @ 2.5 g/L",
        "organic":   "Bordeaux mixture 1%",
        "interval":  "Every 5–7 days in wet weather",
    },
    "Potato_Early_blight": {
        "action":    "Apply protectant fungicide; maintain plant nutrition",
        "chemical":  "Difenoconazole 10 EC @ 1 mL/L",
        "organic":   "Copper oxychloride 3 g/L",
        "interval":  "Every 10 days",
    },
    "Pepper_Bacterial_spot": {
        "action":    "Copper bactericide spray; improve air circulation",
        "chemical":  "Copper hydroxide 77 WP @ 3 g/L",
        "organic":   "Neem cake soil incorporation",
        "interval":  "Every 7 days",
    },
    "Rice_Bacterial_leaf_blight": {
        "action":    "Apply copper bactericide; drain fields temporarily",
        "chemical":  "Streptomycin sulphate 9% + tetracycline 1% @ 300 g/acre",
        "organic":   "Trichoderma viride @ 5 kg/acre",
        "interval":  "Every 10 days",
    },
    "Rice_Brown_spot": {
        "action":    "Apply fungicide; ensure balanced potassium fertilisation",
        "chemical":  "Iprobenfos 48 EC @ 1.5 mL/L",
        "organic":   "Tricyclazole 75 WP @ 0.6 g/L",
        "interval":  "Every 14 days",
    },
    "Corn_Blight": {
        "action":    "Apply mancozeb fungicide; use resistant varieties next season",
        "chemical":  "Mancozeb 75 WP @ 2 g/L",
        "organic":   "Neem oil 3 mL/L",
        "interval":  "Every 10 days",
    },
    "Wheat_Rust": {
        "action":    "Apply triazole fungicide immediately — spreads rapidly",
        "chemical":  "Propiconazole 25 EC @ 1 mL/L",
        "organic":   "Sulfur dust 3 kg/acre",
        "interval":  "Every 7 days",
    },
    "Citrus_Haunglongbing": {
        "action":    "Remove and destroy infected trees; control psyllid vector",
        "chemical":  "Dimethoate 30 EC @ 2 mL/L for psyllid",
        "organic":   "No cure known — remove trees",
        "interval":  "Immediate action required",
    },
}

# Default treatment for unmapped diseases
_DEFAULT_TREATMENT = {
    "action":    "Consult local agricultural extension officer",
    "chemical":  "Broad-spectrum fungicide/bactericide as appropriate",
    "organic":   "Neem oil 3 mL/L as preventive spray",
    "interval":  "Every 10 days",
}

# ── NPK deficiency recommendations ────────────────────────────────────────────
NPK_RECS = {
    "N": {
        "DEFICIENT": ("Apply urea @ 65 kg/ha or DAP @ 100 kg/ha immediately", "URGENT"),
        "LOW":        ("Top-dress with urea @ 30 kg/ha",                       "HIGH"),
        "EXCESS":     ("Reduce nitrogen fertiliser; risk of soft growth",     "MEDIUM"),
    },
    "P": {
        "DEFICIENT": ("Apply superphosphate @ 40 kg/ha; mix into root zone",   "HIGH"),
        "LOW":        ("Top-dress with DAP @ 50 kg/ha",                        "MEDIUM"),
        "EXCESS":     ("Avoid further phosphate; may lock Zn/Fe",             "LOW"),
    },
    "K": {
        "DEFICIENT": ("Apply MOP (muriate of potash) @ 50 kg/ha",             "HIGH"),
        "LOW":        ("Apply SOP @ 30 kg/ha",                                "MEDIUM"),
        "EXCESS":     ("Flush soil with irrigation; check Ca/Mg balance",     "LOW"),
    },
}

# Weather-risk action map
WEATHER_ACTIONS = {
    "FROST_RISK":         ("Cover crops with frost cloth; apply anti-transpirant",    "URGENT"),
    "HEAT_STRESS":        ("Increase irrigation frequency; apply kaolin clay spray",  "HIGH"),
    "FUNGAL_DISEASE_RISK":("Apply preventive fungicide; improve air circulation",     "HIGH"),
    "DROUGHT_STRESS":     ("Implement drip irrigation; apply mulch 5 cm deep",        "HIGH"),
    "RAIN_BLIGHT_RISK":   ("Apply copper fungicide before rain event",                "MEDIUM"),
}


def _build_disease_rec(pest_result: dict) -> dict | None:
    if not pest_result or pest_result.get("severity") == "NONE":
        return None
    disease  = pest_result.get("disease", "Unknown")
    severity = pest_result.get("severity", "MEDIUM")
    conf     = pest_result.get("confidence", 0)
    treat    = DISEASE_TREATMENTS.get(disease, _DEFAULT_TREATMENT)
    return {
        "category":    "DISEASE",
        "priority":    severity,
        "title":       f"{disease.replace('_', ' ')} detected",
        "action":      treat["action"],
        "chemical":    treat["chemical"],
        "organic":     treat["organic"],
        "schedule":    treat["interval"],
        "confidence":  conf,
    }


def _build_npk_recs(npk: dict) -> list:
    recs = []
    for nutrient, info in npk.items():
        status = info.get("status", "OPTIMAL")
        if status in NPK_RECS.get(nutrient, {}):
            action, priority = NPK_RECS[nutrient][status]
            recs.append({
                "category": "NUTRITION",
                "priority": priority,
                "title":    f"{nutrient} {status.lower()} ({info['value']} {info['unit']})",
                "action":   action,
            })
    return recs


def _build_weather_recs(risks: list) -> list:
    recs = []
    for risk in risks:
        label = risk.get("label")
        if label in WEATHER_ACTIONS:
            action, priority = WEATHER_ACTIONS[label]
            recs.append({
                "category": "WEATHER",
                "priority": priority,
                "title":    f"{label.replace('_', ' ').title()} ({risk.get('value','')})",
                "action":   action,
            })
    return recs


_SEVERITY_ORDER = {"URGENT": 0, "HIGH": 1, "MEDIUM": 2, "LOW": 3, "INFO": 4}


def generate(
    pest_result:   dict,
    health_result: dict,
    weather_result: dict,
    yield_result:  dict | None = None,
) -> dict:
    """
    Master recommendation generator.

    Parameters
    ----------
    pest_result    : output of pest_detector.detect()
    health_result  : output of health_analyzer.analyse()
    weather_result : output of weather_engine.fetch()    (contains weather + risks)
    yield_result   : output of yield_predictor.predict() (optional)

    Returns
    -------
    dict with:
      recommendations  — sorted list of action items
      summary          — plain-English paragraph
      alert_level      — URGENT / HIGH / MEDIUM / LOW
      generated_at     — ISO timestamp
    """
    logger.info("[DecisionEngine] Building recommendations …")

    recs = []

    # 1. Disease / pest recommendations
    disease_rec = _build_disease_rec(pest_result)
    if disease_rec:
        recs.append(disease_rec)

    # 2. Nutrition recommendations
    npk = health_result.get("npk", {})
    recs.extend(_build_npk_recs(npk))

    # 3. Weather-driven recommendations
    risks = weather_result.get("risks", [])
    recs.extend(_build_weather_recs(risks))

    # 4. Yield advisory
    if yield_result:
        predicted = yield_result.get("predicted_yield_kg_ha", 0)
        potential = yield_result.get("potential_yield_kg_ha", 0)
        gap_pct   = yield_result.get("yield_gap_pct", 0)
        if gap_pct > 25:
            recs.append({
                "category": "YIELD",
                "priority": "HIGH",
                "title":    f"Yield gap {gap_pct:.0f}% below potential ({predicted:.0f} vs {potential:.0f} kg/ha)",
                "action":   (
                    "Optimise irrigation, fertilisation, and pest management. "
                    "Consult agronomist for variety selection."
                ),
            })

    # Sort
    recs.sort(key=lambda r: _SEVERITY_ORDER.get(r["priority"], 99))

    # Overall alert level = highest priority present
    alert_level = recs[0]["priority"] if recs else "INFO"

    # Build summary
    disease_name = pest_result.get("disease", "None") if pest_result else "None"
    health_score = health_result.get("health", {}).get("score", 0)
    health_label = health_result.get("health", {}).get("label", "UNKNOWN")
    weather_cond = weather_result.get("weather", {}).get("condition", "N/A")
    temp         = weather_result.get("weather", {}).get("temp", 0)

    summary = (
        f"Field health is {health_label} ({health_score}/100). "
        f"Detected: {disease_name.replace('_', ' ')}. "
        f"Current weather: {weather_cond}, {temp}°C. "
        f"{len(recs)} action item(s) identified — "
        f"highest priority: {alert_level}."
    )

    logger.info(
        f"[DecisionEngine] {len(recs)} recommendations generated. Alert: {alert_level}"
    )

    return {
        "recommendations": recs,
        "summary":         summary,
        "alert_level":     alert_level,
        "total_actions":   len(recs),
        "generated_at":    datetime.utcnow().isoformat() + "Z",
    }
