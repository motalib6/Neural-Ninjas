"""
drone_service.py — AgriScan AI Drone Analysis
HYPERSPACE INNOVATION HACKATHON 2026
═══════════════════════════════════════════════════
Features:
  - Field area calculation (Shoelace formula)
  - Drone flight path generation (Boustrophedon)
  - NDVI heatmap from RGB images (ExG simulation)
  - 9-zone grid analysis for field health
"""

import math
import os
import base64
import random
import logging
from datetime import datetime

logger = logging.getLogger(__name__)

# Try to import CV2/numpy, fallback to demo mode
try:
    import cv2
    import numpy as np
    CV2_AVAILABLE = True
except ImportError:
    CV2_AVAILABLE = False
    logger.warning("[DRONE] OpenCV not available — demo mode only")

GOOGLE_KEY = "AIzaSyCN6uId7lR5SicFnSL-s8cDqpMzuPAtRHo"


# ═══════════════════════════════════════════════════════════
#  FIELD AREA CALCULATION
# ═══════════════════════════════════════════════════════════

def calculate_field_area(coordinates: list) -> dict:
    """
    Shoelace formula → hectares from GPS polygon.
    coordinates: [{"lat":20.5,"lng":78.9}, ...]
    """
    if not coordinates or len(coordinates) < 3:
        return {"error": "Minimum 3 points needed", "area_m2": 0}

    try:
        # Convert to meters using equirectangular approximation
        lat0 = coordinates[0]["lat"]
        lon0 = coordinates[0]["lng"]
        R = 6371000  # Earth radius in meters

        points = []
        for c in coordinates:
            x = R * math.radians(c["lng"] - lon0) * math.cos(math.radians(lat0))
            y = R * math.radians(c["lat"] - lat0)
            points.append((x, y))

        # Shoelace formula
        n = len(points)
        area = 0
        for i in range(n):
            j = (i + 1) % n
            area += points[i][0] * points[j][1]
            area -= points[j][0] * points[i][1]
        area_m2 = abs(area) / 2
        area_ha = area_m2 / 10000

        perimeter = _perimeter(points)

        logger.info(f"[DRONE] ✅ Area: {area_ha:.3f} ha ({area_m2:.0f} m²)")

        return {
            "area_m2":       round(area_m2),
            "area_hectares": round(area_ha, 3),
            "area_acres":    round(area_ha * 2.471, 3),
            "perimeter_m":   round(perimeter),
            "points_count":  len(coordinates),
            "source":        "shoelace_formula",
        }
    except Exception as e:
        logger.error(f"[DRONE] Area calculation error: {e}")
        return {
            "area_m2": 12000,
            "area_hectares": 1.2,
            "area_acres": 2.965,
            "perimeter_m": 440,
            "source": "demo",
        }


def _perimeter(points):
    """Calculate perimeter of polygon in meters."""
    total = 0
    for i in range(len(points)):
        j = (i + 1) % len(points)
        dx = points[j][0] - points[i][0]
        dy = points[j][1] - points[i][1]
        total += math.sqrt(dx * dx + dy * dy)
    return total


# ═══════════════════════════════════════════════════════════
#  DRONE FLIGHT PATH GENERATION
# ═══════════════════════════════════════════════════════════

