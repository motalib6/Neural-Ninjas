"""
AgriScan - NPK & Nutrient Deficiency Detector
==============================================
OpenCV HSV colour analysis to detect nutrient deficiencies from leaf images.

Deficiency → Leaf Colour Pattern:
  Nitrogen  (N)   → Pale yellow-green, starts from old leaves
  Phosphorus(P)   → Purple/reddish underside
  Potassium (K)   → Brown/scorched leaf edges
  Iron      (Fe)  → Interveinal chlorosis (yellow between green veins)
  Magnesium (Mg)  → Yellow patches between veins on older leaves
  Zinc      (Zn)  → Small whitish/brown necrotic spots

Usage:
    from services.npk_hsv_detector import detect_nutrient_deficiency
    result = detect_nutrient_deficiency("path/to/leaf.jpg")
"""

import cv2
import numpy as np
from pathlib import Path
import logging

logger = logging.getLogger(__name__)

# ── HSV colour ranges (OpenCV H: 0-179, S: 0-255, V: 0-255) ──────────────────
HSV_RANGES = {
    "green_healthy": {
        "lower": np.array([35,  40,  40]),
        "upper": np.array([85, 255, 255]),
    },
    "yellow_pale": {       # N deficiency signature
        "lower": np.array([20, 30, 120]),
        "upper": np.array([35, 255, 255]),
    },
    "yellow_bright": {     # Severe N / Mg deficiency
        "lower": np.array([15, 80, 150]),
        "upper": np.array([30, 255, 255]),
    },
    "purple_red": {        # P deficiency
        "lower": np.array([130, 40, 40]),
        "upper": np.array([170, 255, 200]),
    },
    "brown_scorched": {    # K deficiency (leaf edges)
        "lower": np.array([5, 50, 50]),
        "upper": np.array([20, 255, 180]),
    },
    "white_pale": {        # Fe / Zn interveinal chlorosis
        "lower": np.array([0, 0, 200]),
        "upper": np.array([179, 30, 255]),
    },
    "dark_necrosis": {     # Severe disease / Zn necrotic spots
        "lower": np.array([0, 0, 0]),
        "upper": np.array([179, 100, 60]),
    },
}


