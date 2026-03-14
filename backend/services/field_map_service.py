import base64
from datetime import datetime

try:
    import cv2
    import numpy as np
except ImportError:
    cv2 = None
    np = None


def generate_field_map(zone_data: list, field_area_ha: float = 1.0, crop: str = "Wheat") -> dict:
    if cv2 is None or np is None:
        return _demo_field_map()

    if not zone_data or len(zone_data) < 9:
        return _demo_field_map()

    try:
        map_h, map_w = 300, 300
        cell_h = map_h // 3
        cell_w = map_w // 3

        field_map = np.zeros((map_h, map_w, 3), dtype=np.uint8)

        spray_zones = []
        critical_cells = []
        healthy_cells = []

        for i, zone in enumerate(zone_data[:9]):
            row = i // 3
            col = i % 3
            y1, y2 = row * cell_h, (row + 1) * cell_h
            x1, x2 = col * cell_w, (col + 1) * cell_w
            score = zone.get("score", zone.get("health_score", 75))

            if score >= 70:
                color = (56, 142, 60)
                healthy_cells.append(zone.get("label", f"Z{i + 1}"))
            elif score >= 40:
                color = (255, 193, 7)
            else:
                color = (211, 47, 47)
                critical_cells.append(zone.get("label", f"Z{i + 1}"))

            field_map[y1:y2, x1:x2] = color

            if zone.get("needs_spray", score < 60):
                spray_zones.append(zone.get("label", f"Z{i + 1}"))

            cx = x1 + cell_w // 2 - 20
            cy = y1 + cell_h // 2
            cv2.putText(field_map, f"{score}%", (cx + 2, cy + 2), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (0, 0, 0), 2)
            cv2.putText(field_map, f"{score}%", (cx, cy), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (255, 255, 255), 2)

            label = str(zone.get("label", ""))[:2].upper()
            cv2.putText(field_map, label, (x1 + 5, y1 + 18), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 1)

        for i in range(1, 3):
            cv2.line(field_map, (cell_w * i, 0), (cell_w * i, map_h), (255, 255, 255), 2)
            cv2.line(field_map, (0, cell_h * i), (map_w, cell_h * i), (255, 255, 255), 2)

        cv2.putText(field_map, "N", (map_w // 2 - 5, 15), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 1)

        _, buf = cv2.imencode('.png', field_map)
        map_b64 = base64.b64encode(buf).decode()

        avg_score = round(sum(z.get("score", z.get("health_score", 75)) for z in zone_data[:9]) / 9)
        spray_pct = round(len(spray_zones) / 9 * 100)
        save_pct = 100 - spray_pct

        base_yield = {"Wheat": 3.2, "Rice": 4.5, "Maize": 5.0}.get(crop, 3.0)
        pred_yield = round(base_yield * (avg_score / 100) * 0.95, 2)

        return {
            "map_b64": map_b64,
            "avg_health": avg_score,
            "healthy_zones": healthy_cells,
            "critical_zones": critical_cells,
            "spray_zones": spray_zones,
            "spray_zone_count": len(spray_zones),
            "spray_area_pct": spray_pct,
            "spray_saving_pct": save_pct,
            "spray_message": f"🎯 Precision Spray: Apply to {len(spray_zones)} zones only. Save {save_pct}% pesticide cost!",
            "yield_prediction": {
                "predicted_ton_ha": pred_yield,
                "percentage": round(avg_score * 0.95),
                "grade": "Excellent" if avg_score >= 80 else "Good" if avg_score >= 65 else "Fair" if avg_score >= 50 else "Poor",
            },
            "field_area_ha": field_area_ha,
            "field_area_acres": round(field_area_ha * 2.471, 2),
            "spray_area_ha": round(field_area_ha * spray_pct / 100, 2),
            "cost_saving": {
                "full_spray_cost": round(field_area_ha * 1500),
                "precision_spray_cost": round(field_area_ha * 1500 * spray_pct / 100),
                "saving_rupees": round(field_area_ha * 1500 * save_pct / 100),
            },
            "source": "field_mapping_cv",
            "generated_at": datetime.now().isoformat(),
        }
    except Exception:
        return _demo_field_map()


def _demo_field_map() -> dict:
    return {
        "map_b64": "",
        "avg_health": 66,
        "healthy_zones": ["NW", "N", "NE", "C", "E", "SE"],
        "critical_zones": ["SW"],
        "spray_zones": ["W", "SW", "S"],
        "spray_zone_count": 3,
        "spray_area_pct": 33,
        "spray_saving_pct": 67,
        "spray_message": "🎯 Precision Spray: Apply to 3 zones only. Save 67% pesticide cost!",
        "yield_prediction": {"predicted_ton_ha": 2.8, "percentage": 63, "grade": "Good"},
        "field_area_ha": 1.2,
        "field_area_acres": 2.97,
        "spray_area_ha": 0.4,
        "cost_saving": {"full_spray_cost": 1800, "precision_spray_cost": 594, "saving_rupees": 1206},
        "source": "demo",
        "generated_at": datetime.now().isoformat(),
    }