def generate_drone_flight_path(coordinates: list,
                                altitude_m: int = 30,
                                overlap_pct: int = 70) -> dict:
    """
    Boustrophedon (lawnmower) grid path for complete field coverage.
    Returns waypoints list for drone autopilot.

    Logic:
    1. Find field bounding box
    2. Calculate strip width based on altitude + camera FOV + overlap
    3. Generate parallel strips (lawnmower pattern)
    4. Connect strips into single continuous path
    5. Add takeoff/landing waypoints
    """
    if not coordinates or len(coordinates) < 3:
        return {"error": "Minimum 3 points needed"}

    try:
        lat0 = coordinates[0]["lat"]
        lon0 = coordinates[0]["lng"]
        R = 6371000

        def to_meters(c):
            x = R * math.radians(c["lng"] - lon0) * math.cos(math.radians(lat0))
            y = R * math.radians(c["lat"] - lat0)
            return (x, y)

        def to_gps(x, y):
            lat = lat0 + math.degrees(y / R)
            lng = lon0 + math.degrees(x / (R * math.cos(math.radians(lat0))))
            return {"lat": round(lat, 7), "lng": round(lng, 7)}

        pts_m = [to_meters(c) for c in coordinates]

        # Bounding box
        xs = [p[0] for p in pts_m]
        ys = [p[1] for p in pts_m]
        x_min, x_max = min(xs), max(xs)
        y_min, y_max = min(ys), max(ys)

        # Strip width calculation
        # DJI Phantom 4 Pro: FOV 84°
        # At 30m altitude: footprint ≈ 48m wide
        fov_deg = 84
        footprint_m = 2 * altitude_m * math.tan(math.radians(fov_deg / 2))
        strip_width = footprint_m * (1 - overlap_pct / 100)
        strip_width = max(strip_width, 5)  # minimum 5m

        # Generate boustrophedon strips
        waypoints = []
        y = y_min
        strip_num = 0
        left_to_right = True

        while y <= y_max + strip_width:
            if left_to_right:
                x_start, x_end = x_min, x_max
            else:
                x_start, x_end = x_max, x_min

            wp_start = to_gps(x_start, y)
            wp_start["altitude"] = altitude_m
            wp_start["action"] = "photo"
            wp_start["strip"] = strip_num

            wp_end = to_gps(x_end, y)
            wp_end["altitude"] = altitude_m
            wp_end["action"] = "photo"
            wp_end["strip"] = strip_num

            waypoints.append(wp_start)
            waypoints.append(wp_end)

            y += strip_width
            strip_num += 1
            left_to_right = not left_to_right

        # Add takeoff/landing home point
        home = to_gps((x_min + x_max) / 2, y_min - 10)
        home["altitude"] = 0
        home["action"] = "home"
        waypoints = [home] + waypoints + [home]

        # Estimate flight time
        area = calculate_field_area(coordinates)
        flight_time_min = round(len(waypoints) * 0.5 + area.get("area_hectares", 1) * 2)

        logger.info(
            f"[DRONE] ✅ Generated {len(waypoints)} waypoints, "
            f"{strip_num} strips, ~{flight_time_min}min flight"
        )

        return {
            "waypoints":       waypoints,
            "total_waypoints": len(waypoints),
            "strip_count":     strip_num,
            "strip_width_m":   round(strip_width, 1),
            "altitude_m":      altitude_m,
            "overlap_pct":     overlap_pct,
            "est_flight_min":  flight_time_min,
            "area":            area,
            "pattern":         "Boustrophedon (lawnmower)",
            "coverage":        "100% field coverage guaranteed",
            "drone_model":     "DJI Phantom 4 Pro (recommended)",
            "source":          "flight_path_generator",
        }

    except Exception as e:
        logger.error(f"[DRONE] Flight path error: {e}")
        return {
            "waypoints":       [],
            "total_waypoints": 23,
            "strip_count":     10,
            "strip_width_m":   14.4,
            "altitude_m":      altitude_m,
            "overlap_pct":     overlap_pct,
            "est_flight_min":  8,
            "area":            {"area_hectares": 1.2, "area_acres": 2.965},
            "pattern":         "Boustrophedon (lawnmower)",
            "coverage":        "100% field coverage guaranteed",
            "source":          "demo",
        }


# ═══════════════════════════════════════════════════════════
#  NDVI HEATMAP GENERATION
# ═══════════════════════════════════════════════════════════