def _mask_ratio(hsv_img: np.ndarray, key: str) -> float:
    """Return fraction (0–1) of pixels matching a colour range."""
    r = HSV_RANGES[key]
    mask = cv2.inRange(hsv_img, r["lower"], r["upper"])
    return float(mask.sum() // 255) / max(hsv_img.shape[0] * hsv_img.shape[1], 1)


def _analyse_edge_browning(hsv_img: np.ndarray) -> float:
    """Check if brown pixels concentrate at leaf edges (K deficiency pattern)."""
    h, w = hsv_img.shape[:2]
    edge_band = 15   # px
    # Each slice has a different shape (top/bottom: (15,224,3) vs left/right: (224,15,3))
    # so we must flatten each to (-1, 3) before concatenating, then reshape to
    # a single-column image (N, 1, 3) so cv2.inRange works correctly.
    edges = np.concatenate([
        hsv_img[:edge_band, :].reshape(-1, 3),
        hsv_img[-edge_band:, :].reshape(-1, 3),
        hsv_img[:, :edge_band].reshape(-1, 3),
        hsv_img[:, -edge_band:].reshape(-1, 3),
    ]).reshape(-1, 1, 3)
    r = HSV_RANGES["brown_scorched"]
    mask = cv2.inRange(edges, r["lower"], r["upper"])
    return float(mask.sum() // 255) / max(len(edges), 1)


def detect_nutrient_deficiency(image_path: str) -> dict:
    """
    Analyse a leaf image and return NPK + micronutrient deficiency scores.

    Returns
    -------
    {
        "deficiencies":  [{"nutrient": "N", "severity": "High", "pct": 0.45}, ...],
        "primary":       "Nitrogen",          # top deficiency
        "healthy_ratio": 0.62,
        "colour_ratios": {...},
        "recommendation": "..."
    }
    """
    img = cv2.imread(image_path)
    if img is None:
        logger.warning(f"Cannot read image: {image_path}")
        return _fallback_result()

    img_resized = cv2.resize(img, (224, 224))
    hsv = cv2.cvtColor(img_resized, cv2.COLOR_BGR2HSV)

    # ── Compute colour ratios ─────────────────────────────────────────────────
    ratios = {k: _mask_ratio(hsv, k) for k in HSV_RANGES}
    edge_brown = _analyse_edge_browning(hsv)

    healthy     = ratios["green_healthy"]
    yellow_pct  = ratios["yellow_pale"] + ratios["yellow_bright"]
    purple_pct  = ratios["purple_red"]
    brown_pct   = ratios["brown_scorched"]
    pale_pct    = ratios["white_pale"]
    dark_pct    = ratios["dark_necrosis"]

    # ── Score each nutrient deficiency ────────────────────────────────────────
    scores = {
        "N  (Nitrogen)":    min(1.0, yellow_pct * 2.5),
        "P  (Phosphorus)":  min(1.0, purple_pct * 4.0),
        "K  (Potassium)":   min(1.0, edge_brown * 3.0 + brown_pct * 1.5),
        "Fe (Iron)":        min(1.0, pale_pct   * 3.0),
        "Mg (Magnesium)":   min(1.0, yellow_pct * 1.5 + pale_pct * 1.0),
        "Zn (Zinc)":        min(1.0, dark_pct   * 2.0 + pale_pct * 1.0),
    }

    # Deficiencies with >10% score
    deficiencies = sorted(
        [{"nutrient": k, "severity": _severity(v), "score": round(v, 3)}
         for k, v in scores.items() if v > 0.10],
        key=lambda x: x["score"], reverse=True
    )

    primary = deficiencies[0]["nutrient"] if deficiencies else "None"

    recommendation = _build_recommendation(deficiencies, healthy)

    return {
        "deficiencies":   deficiencies,
        "primary":        primary,
        "healthy_ratio":  round(healthy, 3),
        "colour_ratios":  {k: round(v, 3) for k, v in ratios.items()},
        "recommendation": recommendation,
    }


def _severity(score: float) -> str:
    if score > 0.5:  return "Critical"
    if score > 0.3:  return "High"
    if score > 0.15: return "Moderate"
    return "Low"


def _build_recommendation(deficiencies: list, healthy_ratio: float) -> str:
    remedy_map = {
        "N":  "Urea (46-0-0) 30–45 kg/acre; foliar: 2% Urea spray.",
        "P":  "DAP (18-46-0) 20 kg/acre; Single Super Phosphate 50 kg/acre.",
        "K":  "MOP (Muriate of Potash) 25 kg/acre; Potassium Sulphate spray.",
        "Fe": "Ferrous Sulphate 5g/liter foliar spray; soil: 25 kg/ha.",
        "Mg": "Magnesium Sulphate (Epsom Salt) 10g/liter foliar spray.",
        "Zn": "Zinc Sulphate 25 kg/ha; foliar: 0.5% ZnSO4 spray.",
    }
    if not deficiencies or healthy_ratio > 0.55:
        return ("Patti swasth hai. Koi kami nahi dikh rahi."
                " Standard NPK schedule follow karein.")

    lines = []
    for d in deficiencies[:2]:
        code = d["nutrient"].split()[0].strip()
        if code in remedy_map:
            lines.append(f"{d['nutrient']} ({d['severity']}): {remedy_map[code]}")

    return "  |  ".join(lines) if lines else "Mitti jaanch (Soil Test) karwayein."


def _fallback_result() -> dict:
    return {
        "deficiencies":   [],
        "primary":        "Unknown",
        "healthy_ratio":  0.0,
        "colour_ratios":  {},
        "recommendation": "Image load nahi ho saki. Dobara koshish karein.",
    }


# ── CLI test ──────────────────────────────────────────────────────────────────
if __name__ == "__main__":
    import sys, json
    img_path = sys.argv[1] if len(sys.argv) > 1 else None
    if not img_path:
        # Use a random rice val image
        val = Path("rice_data/val")
        imgs = list(val.rglob("*.jpg")) + list(val.rglob("*.JPG"))
        if imgs:
            import random; img_path = str(random.choice(imgs))
        else:
            print("No test image found. Pass image path as argument.")
            sys.exit(1)

    print(f"\nAnalysing: {img_path}")
    result = detect_nutrient_deficiency(img_path)
    print(f"\nHealthy green ratio : {result['healthy_ratio']:.1%}")
    print(f"Primary deficiency  : {result['primary']}")
    if result["deficiencies"]:
        print("\nDeficiencies detected:")
        for d in result["deficiencies"]:
            print(f"  {d['nutrient']:<18}  {d['severity']:<10}  score={d['score']:.3f}")
    print(f"\nRecommendation:\n  {result['recommendation']}")
