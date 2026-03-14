"""
yield_predictor.py — ML Yield Prediction (Random Forest + Formula Blend)
AgriScan AI | HYPERSPACE INNOVATION HACKATHON 2026
--------------------------------------------------------------------------
Predicts crop yield in kg/ha from:
  • Health score (0-100)
  • NPK levels (N, P, K in kg/ha)
  • Weather (temperature, humidity, rain)
  • Disease severity
  • Crop type

Strategy:
  1. Try trained scikit-learn RandomForest model from disk.
  2. Fall back to agronomic formula blend if model not found.
"""

import os
import logging
import json
from pathlib import Path

logger = logging.getLogger(__name__)

_BACKEND   = Path(__file__).parent.parent
_MODEL_DIR = _BACKEND / "models"

SKLEARN_AVAILABLE = False
try:
    from sklearn.ensemble import RandomForestRegressor
    import numpy as np
    SKLEARN_AVAILABLE = True
except ImportError:
    logger.warning("[YieldPredictor] scikit-learn not available — using formula blend.")

# ── Crop baseline yield table (kg/ha under optimal conditions) ────────────────
CROP_BASELINES = {
    "Tomato":      65_000,
    "Potato":      30_000,
    "Pepper":      18_000,
    "Rice":         6_500,
    "Corn":         9_500,
    "Wheat":        4_200,
    "Grape":       15_000,
    "Apple":       25_000,
    "Citrus":      30_000,
    "Strawberry":  20_000,
    "Default":      5_000,
}

SEVERITY_PENALTY = {
    "NONE":   0.00,
    "MEDIUM": 0.15,
    "HIGH":   0.30,
    "URGENT": 0.50,
}

# ── Trained model cache ───────────────────────────────────────────────────────
_rf_model     = None
_rf_meta      = None
_model_loaded = False   # prevents retrying on every call


def _load_rf_model():
    global _rf_model, _rf_meta, _model_loaded
    if _model_loaded:
        return _rf_model

    _model_loaded = True
    meta_path  = _MODEL_DIR / "yield_model_meta.json"
    model_path = _MODEL_DIR / "yield_model.pkl"

    if not model_path.exists():
        logger.info("[YieldPredictor] No saved RF model found — using formula blend.")
        return None

    try:
        import pickle
        with open(model_path, "rb") as f:
            _rf_model = pickle.load(f)
        if meta_path.exists():
            with open(meta_path) as f:
                _rf_meta = json.load(f)
        logger.info("[YieldPredictor] RandomForest model loaded from disk ✓")
    except Exception as e:
        logger.warning(f"[YieldPredictor] Failed to load RF model: {e}")
        _rf_model = None

    return _rf_model


def _build_feature_vector(
    health_score: float,
    n: float, p: float, k: float,
    temp: float, humidity: float, rain: bool,
    severity_penalty: float,
) -> "np.ndarray":
    """Encode inputs into the 8-feature vector expected by the RF model."""
    import numpy as np
    rain_flag = 1.0 if rain else 0.0
    return np.array([[
        health_score,
        n, p, k,
        temp,
        humidity,
        rain_flag,
        severity_penalty,
    ]], dtype=float)