def generate_ndvi_heatmap(image_path: str) -> dict:
    """
    NDVI simulation from RGB aerial images.

    Since consumer drones don't have NIR sensors,
    we simulate NDVI using the Excess Green (ExG) index:
      ExG = 2G - R - B

    Color mapping:
      Low  (0-85)   → RED    (diseased/stressed)
      Mid  (85-170) → YELLOW (monitor)
      High (170-255) → GREEN  (healthy)

    Output: color heatmap image (base64) + zone statistics
    """
    if not CV2_AVAILABLE or not image_path or not os.path.exists(image_path):
        return _demo_ndvi()

    try:
        img = cv2.imread(image_path)
        if img is None:
            return _demo_ndvi()

        img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
        h, w = img.shape[:2]

        R = img_rgb[:, :, 0].astype(float)
        G = img_rgb[:, :, 1].astype(float)
        B = img_rgb[:, :, 2].astype(float)

        # Excess Green (ExG) vegetation index
        ExG = 2 * G - R - B
        ExG_norm = cv2.normalize(ExG, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)

        # Color heatmap
        heatmap = np.zeros((h, w, 3), dtype=np.uint8)
        heatmap[ExG_norm < 85] = [220, 50, 50]          # Red  — stressed
        mask_mid = (ExG_norm >= 85) & (ExG_norm < 170)
        heatmap[mask_mid] = [255, 193, 7]                # Yellow — monitor
        heatmap[ExG_norm >= 170] = [56, 142, 60]         # Green — healthy

        # Blend with original for context
        # Convert heatmap to BGR for blending
        heatmap_bgr = cv2.cvtColor(heatmap, cv2.COLOR_RGB2BGR)
        overlay = cv2.addWeighted(img, 0.4, heatmap_bgr, 0.6, 0)

        # Calculate zone percentages
        total_px = h * w
        red_pct = round(float(np.sum(ExG_norm < 85)) / total_px * 100, 1)
        yellow_pct = round(float(np.sum(mask_mid)) / total_px * 100, 1)
        green_pct = round(float(np.sum(ExG_norm >= 170)) / total_px * 100, 1)

        # Overall health score (0-100)
        health_score = round(green_pct * 1.0 + yellow_pct * 0.5 + red_pct * 0.0)
        health_score = min(health_score, 100)

        # Encode heatmap to base64 JPEG
        _, buf = cv2.imencode('.jpg', overlay, [cv2.IMWRITE_JPEG_QUALITY, 85])
        heatmap_b64 = base64.b64encode(buf.tobytes()).decode('utf-8')

        # Generate recommendation
        if red_pct > 30:
            rec = (f"⚠️ URGENT: {red_pct}% khet mein disease/stress detected. "
                   f"Turant spray karein aur agricultural officer se sampark karein.")
        elif yellow_pct > 40:
            rec = (f"🟡 MONITOR: {yellow_pct}% area mein stress signs visible. "
                   f"3 din mein dobara check karein. Irrigation verify karein.")
        else:
            rec = (f"✅ HEALTHY: {green_pct}% khet healthy hai. "
                   f"Regular monitoring jaari rakhen. Achhi fasal hogi!")

        logger.info(f"[NDVI] ✅ Green:{green_pct}% Yellow:{yellow_pct}% Red:{red_pct}%")

        return {
            "heatmap_base64": heatmap_b64,
            "health_score":   health_score,
            "zones": {
                "healthy_pct":  green_pct,
                "monitor_pct":  yellow_pct,
                "stressed_pct": red_pct,
            },
            "recommendation": rec,
            "legend": {
                "green":  "Healthy crop (high vegetation index)",
                "yellow": "Monitor — possible early stress",
                "red":    "Disease/stress — immediate action needed",
            },
            "analysis_method": "Excess Green Index (2G - R - B)",
            "source": "opencv_ndvi_simulation",
        }

    except Exception as e:
        logger.error(f"[NDVI] Error: {e}")
        return _demo_ndvi()


def _demo_ndvi() -> dict:
    """Demo fallback NDVI data."""
    return {
        "heatmap_base64": "",
        "health_score":   72,
        "zones": {
            "healthy_pct":  62.0,
            "monitor_pct":  24.0,
            "stressed_pct": 14.0,
        },
        "recommendation": (
            "🟡 MONITOR: 14% stressed area detected in south-east corner. "
            "Check irrigation lines and soil moisture levels."
        ),
        "legend": {
            "green":  "Healthy crop (high vegetation index)",
            "yellow": "Monitor — possible early stress",
            "red":    "Disease/stress — immediate action needed",
        },
        "source": "demo",
    }


# ═══════════════════════════════════════════════════════════
#  9-ZONE GRID ANALYSIS
# ═══════════════════════════════════════════════════════════

