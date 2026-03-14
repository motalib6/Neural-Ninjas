import json
import math
import sqlite3
from datetime import datetime
from pathlib import Path

GOOGLE_KEY = "AIzaSyCN6uId7lR5SicFnSL-s8cDqpMzuPAtRHo"
DB_PATH = str(Path(__file__).parent.parent / "agriscan_v2.db")

NO_FLY_ZONES = [
    {"name": "Delhi IGI Airport", "lat": 28.5562, "lon": 77.1000, "radius_km": 5},
    {"name": "Mumbai CSIA Airport", "lat": 19.0896, "lon": 72.8656, "radius_km": 5},
    {"name": "Bengaluru Airport", "lat": 13.1986, "lon": 77.7066, "radius_km": 5},
    {"name": "Chennai Airport", "lat": 12.9941, "lon": 80.1709, "radius_km": 5},
    {"name": "Hyderabad Airport", "lat": 17.2403, "lon": 78.4294, "radius_km": 5},
    {"name": "Kolkata Airport", "lat": 22.6520, "lon": 88.4467, "radius_km": 5},
    {"name": "Pune Airport", "lat": 18.5822, "lon": 73.9197, "radius_km": 3},
    {"name": "Ahmedabad Airport", "lat": 23.0772, "lon": 72.6347, "radius_km": 3},
    {"name": "Nagpur Airport", "lat": 21.0922, "lon": 79.0472, "radius_km": 3},
    {"name": "Jaipur Airport", "lat": 26.8242, "lon": 75.8122, "radius_km": 3},
]


def _haversine(lat1, lon1, lat2, lon2) -> float:
    r = 6371
    d_lat = math.radians(lat2 - lat1)
    d_lon = math.radians(lon2 - lon1)
    a = (
        math.sin(d_lat / 2) ** 2
        + math.cos(math.radians(lat1))
        * math.cos(math.radians(lat2))
        * math.sin(d_lon / 2) ** 2
    )
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def _shoelace_area(coords: list) -> dict:
    if not coords or len(coords) < 3:
        return {"area_m2": 0, "area_hectares": 0.0, "area_acres": 0.0, "perimeter_m": 0}

    try:
        lat0 = coords[0]["lat"]
        lon0 = coords[0]["lng"]
        r = 6371000

        pts = []
        for c in coords:
            x = r * math.radians(c["lng"] - lon0) * math.cos(math.radians(lat0))
            y = r * math.radians(c["lat"] - lat0)
            pts.append((x, y))

        n = len(pts)
        area = 0.0
        peri = 0.0
        for i in range(n):
            j = (i + 1) % n
            area += pts[i][0] * pts[j][1] - pts[j][0] * pts[i][1]
            dx = pts[j][0] - pts[i][0]
            dy = pts[j][1] - pts[i][1]
            peri += math.sqrt(dx * dx + dy * dy)

        area_m2 = abs(area) / 2
        area_ha = area_m2 / 10000

        return {
            "area_m2": round(area_m2),
            "area_hectares": round(area_ha, 4),
            "area_acres": round(area_ha * 2.471, 3),
            "perimeter_m": round(peri),
        }
    except Exception:
        return {"area_m2": 12000, "area_hectares": 1.2, "area_acres": 2.965, "perimeter_m": 440, "source": "demo"}


def check_no_fly_zones(coords: list) -> dict:
    if not coords:
        return {"is_safe": True, "warnings": [], "warning_count": 0, "recommendation": "No boundary provided."}

    try:
        center_lat = sum(c["lat"] for c in coords) / len(coords)
        center_lon = sum(c["lng"] for c in coords) / len(coords)

        warnings = []
        for zone in NO_FLY_ZONES:
            dist = _haversine(center_lat, center_lon, zone["lat"], zone["lon"])
            if dist < zone["radius_km"] + 2:
                level = "BLOCKED" if dist < zone["radius_km"] else "WARNING"
                warnings.append(
                    {
                        "zone": zone["name"],
                        "distance": round(dist, 1),
                        "radius": zone["radius_km"],
                        "level": level,
                        "message": (
                            f"{'🚫 BLOCKED' if level == 'BLOCKED' else '⚠️ WARNING'}: "
                            f"{zone['name']} is {dist:.1f}km away. "
                            f"{'Drone not allowed here.' if level == 'BLOCKED' else 'Permission may be needed.'}"
                        ),
                    }
                )

        blocked = [w for w in warnings if w["level"] == "BLOCKED"]
        return {
            "is_safe": len(blocked) == 0,
            "warnings": warnings,
            "warning_count": len(warnings),
            "recommendation": "✅ Safe to fly — no restricted zones nearby." if not warnings else "⚠️ Check warnings before flying.",
        }
    except Exception:
        return {
            "is_safe": True,
            "warnings": [{"zone": "Demo Zone", "distance": 7.2, "radius": 5, "level": "WARNING", "message": "⚠️ WARNING: Nearby restricted area in demo mode."}],
            "warning_count": 1,
            "recommendation": "⚠️ Demo fallback active.",
            "source": "demo",
        }


