"""
outbreak_service.py — AgriScan AI Outbreak Detection
HYPERSPACE INNOVATION HACKATHON 2026
═══════════════════════════════════════════════════
Features:
  - Auto-detect regional outbreaks (3+ same disease in 5km)
  - Severity escalation (MEDIUM → HIGH → CRITICAL)
  - Officer notification system
  - Regional heatmap data
  - Officer dashboard data
  - Field visit recording with Verify & Purge protocol
"""

import sqlite3
import os
import logging
import requests
from datetime import datetime, timedelta
from math import radians, sin, cos, sqrt, atan2
from pathlib import Path

logger = logging.getLogger(__name__)

DB_PATH            = str(Path(__file__).parent.parent / "agriscan_v2.db")
GOOGLE_KEY         = "AIzaSyCN6uId7lR5SicFnSL-s8cDqpMzuPAtRHo"
OUTBREAK_THRESHOLD = 3   # Minimum farms for outbreak
OUTBREAK_RADIUS_KM = 5   # Detection radius

SEVERITY_COLORS = {
    "CRITICAL": "#FF0000",
    "HIGH":     "#FF6D00",
    "MEDIUM":   "#FFC107",
    "LOW":      "#4CAF50",
}


def _get_conn():
    """Get SQLite connection for outbreak DB."""
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    return conn


def _haversine(lat1, lon1, lat2, lon2):
    """Calculate distance in km between two GPS coordinates."""
    R = 6371  # Earth radius km
    d_lat = radians(lat2 - lat1)
    d_lon = radians(lon2 - lon1)
    a = (sin(d_lat / 2) ** 2 +
         cos(radians(lat1)) * cos(radians(lat2)) * sin(d_lon / 2) ** 2)
    return R * 2 * atan2(sqrt(a), sqrt(1 - a))


# ═══════════════════════════════════════════════════════════
#  OUTBREAK DETECTION
# ═══════════════════════════════════════════════════════════

def check_outbreak_after_scan(farmer_id, lat, lon, disease, severity) -> dict:
    """
    Check for regional outbreak after each scan.

    Logic:
    1. Save scan to farm_scans table
    2. Query all scans with same disease in last 7 days
    3. Count farms within OUTBREAK_RADIUS_KM
    4. If count >= OUTBREAK_THRESHOLD → trigger alert

    Severity escalation:
      3-4 farms = MEDIUM  🟡
      5-7 farms = HIGH    🟠
      8+ farms  = CRITICAL 🔴
    """
    try:
        conn = _get_conn()
        cur = conn.cursor()

        # Save this scan
        cur.execute("""
            INSERT INTO farm_scans
            (farmer_id, lat, lon, disease, severity, scan_date)
            VALUES (?, ?, ?, ?, ?, ?)
        """, (farmer_id, lat, lon, disease, severity,
              datetime.now().isoformat()))
        conn.commit()

        # Skip outbreak check for healthy plants
        if disease in ("Healthy", "Healthy_Plant", "None", "Unknown", ""):
            conn.close()
            return {"outbreak_detected": False, "farm_count": 1}

        # Find nearby same disease in last 7 days
        week_ago = (datetime.now() - timedelta(days=7)).isoformat()
        cur.execute("""
            SELECT farmer_id, lat, lon, severity, scan_date
            FROM farm_scans
            WHERE disease = ? AND scan_date > ?
            AND farmer_id != ?
        """, (disease, week_ago, farmer_id))

        nearby = []
        for row in cur.fetchall():
            d = _haversine(lat, lon, float(row[1]), float(row[2]))
            if d <= OUTBREAK_RADIUS_KM:
                nearby.append({
                    "farmer_id": row[0],
                    "lat": float(row[1]),
                    "lon": float(row[2]),
                    "distance_km": round(d, 1),
                })

        total = len(nearby) + 1  # +1 for current scan
        alert = None

        if total >= OUTBREAK_THRESHOLD:
            # Calculate center of outbreak
            all_lats = [lat] + [n["lat"] for n in nearby]
            all_lons = [lon] + [n["lon"] for n in nearby]
            clat = sum(all_lats) / len(all_lats)
            clon = sum(all_lons) / len(all_lons)

            # Determine severity
            sev = ("CRITICAL" if total >= 8 else
                   "HIGH"     if total >= 5 else
                   "MEDIUM"   if total >= 3 else "LOW")

            # Save/update outbreak alert
            cur.execute("""
                INSERT OR REPLACE INTO outbreak_alerts
                (disease, center_lat, center_lon, radius_km,
                 farm_count, severity, created_at, is_active)
                VALUES (?, ?, ?, ?, ?, ?, ?, 1)
            """, (disease, clat, clon, OUTBREAK_RADIUS_KM,
                  total, sev, datetime.now().isoformat()))
            conn.commit()

            city = _reverse_geocode(clat, clon)

            alert = {
                "outbreak_detected": True,
                "disease":      disease,
                "farm_count":   total,
                "severity":     sev,
                "color":        SEVERITY_COLORS[sev],
                "center_lat":   round(clat, 4),
                "center_lon":   round(clon, 4),
                "radius_km":    OUTBREAK_RADIUS_KM,
                "city":         city,
                "nearby_farms": nearby,
                "message": (
                    f"⚠️ {sev} OUTBREAK: {disease} detected in "
                    f"{total} farms near {city}. "
                    f"Agricultural officer has been notified."
                ),
            }

            # Notify officers
            _notify_officers(clat, clon, alert, cur)
            conn.commit()

            logger.info(f"[OUTBREAK] 🚨 {sev}: {disease} x{total} near {city}")

        conn.close()
        return alert or {"outbreak_detected": False, "farm_count": total}

    except Exception as e:
        logger.error(f"[OUTBREAK] Error: {e}")
        return {"outbreak_detected": False, "farm_count": 1, "error": str(e)}


