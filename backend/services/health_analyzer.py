"""
health_analyzer.py — OpenCV NPK Leaf Colour Analysis
AgriScan AI | HYPERSPACE INNOVATION HACKATHON 2026
--------------------------------------------------------
Uses HSV colour-space segmentation to estimate:
  • Nitrogen  (N) — leaf greenness / chlorophyll proxy
  • Phosphorus (P) — root-energy proxy via purple/dark hues
  • Potassium  (K) — edge necrosis / yellow-brown proxy
Also computes an NDVI proxy from RGB channels.
5 colour segments: healthy-green, yellow, brown, necrotic, dark.
"""

import logging
import numpy as np
from pathlib import Path

logger = logging.getLogger(__name__)

try:
    import cv2
    CV2_AVAILABLE = True
except ImportError:
    CV2_AVAILABLE = False
    logger.warning("[HealthAnalyzer] OpenCV not available — using PIL fallback.")

try:
    from PIL import Image
    PIL_AVAILABLE = True
except ImportError:
    PIL_AVAILABLE = False

# ── NPK thresholds (agronomic approximations) ─────────────────────────────────
NPK_OPTIMAL = {"N": (60, 100), "P": (40, 80), "K": (50, 90)}   # kg/ha proxy units


def _exclude_soil(hsv_img):
    """
    Remove soil-colored pixels from analysis.
    Soil: dark brown/orange in lower half of image OR 
          very low saturation (grey/white background)
    """
    if not CV2_AVAILABLE:
        return None
        
    # Very dark pixels = soil/shadow, exclude
    dark_mask = hsv_img[:,:,2] < 65
    # Very low saturation = background/sky
    unsaturated_mask = hsv_img[:,:,1] < 45
    # Combine exclusion mask
    exclude = cv2.bitwise_or(
        dark_mask.astype(np.uint8),
        unsaturated_mask.astype(np.uint8)
    )
    return exclude


def _segment_hsv(hsv: np.ndarray) -> dict:
    """
    Segment the HSV image into 5 colour windows.
    Returns ratio dict per segment.
    """
    h, s, v = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
    
    exclude = _exclude_soil(hsv)
    valid_mask = exclude == 0
    valid_pixels = float(valid_mask.sum())
    total = valid_pixels if valid_pixels > 0 else float(h.size)

    segments = {
        "healthy_green": ((h >= 35) & (h <= 85)  & (s > 50)  & (v > 50) & valid_mask).sum() / total,
        "yellow":        ((h >= 20) & (h < 35)   & (s > 60) & valid_mask).sum()               / total,
        "brown":         ((h >= 5)  & (h < 20)   & (s > 50)  & (v > 30) & valid_mask).sum()   / total,
        "necrotic":      ((h <= 10) & (s > 40)   & (v < 120) & valid_mask).sum()               / total,
        "dark":          ((v < 50) & valid_mask).sum()                                            / total,
    }
    return {k: round(float(v_), 4) for k, v_ in segments.items()}


def _ndvi_proxy(img_rgb: np.ndarray) -> float:
    """
    Approximate NDVI using R and G channels as NIR surrogate.
    NDVI_proxy = (G - R) / (G + R + 1e-6)
    Range: -1 (dead) … +1 (lush)
    """
    r = img_rgb[:, :, 0].astype(float)
    g = img_rgb[:, :, 1].astype(float)
    ndvi = (g - r) / (g + r + 1e-6)
    return round(float(ndvi.mean()), 4)


def _infer_nitrogen(yellow_ratio: float) -> dict:
    if yellow_ratio > 0.35:
        return {"status": "Critical Low"}
    elif yellow_ratio > 0.10:
        return {"status": "Low"}
    elif yellow_ratio > 0.06:      # Ensure 5% yellow doesn't trigger Slightly Low
        return {"status": "Slightly Low"}
    else:
        return {"status": "Optimal"}


def _segments_to_npk(segments: dict, ndvi: float) -> dict:
    """
    Heuristic NPK estimation from colour segments and NDVI proxy.

    N (Nitrogen)   → positively correlated with healthy_green & NDVI
    P (Phosphorus) → negatively correlated with dark (purple-tinged leaves)
    K (Potassium)  → negatively correlated with yellow + brown + necrotic
    """
    g  = segments["healthy_green"]
    y  = segments["yellow"]
    br = segments["brown"]
    ne = segments["necrotic"]
    dk = segments["dark"]

    # Nitrogen: 0-150 scale, driven by greenness and NDVI
    n_raw  = (g * 120) + max(0, ndvi * 40) - (y * 30) - (ne * 50)
    n_val  = round(max(10, min(150, n_raw)), 1)
    
    n_status_dict = _infer_nitrogen(y)

    # Phosphorus: 0-100, penalised by dark / purple areas
    p_raw  = 75 - (dk * 80) - (br * 30) + (g * 30)
    p_val  = round(max(5, min(100, p_raw)), 1)

    # Potassium: 0-120, penalised by edge necrosis & yellowing
    k_raw  = 90 - (y * 100) - (br * 60) - (ne * 80) + (g * 20)
    k_val  = round(max(5, min(120, k_raw)), 1)

    def _status(val, optimal):
        lo, hi = optimal
        if val < lo * 0.7:
            return "DEFICIENT"
        if val < lo:
            return "LOW"
        if val <= hi:
            return "OPTIMAL"
        return "EXCESS"

    return {
        "N": {"value": n_val, "unit": "kg/ha", "status": n_status_dict["status"]},
        "P": {"value": p_val, "unit": "kg/ha", "status": _status(p_val, NPK_OPTIMAL["P"])},
        "K": {"value": k_val, "unit": "kg/ha", "status": _status(k_val, NPK_OPTIMAL["K"])},
    }