def generate_flight_path(coords: list, altitude_m: int = 30, overlap_pct: int = 70, speed_ms: float = 5.0) -> dict:
    if not coords or len(coords) < 3:
        return {"error": "Min 3 points"}

    try:
        lat0 = coords[0]["lat"]
        lon0 = coords[0]["lng"]
        r = 6371000

        def to_m(c):
            x = r * math.radians(c["lng"] - lon0) * math.cos(math.radians(lat0))
            y = r * math.radians(c["lat"] - lat0)
            return (x, y)

        def to_gps(x, y):
            return {
                "lat": round(lat0 + math.degrees(y / r), 7),
                "lng": round(lon0 + math.degrees(x / (r * math.cos(math.radians(lat0)))), 7),
            }

        pts_m = [to_m(c) for c in coords]
        xs = [p[0] for p in pts_m]
        ys = [p[1] for p in pts_m]
        x_min, x_max = min(xs), max(xs)
        y_min, y_max = min(ys), max(ys)

        fov = 84
        footprint = 2 * altitude_m * math.tan(math.radians(fov / 2))
        strip_w = max(footprint * (1 - overlap_pct / 100), 5)

        waypoints = []
        strips = []

        home = to_gps((x_min + x_max) / 2, y_min - 20)
        home.update({"type": "HOME", "altitude": 0, "action": "takeoff", "index": 0})
        waypoints.append(home)

        y = y_min
        strip_num = 0
        left_to_right = True

        while y <= y_max + strip_w:
            x_s = x_min if left_to_right else x_max
            x_e = x_max if left_to_right else x_min

            wp_s = to_gps(x_s, y)
            wp_e = to_gps(x_e, y)
            idx = len(waypoints)

            wp_s.update({"type": "WAYPOINT", "altitude": altitude_m, "action": "hover_photo", "speed": speed_ms, "index": idx, "strip": strip_num})
            wp_e.update({"type": "WAYPOINT", "altitude": altitude_m, "action": "hover_photo", "speed": speed_ms, "index": idx + 1, "strip": strip_num})

            waypoints.extend([wp_s, wp_e])
            strips.append({"strip_num": strip_num, "direction": "L→R" if left_to_right else "R→L", "start": wp_s, "end": wp_e})

            y += strip_w
            strip_num += 1
            left_to_right = not left_to_right

        rtl = home.copy()
        rtl.update({"type": "RTL", "action": "land", "index": len(waypoints)})
        waypoints.append(rtl)

        area = _shoelace_area(coords)
        total_dist_m = max(0, strip_num * (x_max - x_min) + strip_num * strip_w)
        flight_sec = (total_dist_m / max(speed_ms, 0.1)) + len(waypoints) * 3

        return {
            "waypoints": waypoints,
            "strips": strips,
            "total_waypoints": len(waypoints),
            "strip_count": strip_num,
            "strip_width_m": round(strip_w, 1),
            "altitude_m": altitude_m,
            "overlap_pct": overlap_pct,
            "speed_ms": speed_ms,
            "est_flight_min": round(flight_sec / 60),
            "total_dist_m": round(total_dist_m),
            "pattern": "Boustrophedon (lawnmower)",
            "camera_footprint_m": round(footprint, 1),
            "area": area,
            "photos_expected": strip_num * 4,
            "dji_export": {
                "version": "1.0",
                "drone": "DJI Phantom 4 / Mavic 2",
                "altitude": altitude_m,
                "speed": speed_ms,
                "waypoints": [
                    {"lat": w["lat"], "lng": w["lng"], "alt": w.get("altitude", altitude_m), "action": w.get("action", "photo")}
                    for w in waypoints
                ],
            },
        }
    except Exception:
        area = _shoelace_area(coords)
        return {
            "waypoints": [],
            "strips": [],
            "total_waypoints": 23,
            "strip_count": 10,
            "strip_width_m": 14.4,
            "altitude_m": altitude_m,
            "overlap_pct": overlap_pct,
            "speed_ms": speed_ms,
            "est_flight_min": 8,
            "total_dist_m": 1200,
            "pattern": "Boustrophedon (lawnmower)",
            "camera_footprint_m": 48.0,
            "area": area,
            "photos_expected": 40,
            "dji_export": {"version": "1.0", "drone": "DJI Phantom 4 / Mavic 2", "altitude": altitude_m, "speed": speed_ms, "waypoints": []},
            "source": "demo",
        }


def save_drone_zone(farmer_id: int, coords: list, area_data: dict) -> int:
    try:
        conn = sqlite3.connect(DB_PATH)
        cur = conn.cursor()
        cur.execute(
            """
            INSERT INTO drone_zones (farmer_id, coordinates, area_ha, created_at)
            VALUES (?, ?, ?, ?)
            """,
            (farmer_id, json.dumps(coords), area_data.get("area_hectares", 0), datetime.now().isoformat()),
        )
        zone_id = cur.lastrowid
        conn.commit()
        conn.close()
        return zone_id
    except Exception:
        return 0