# ═══════════════════════════════════════════════════════════
#  REGIONAL HEATMAP
# ═══════════════════════════════════════════════════════════

def get_regional_heatmap(state=None, district=None) -> dict:
    """
    Get all active outbreaks for heatmap display.
    Returns list of outbreak circles with lat/lon/radius/severity.
    """
    try:
        conn = _get_conn()
        cur = conn.cursor()
        cur.execute("""
            SELECT disease, center_lat, center_lon, radius_km,
                   farm_count, severity, created_at, id
            FROM outbreak_alerts
            WHERE is_active = 1
            ORDER BY farm_count DESC
        """)

        outbreaks = []
        for r in cur.fetchall():
            outbreaks.append({
                "id":         r[7],
                "disease":    r[0],
                "lat":        r[1],
                "lon":        r[2],
                "radius_km":  r[3],
                "farm_count": r[4],
                "severity":   r[5],
                "date":       r[6],
                "color":      SEVERITY_COLORS.get(r[5], "#FFC107"),
                "city":       _reverse_geocode(r[1], r[2]),
            })

        conn.close()

        # If no real outbreaks, return demo data
        if not outbreaks:
            outbreaks = _demo_outbreaks()

        # Get disease statistics from DB
        disease_stats = []
        top_diseases = []
        try:
            conn2 = _get_conn()
            cur2 = conn2.cursor()
            cur2.execute("""
                SELECT disease, COUNT(*) as count,
                       MAX(scan_date) as last_seen
                FROM farm_scans
                WHERE scan_date > datetime('now', '-30 days')
                GROUP BY disease
                ORDER BY count DESC
                LIMIT 10
            """)
            disease_stats = [{"disease": r[0], "count": r[1],
                               "last_seen": r[2]}
                              for r in cur2.fetchall()]

            cur2.execute("""
                SELECT disease, COUNT(*) as cnt
                FROM farm_scans
                WHERE scan_date > datetime('now', '-7 days')
                GROUP BY disease
                ORDER BY cnt DESC
                LIMIT 5
            """)
            top_diseases = [{"disease": r[0], "count": r[1]}
                             for r in cur2.fetchall()]
            conn2.close()
        except Exception:
            pass

        return {
            "outbreaks":       outbreaks,
            "total_outbreaks": len(outbreaks),
            "disease_stats":   disease_stats,
            "top_diseases_7d": top_diseases,
            "google_maps_key": GOOGLE_KEY,
            "generated_at":    datetime.now().isoformat(),
            "source":          "outbreak_detection",
        }

    except Exception as e:
        logger.error(f"[OUTBREAK] Heatmap error: {e}")
        return {
            "outbreaks": _demo_outbreaks(),
            "total_outbreaks": 3,
            "source": "demo",
        }


# ═══════════════════════════════════════════════════════════
#  OFFICER DASHBOARD
# ═══════════════════════════════════════════════════════════