def _overall_health(segments: dict, ndvi: float) -> dict:
    """Return a 0-100 health score with a label."""
    score = (
        segments["healthy_green"] * 100
        + max(0, ndvi) * 30
        - segments["yellow"]   * 40
        - segments["brown"]    * 50
        - segments["necrotic"] * 80
        - segments["dark"]     * 20
    )
    score = round(max(0, min(100, score)), 1)
    if score >= 80:
        label = "EXCELLENT"
    elif score >= 60:
        label = "GOOD"
    elif score >= 40:
        label = "MODERATE"
    elif score >= 20:
        label = "POOR"
    else:
        label = "CRITICAL"
    return {"score": score, "label": label}


def _analyse_with_cv2(image_path: str) -> dict:
    img_bgr = cv2.imread(image_path)
    if img_bgr is None:
        raise ValueError(f"Cannot read image: {image_path}")

    img_rgb = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2RGB)
    img_hsv = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2HSV)

    segments = _segment_hsv(img_hsv)
    ndvi     = _ndvi_proxy(img_rgb)
    npk      = _segments_to_npk(segments, ndvi)
    health   = _overall_health(segments, ndvi)

    logger.info(
        f"[HealthAnalyzer] segments={segments}  ndvi={ndvi}  "
        f"health={health['label']}({health['score']})"
    )
    return {
        "health":    health,
        "npk":       npk,
        "ndvi":      ndvi,
        "segments":  segments,
        "method":    "opencv_hsv",
    }


def _analyse_with_pil(image_path: str) -> dict:
    """PIL-only fallback when OpenCV is absent."""
    img  = Image.open(image_path).convert("RGB")
    arr  = np.array(img).astype(float)

    r_mean = arr[:, :, 0].mean()
    g_mean = arr[:, :, 1].mean()
    b_mean = arr[:, :, 2].mean()

    ndvi = (g_mean - r_mean) / (g_mean + r_mean + 1e-6)

    # Crude segments from mean colours
    segments = {
        "healthy_green": round(float(np.clip((g_mean - 80) / 175, 0, 1)), 4),
        "yellow":        round(float(np.clip((r_mean + g_mean - b_mean * 2) / 400, 0, 1)), 4),
        "brown":         round(float(np.clip((r_mean - g_mean - b_mean * 0.5) / 200, 0, 1)), 4),
        "necrotic":      0.0,
        "dark":          round(float(np.clip(1 - (r_mean + g_mean + b_mean) / 765, 0, 1)), 4),
    }
    npk    = _segments_to_npk(segments, ndvi)
    health = _overall_health(segments, ndvi)

    return {
        "health":   health,
        "npk":      npk,
        "ndvi":     round(float(ndvi), 4),
        "segments": segments,
        "method":   "pil_fallback",
    }


def analyse(image_path: str) -> dict:
    """
    Public entry point.
    Returns health score, NPK estimates, NDVI proxy, and colour segments.
    """
    logger.info(f"[HealthAnalyzer] Processing: {image_path}")
    try:
        if CV2_AVAILABLE:
            return _analyse_with_cv2(image_path)
        if PIL_AVAILABLE:
            return _analyse_with_pil(image_path)
        raise RuntimeError("Neither OpenCV nor PIL available.")
    except Exception as e:
        logger.error(f"[HealthAnalyzer] Error: {e}")
        return {
            "health":   {"score": 50.0, "label": "UNKNOWN"},
            "npk":      {
                "N": {"value": 60.0, "unit": "kg/ha", "status": "OPTIMAL"},
                "P": {"value": 50.0, "unit": "kg/ha", "status": "OPTIMAL"},
                "K": {"value": 55.0, "unit": "kg/ha", "status": "OPTIMAL"},
            },
            "ndvi":     0.2,
            "segments": {"healthy_green": 0.5, "yellow": 0.1, "brown": 0.1, "necrotic": 0.05, "dark": 0.05},
            "method":   "error_stub",
            "error":    str(e),
        }