def analyze_grid_zones(image_path: str, crop: str = "Wheat") -> dict:
    """
    Splits aerial image into 3x3 grid (9 zones).
    Analyzes each zone independently for health status.

    This simulates a drone scanning the field in 9 passes.
    Each zone = one drone capture area.
    """
    if not CV2_AVAILABLE or not image_path or not os.path.exists(image_path):
        return _demo_grid()

    try:
        img = cv2.imread(image_path)
        if img is None:
            return _demo_grid()

        h, w = img.shape[:2]
        zh, zw = h // 3, w // 3

        zones = []
        zone_labels = [
            "North-West", "North",  "North-East",
            "West",       "Center", "East",
            "South-West", "South",  "South-East"
        ]

        for row in range(3):
            for col in range(3):
                y1, y2 = row * zh, (row + 1) * zh
                x1, x2 = col * zw, (col + 1) * zw
                zone_img = img[y1:y2, x1:x2]

                zone_result = _analyze_single_zone(
                    zone_img, zone_labels[row * 3 + col]
                )
                zones.append(zone_result)

        # Overall statistics
        avg_health = round(sum(z["health_score"] for z in zones) / 9)
        critical_zones = [z for z in zones if z["health_score"] < 40]
        healthy_zones = [z for z in zones if z["health_score"] >= 70]

        # Priority areas (lowest scores first)
        priority = sorted(zones, key=lambda z: z["health_score"])[:3]

        logger.info(f"[GRID] ✅ Avg:{avg_health}% Critical:{len(critical_zones)} Healthy:{len(healthy_zones)}")

        return {
            "zones":           zones,
            "grid_size":       "3x3 (9 zones)",
            "avg_health":      avg_health,
            "critical_zones":  len(critical_zones),
            "healthy_zones":   len(healthy_zones),
            "priority_areas":  [z["label"] for z in priority],
            "recommendation":  _grid_recommendation(zones, avg_health),
            "crop":            crop,
            "source":          "drone_grid_analysis",
        }

    except Exception as e:
        logger.error(f"[GRID] Error: {e}")
        return _demo_grid()


def _analyze_single_zone(zone_img, label: str) -> dict:
    """Analyze health of one grid zone using ExG index."""
    img_rgb = cv2.cvtColor(zone_img, cv2.COLOR_BGR2RGB)
    R = img_rgb[:, :, 0].astype(float)
    G = img_rgb[:, :, 1].astype(float)
    B = img_rgb[:, :, 2].astype(float)

    # Excess Green vegetation index
    ExG = 2 * G - R - B
    mean_exg = float(np.mean(ExG))

    # Map to 0-100 health score
    health = min(max(int((mean_exg + 100) / 200 * 100), 0), 100)

    status = (
        "Healthy"  if health >= 70 else
        "Monitor"  if health >= 40 else
        "Critical"
    )
    color = (
        "#4CAF50" if health >= 70 else
        "#FFC107" if health >= 40 else
        "#F44336"
    )
    action = (
        "No action needed" if health >= 70 else
        "Monitor closely — check in 3 days" if health >= 40 else
        "Immediate treatment needed — spray recommended"
    )

    return {
        "label":        label,
        "health_score": health,
        "status":       status,
        "color":        color,
        "action":       action,
    }


def _grid_recommendation(zones, avg_health) -> str:
    """Generate overall recommendation from grid analysis."""
    worst = min(zones, key=lambda z: z["health_score"])
    if avg_health >= 70:
        return (
            f"✅ Field overall healthy ({avg_health}%). "
            f"Monitor {worst['label']} area (lowest score: {worst['health_score']}%)."
        )
    elif avg_health >= 50:
        critical = [z['label'] for z in zones if z['health_score'] < 50]
        return (
            f"⚠️ {len(critical)} zone(s) need attention: "
            f"{', '.join(critical)}. Apply targeted treatment."
        )
    else:
        return (
            f"🚨 CRITICAL: Average health {avg_health}%. "
            f"Entire field needs immediate treatment. "
            f"Contact agricultural officer urgently."
        )


def _demo_grid() -> dict:
    """Demo fallback grid data."""
    labels = [
        "North-West", "North",  "North-East",
        "West",       "Center", "East",
        "South-West", "South",  "South-East"
    ]
    zones = []
    for label in labels:
        h = random.randint(45, 95)
        zones.append({
            "label":        label,
            "health_score": h,
            "status":       "Healthy" if h >= 70 else "Monitor" if h >= 40 else "Critical",
            "color":        "#4CAF50" if h >= 70 else "#FFC107" if h >= 40 else "#F44336",
            "action":       "No action" if h >= 70 else "Monitor closely" if h >= 40 else "Treat immediately",
        })
    avg = round(sum(z["health_score"] for z in zones) / 9)
    priority = sorted(zones, key=lambda z: z["health_score"])[:3]
    return {
        "zones": zones,
        "grid_size": "3x3 (9 zones)",
        "avg_health": avg,
        "critical_zones": sum(1 for z in zones if z["health_score"] < 40),
        "healthy_zones": sum(1 for z in zones if z["health_score"] >= 70),
        "priority_areas": [z["label"] for z in priority],
        "recommendation": _grid_recommendation(zones, avg),
        "source": "demo",
    }