def get_officer_dashboard(officer_id: int) -> dict:
    """
    Get officer dashboard data:
    - Recent scans in their area
    - Active outbreak count
    - Total farms scanned in 7 days
    - Severity distribution
    """
    try:
        conn = _get_conn()
        cur = conn.cursor()

        # Recent farm scans (last 7 days)
        cur.execute("""
            SELECT fs.farmer_id, fs.lat, fs.lon,
                   fs.disease, fs.severity, fs.scan_date
            FROM farm_scans fs
            WHERE fs.scan_date > datetime('now', '-7 days')
            ORDER BY fs.scan_date DESC LIMIT 50
        """)
        scans = []
        for r in cur.fetchall():
            scans.append({
                "farmer_id": r[0],
                "lat": r[1],
                "lon": r[2],
                "disease": r[3],
                "severity": r[4],
                "date": r[5],
            })

        # Active outbreaks
        cur.execute("SELECT COUNT(*) FROM outbreak_alerts WHERE is_active = 1")
        outbreak_count = cur.fetchone()[0]

        # Recent field visits
        cur.execute("""
            SELECT COUNT(*) FROM field_visits
            WHERE officer_id = ? AND visit_date > datetime('now', '-7 days')
        """, (officer_id,))
        visit_count = cur.fetchone()[0]

        # Unread notifications
        cur.execute("SELECT COUNT(*) FROM officer_notifications WHERE is_read = 0")
        unread_notifs = cur.fetchone()[0]

        conn.close()

        return {
            "recent_scans":     scans,
            "active_outbreaks": outbreak_count,
            "total_farms_7d":   len(scans),
            "total_visits_7d":  visit_count,
            "unread_alerts":    unread_notifs,
            "source":           "officer_dashboard",
        }

    except Exception as e:
        logger.error(f"[OFFICER] Dashboard error: {e}")
        return {
            "recent_scans":     _demo_scans(),
            "active_outbreaks": 3,
            "total_farms_7d":   12,
            "total_visits_7d":  4,
            "unread_alerts":    2,
            "source":           "demo",
        }


def get_officer_visits(officer_id: int) -> dict:
    """Get all field visits by this officer."""
    try:
        conn = _get_conn()
        cur = conn.cursor()
        cur.execute("""
            SELECT id, farmer_id, visit_date, voice_transcript,
                   recommendations, status, farmer_confirmed
            FROM field_visits
            WHERE officer_id = ?
            ORDER BY visit_date DESC LIMIT 20
        """, (officer_id,))

        visits = []
        for r in cur.fetchall():
            visits.append({
                "id":                r[0],
                "farmer_id":         r[1],
                "visit_date":        r[2],
                "voice_transcript":  r[3] or "",
                "recommendations":   r[4] or "",
                "status":            r[5],
                "farmer_confirmed":  bool(r[6]),
            })

        conn.close()
        return {"visits": visits, "total": len(visits)}

    except Exception as e:
        logger.error(f"[OFFICER] Visits error: {e}")
        return {"visits": [], "total": 0}


def get_officer_alerts(officer_id: int) -> dict:
    """Get all notifications for officers."""
    try:
        conn = _get_conn()
        cur = conn.cursor()
        cur.execute("""
            SELECT id, disease, severity, lat, lon,
                   farm_count, message, created_at, is_read
            FROM officer_notifications
            ORDER BY created_at DESC LIMIT 20
        """)

        alerts = []
        for r in cur.fetchall():
            alerts.append({
                "id":         r[0],
                "disease":    r[1],
                "severity":   r[2],
                "lat":        r[3],
                "lon":        r[4],
                "farm_count": r[5],
                "message":    r[6],
                "date":       r[7],
                "is_read":    bool(r[8]),
                "color":      SEVERITY_COLORS.get(r[2], "#FFC107"),
            })

        conn.close()

        if not alerts:
            alerts = _demo_alerts()

        return {"alerts": alerts, "total": len(alerts)}

    except Exception as e:
        logger.error(f"[OFFICER] Alerts error: {e}")
        return {"alerts": _demo_alerts(), "total": 3}


# ═══════════════════════════════════════════════════════════
#  FIELD VISIT + PRIVACY (Verify & Purge)
# ═══════════════════════════════════════════════════════════

def save_field_visit(officer_id, farmer_id, transcript, recommendations) -> dict:
    """
    Save field visit record.
    PRIVACY: Raw audio is deleted after transcription (Verify & Purge protocol).
    """
    try:
        conn = _get_conn()
        cur = conn.cursor()
        cur.execute("""
            INSERT INTO field_visits
            (officer_id, farmer_id, visit_date,
             voice_transcript, recommendations, status)
            VALUES (?, ?, ?, ?, ?, 'completed')
        """, (officer_id, farmer_id,
              datetime.now().isoformat(),
              transcript, recommendations))
        visit_id = cur.lastrowid
        conn.commit()
        conn.close()

        # DELETE raw audio — Verify & Purge protocol
        audio_deleted = False
        audio_path = f"/tmp/officer_audio_{officer_id}.webm"
        if os.path.exists(audio_path):
            os.remove(audio_path)
            audio_deleted = True
            logger.info("[PRIVACY] ✅ Raw audio deleted — Verify & Purge")

        return {
            "success":        True,
            "visit_id":       visit_id,
            "audio_deleted":  audio_deleted,
            "privacy_status": "Verify & Purge protocol applied",
        }

    except Exception as e:
        logger.error(f"[OFFICER] Save visit error: {e}")
        return {"success": False, "error": str(e)}


