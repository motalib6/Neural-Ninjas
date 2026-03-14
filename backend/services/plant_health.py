import cv2
import numpy as np
import logging

logger = logging.getLogger(__name__)

def calculate_health_index(image_path: str) -> float:
    """
    Real OpenCV Plant Health Score using HSV Color Space Analysis.
    Measures Chlorophyll % via green/yellow pixel ratio.
    Source reference: https://github.com/CodeByPinar/Plant-Health-Monitoring

    - Green pixels  → healthy chlorophyll-rich tissue
    - Yellow pixels → stressed / nitrogen-deficient tissue
    Score = green / (green + yellow) × 100  (real, not hardcoded!)
    """
    try:
        img = cv2.imread(image_path)
        if img is None:
            raise ValueError("Image not found")

        # Convert to HSV (Hue, Saturation, Value)
        hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)

        # ── Green range: healthy chlorophyll ─────────────────────────────
        lower_green = np.array([35, 40, 40])
        upper_green = np.array([85, 255, 255])
        green_mask = cv2.inRange(hsv, lower_green, upper_green)

        # ── Yellow range: stressed / N-deficient tissue ──────────────────
        lower_yellow = np.array([20, 40, 40])
        upper_yellow = np.array([35, 255, 255])
        yellow_mask = cv2.inRange(hsv, lower_yellow, upper_yellow)

        total_pixels = img.shape[0] * img.shape[1]
        green_ratio  = np.sum(green_mask  > 0) / total_pixels
        yellow_ratio = np.sum(yellow_mask > 0) / total_pixels

        # Chlorophyll Health Score  (0–100, real output e.g. 62.3)
        health_score = (green_ratio / (green_ratio + yellow_ratio + 0.001)) * 100
        health_score = round(min(100.0, max(0.0, health_score)), 1)

        logger.info(
            f"[PlantHealth] green={green_ratio:.3f}, yellow={yellow_ratio:.3f}, "
            f"score={health_score}"
        )
        return health_score

    except Exception as e:
        logger.error(f"Health Calculation Error: {e}")
        return 0.0


def calculate_health_detail(image_path: str) -> dict:
    """
    Extended health analysis — returns score + pixel ratios for the dashboard.
    """
    try:
        img = cv2.imread(image_path)
        if img is None:
            raise ValueError("Image not found")

        hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)

        green_mask  = cv2.inRange(hsv, np.array([35, 40, 40]), np.array([85, 255, 255]))
        yellow_mask = cv2.inRange(hsv, np.array([20, 40, 40]), np.array([35, 255, 255]))

        total_pixels = img.shape[0] * img.shape[1]
        green_ratio  = round(np.sum(green_mask  > 0) / total_pixels, 4)
        yellow_ratio = round(np.sum(yellow_mask > 0) / total_pixels, 4)

        health_score = round(
            (green_ratio / (green_ratio + yellow_ratio + 0.001)) * 100, 1
        )

        return {
            "health_score":   health_score,
            "green_ratio":    green_ratio,
            "yellow_ratio":   yellow_ratio,
            "chlorophyll_pct": round(green_ratio * 100, 1),
            "stress_pct":      round(yellow_ratio * 100, 1),
        }
    except Exception as e:
        logger.error(f"Health Detail Error: {e}")
        return {"health_score": 0.0, "green_ratio": 0, "yellow_ratio": 0,
                "chlorophyll_pct": 0, "stress_pct": 0}