def _formula_blend(
    crop: str,
    health_score: float,
    n: float, p: float, k: float,
    temp: float, humidity: float, rain: bool,
    disease_severity: str,
) -> float:
    """
    Agronomic formula-based yield estimation.
    Blends baseline with multiplicative stress factors.
    """
    baseline = CROP_BASELINES.get(crop, CROP_BASELINES["Default"])

    # Health factor  (0.3 → 1.0)
    health_factor = 0.3 + (health_score / 100) * 0.7

    # NPK factor  (optimal = 1.0, deficiencies reduce)
    n_opt, p_opt, k_opt = 80, 60, 70
    npk_factor = (
        min(n / n_opt, 1.2) *
        min(p / p_opt, 1.2) *
        min(k / k_opt, 1.2)
    ) ** (1 / 3)
    npk_factor = min(npk_factor, 1.1)   # cap excess bonus

    # Temperature factor (optimal 20-30 °C for most crops)
    if 20 <= temp <= 30:
        temp_factor = 1.0
    elif temp < 10 or temp > 42:
        temp_factor = 0.5
    else:
        temp_factor = 0.75

    # Humidity
    humidity_factor = 1.0 if 40 <= humidity <= 80 else 0.85

    # Disease penalty
    disease_penalty = 1.0 - SEVERITY_PENALTY.get(disease_severity, 0)

    yield_kg_ha = (
        baseline *
        health_factor *
        npk_factor *
        temp_factor *
        humidity_factor *
        disease_penalty
    )
    return round(yield_kg_ha, 1)


def predict(
    crop:             str   = "Default",
    health_score:     float = 50.0,
    npk:              dict  = None,
    weather:          dict  = None,
    disease_severity: str   = "NONE",
) -> dict:
    """
    Public entry point.

    Parameters
    ----------
    crop             : Crop name (see CROP_BASELINES keys)
    health_score     : 0-100
    npk              : {"N": {..., "value": x}, "P": {...}, "K": {...}}
    weather          : {"temp": x, "humidity": y, "rain": bool}
    disease_severity : "NONE" | "MEDIUM" | "HIGH" | "URGENT"

    Returns
    -------
    dict with predicted_yield_kg_ha, potential_yield_kg_ha, yield_gap_pct, method.
    """
    npk     = npk     or {}
    weather = weather or {}

    n   = npk.get("N", {}).get("value", 60.0)
    p   = npk.get("P", {}).get("value", 50.0)
    k   = npk.get("K", {}).get("value", 55.0)
    t   = weather.get("temp",     25.0)
    rh  = weather.get("humidity", 60.0)
    rn  = bool(weather.get("rain", False))
    sp  = SEVERITY_PENALTY.get(disease_severity, 0)
    baseline  = CROP_BASELINES.get(crop, CROP_BASELINES["Default"])

    logger.info(
        f"[YieldPredictor] crop={crop}  health={health_score}  "
        f"N={n} P={p} K={k}  temp={t}  sev={disease_severity}"
    )

    predicted = None
    method    = "formula"

    # ── Try RF model ──────────────────────────────────────────────────────────
    if SKLEARN_AVAILABLE:
        model = _load_rf_model()
        if model is not None:
            try:
                X         = _build_feature_vector(health_score, n, p, k, t, rh, rn, sp)
                predicted = float(model.predict(X)[0])
                method    = "random_forest"
                logger.info(f"[YieldPredictor] RF prediction: {predicted:.1f} kg/ha")
            except Exception as e:
                logger.warning(f"[YieldPredictor] RF inference error: {e}")

    # ── Formula blend ─────────────────────────────────────────────────────────
    if predicted is None:
        predicted = _formula_blend(crop, health_score, n, p, k, t, rh, rn, disease_severity)
        logger.info(f"[YieldPredictor] Formula prediction: {predicted:.1f} kg/ha")

    # Potential = baseline under ideal conditions
    potential  = float(baseline * 0.85)   # 85% of theoretical max
    gap_pct    = round(max(0, (potential - predicted) / potential * 100), 1)

    return {
        "crop":                   crop,
        "predicted_yield_kg_ha":  round(predicted, 1),
        "potential_yield_kg_ha":  round(potential, 1),
        "yield_gap_pct":          gap_pct,
        "yield_gap_kg_ha":        round(max(0, potential - predicted), 1),
        "method":                 method,
        "inputs": {
            "health_score":     health_score,
            "N":                n, "P": p, "K": k,
            "temp":             t,
            "humidity":         rh,
            "rain":             rn,
            "disease_severity": disease_severity,
        },
    }