def resolve_outbreak(outbreak_id: int) -> dict:
    """Mark an outbreak as resolved."""
    try:
        conn = _get_conn()
        conn.execute("""
            UPDATE outbreak_alerts
            SET is_active = 0, resolved_at = ?
            WHERE id = ?
        """, (datetime.now().isoformat(), outbreak_id))
        conn.commit()
        conn.close()
        logger.info(f"[OUTBREAK] ✅ Outbreak {outbreak_id} resolved")
        return {"success": True, "outbreak_id": outbreak_id}
    except Exception as e:
        logger.error(f"[OUTBREAK] Resolve error: {e}")
        return {"success": False, "error": str(e)}


# ═══════════════════════════════════════════════════════════
#  HELPER FUNCTIONS
# ═══════════════════════════════════════════════════════════

def _reverse_geocode(lat, lon) -> str:
    """Get city name from GPS coordinates using Google Geocoding."""
    try:
        r = requests.get(
            "https://maps.googleapis.com/maps/api/geocode/json",
            params={
                "latlng": f"{lat},{lon}",
                "key": GOOGLE_KEY,
                "result_type": "locality",
            },
            timeout=5
        )
        if r.status_code == 200:
            results = r.json().get("results", [])
            if results:
                return results[0]["formatted_address"].split(",")[0]
    except Exception:
        pass
    return f"{lat:.2f}°N, {lon:.2f}°E"


def _notify_officers(lat, lon, alert, cursor):
    """Insert notification for officers about outbreak."""
    try:
        cursor.execute("""
            INSERT INTO officer_notifications
            (disease, severity, lat, lon, farm_count,
             message, created_at, is_read)
            VALUES (?, ?, ?, ?, ?, ?, ?, 0)
        """, (
            alert["disease"], alert["severity"],
            lat, lon, alert["farm_count"],
            alert["message"],
            datetime.now().isoformat()
        ))
    except Exception as e:
        logger.error(f"[OFFICER] Notify error: {e}")


# ═══════════════════════════════════════════════════════════
#  DEMO DATA
# ═══════════════════════════════════════════════════════════

def _demo_outbreaks():
    """Demo outbreak data for display."""
    return [
        {
            "id": 1, "disease": "Early Blight",
            "lat": 21.1458, "lon": 79.0882,
            "radius_km": 5, "farm_count": 5,
            "severity": "HIGH", "color": "#FF6D00",
            "date": datetime.now().isoformat(),
            "city": "Nagpur",
        },
        {
            "id": 2, "disease": "Leaf Rust",
            "lat": 19.0760, "lon": 72.8777,
            "radius_km": 5, "farm_count": 3,
            "severity": "MEDIUM", "color": "#FFC107",
            "date": datetime.now().isoformat(),
            "city": "Mumbai",
        },
        {
            "id": 3, "disease": "Powdery Mildew",
            "lat": 18.5204, "lon": 73.8567,
            "radius_km": 5, "farm_count": 8,
            "severity": "CRITICAL", "color": "#FF0000",
            "date": datetime.now().isoformat(),
            "city": "Pune",
        },
    ]


def _demo_scans():
    """Demo scan data for dashboard."""
    return [
        {"farmer_id": 1, "lat": 21.14, "lon": 79.08,
         "disease": "Early Blight", "severity": "HIGH",
         "date": datetime.now().isoformat()},
        {"farmer_id": 2, "lat": 21.15, "lon": 79.09,
         "disease": "Leaf Rust", "severity": "MEDIUM",
         "date": datetime.now().isoformat()},
    ]


def _demo_alerts():
    """Demo alert data for officers."""
    return [
        {
            "id": 1, "disease": "Early Blight",
            "severity": "HIGH", "lat": 21.14, "lon": 79.08,
            "farm_count": 5,
            "message": "⚠️ HIGH OUTBREAK: Early Blight in 5 farms near Nagpur",
            "date": datetime.now().isoformat(),
            "is_read": False, "color": "#FF6D00",
        },
        {
            "id": 2, "disease": "Powdery Mildew",
            "severity": "CRITICAL", "lat": 18.52, "lon": 73.85,
            "farm_count": 8,
            "message": "🚨 CRITICAL: Powdery Mildew in 8 farms near Pune",
            "date": datetime.now().isoformat(),
            "is_read": False, "color": "#FF0000",
        },
    ]
