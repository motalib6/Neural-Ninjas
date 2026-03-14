"""
notification_service.py — Smart Weather Notifications (APScheduler)
AgriScan AI | HYPERSPACE INNOVATION HACKATHON 2026
═══════════════════════════════════════════════════
Background scheduler that automatically checks weather conditions
and farm scan data every 30 minutes and generates intelligent
Hindi alerts for farmers.

Uses:
  1. APScheduler (BackgroundScheduler) for recurring jobs
  2. OpenWeatherMap API for real-time weather
  3. SQLite database for farmer data and alert storage
"""

import os
import json
import sqlite3
import logging
import requests
from datetime import datetime, timedelta
from pathlib import Path

logger = logging.getLogger("AgriScan.Notifications")

# Try APScheduler import — graceful fallback if not installed
try:
    from apscheduler.schedulers.background import BackgroundScheduler
    HAS_SCHEDULER = True
except ImportError:
    HAS_SCHEDULER = False
    logger.warning("[NOTIF] APScheduler not installed. pip install apscheduler")

# ── Notification type constants ──────────────────────────────────────────────
TYPES = {
    "RAIN":    "weather_rain",     # baarish alert
    "HEAT":    "weather_heat",     # garmi alert
    "COLD":    "weather_cold",     # thandi/frost alert
    "WIND":    "weather_wind",     # aandhi alert
    "HUMID":   "weather_humid",    # zyada nami alert
    "N_LOW":   "npk_nitrogen",    # nitrogen kam hai
    "P_LOW":   "npk_phosphorus",  # phosphorus kam hai
    "K_LOW":   "npk_potassium",   # potassium kam hai
    "DISEASE": "disease_risk",    # bimari ka khatra
    "YIELD":   "yield_risk",      # paidawar girega
    "MORNING": "daily_morning",   # subah ka update
    "WEEKLY":  "weekly_summary",  # hafte ka summary
}


class NotificationService:
    """
    Background notification engine.
    Checks weather + farm data every 30 min → generates Hindi alerts.
    """

    def __init__(self, weather_api_key: str, db_path: str = None):
        """
        Initialize the notification service.
        weather_api_key: OpenWeatherMap free API key
        db_path: path to SQLite database file
        """
        self.api_key = weather_api_key
        # Default to the agriscan_v2.db in backend/
        if db_path is None:
            db_path = str(Path(__file__).parent.parent / "agriscan_v2.db")
        self.db_path = db_path
        self.scheduler = None
        self._running = False

    def start(self):
        """
        Start the background scheduler.
        Jobs:
        1. Every 30 min: check all farmers and generate alerts
        2. Every morning at 7 AM IST: daily weather update
        3. Every Sunday 8 AM IST: weekly farm summary
        """
        if not HAS_SCHEDULER:
            logger.warning("[NOTIF] Cannot start — APScheduler not installed")
            return

        if self._running:
            logger.info("[NOTIF] Already running, skip start")
            return

        try:
            self.scheduler = BackgroundScheduler(timezone="Asia/Kolkata")

            # Job 1: Main alert check (every 30 min)
            self.scheduler.add_job(
                func=self._run_alert_cycle,
                trigger='interval',
                minutes=30,
                id='alert_cycle',
                replace_existing=True,
                max_instances=1
            )

            # Job 2: Morning update (7 AM IST daily)
            self.scheduler.add_job(
                func=self._send_morning_update,
                trigger='cron',
                hour=7, minute=0,
                id='morning_update',
                replace_existing=True
            )

            # Job 3: Weekly summary (Sunday 8 AM IST)
            self.scheduler.add_job(
                func=self._send_weekly_summary,
                trigger='cron',
                day_of_week='sun',
                hour=8, minute=0,
                id='weekly_summary',
                replace_existing=True
            )

            self.scheduler.start()
            self._running = True
            logger.info("[NOTIF] ✅ Scheduler started")
            logger.info("[NOTIF]    • Alert check: every 30 minutes")
            logger.info("[NOTIF]    • Morning update: 7:00 AM IST daily")
            logger.info("[NOTIF]    • Weekly summary: Sunday 8:00 AM IST")
        except Exception as e:
            logger.error(f"[NOTIF] Scheduler start failed: {e}")

    def stop(self):
        """Stop scheduler when Flask app shuts down."""
        if self._running and self.scheduler:
            self.scheduler.shutdown(wait=False)
            self._running = False
            logger.info("[NOTIF] Scheduler stopped")

    # ── MAIN JOB — runs every 30 minutes ─────────────────────────────────────

    def _run_alert_cycle(self):
        """
        Check all farmers → fetch weather → apply rules → save alerts.
        """
        logger.info(f"\n[NOTIF] ⏰ Alert cycle starting at {datetime.now().strftime('%H:%M:%S')}")
        total_alerts = 0

        try:
            farmers = self._get_farmers_from_db()
            logger.info(f"[NOTIF] Checking {len(farmers)} farmers...")

            for farmer in farmers:
                try:
                    # Get real weather for this farmer's location
                    weather = self._fetch_weather(
                        lat=farmer.get('lat', 20.5937),
                        lon=farmer.get('lon', 78.9629)
                    )

                    # Get their latest scan from database
                    last_scan = self._get_last_scan(farmer['id'])

                    # Check all rules and get list of alerts
                    alerts = self._check_all_conditions(farmer, weather, last_scan)

                    # Save each alert to database
                    for alert in alerts:
                        self._save_alert(farmer['id'], alert)
                        total_alerts += 1

                    if alerts:
                        logger.info(f"[NOTIF] {farmer.get('name', '?')}: {len(alerts)} alerts sent")

                except Exception as e:
                    logger.error(f"[NOTIF] ❌ Error for farmer {farmer.get('name', '?')}: {e}")
                    continue

        except Exception as e:
            logger.error(f"[NOTIF] ❌ Cycle failed: {e}")

        logger.info(f"[NOTIF] ✅ Cycle complete. Total alerts: {total_alerts}\n")

    # ── RULE ENGINE — deterministic, no AI needed ────────────────────────────

    def _check_all_conditions(self, farmer, weather, last_scan) -> list:
        """
        Apply all deterministic rules. Returns list of alert dicts.
        Each alert: {type, priority, title, message, action}
        """
        alerts = []
        crop = farmer.get('crop_type', farmer.get('crop', 'Fasal'))
        name = farmer.get('name', 'Kisan')
        temp = weather.get('temp_c', 25)
        humidity = weather.get('humidity_pct', 60)
        raining = weather.get('is_raining', False)
        wind = weather.get('wind_kmh', 0)
        city = weather.get('city', 'aapke ilake')

        # ── RULE 1: Heavy rain + high humidity → potassium leaching ──
        if raining and humidity > 80:
            alerts.append({
                "type": TYPES["RAIN"],
                "priority": "high",
                "title": "🌧️ Baarish Alert — Potassium Khatra",
                "message": (
                    f"{name} ji, {city} mein abhi baarish ho rahi hai "
                    f"aur nami {humidity}% hai. Zyada baarish se Potassium "
                    f"zameen se baah jaata hai. Yeh aapki {crop} fasal ke "
                    f"liye nuksan deh hai."
                ),
                "action": (
                    "Baarish band hone ke baad MOP (Muriate of Potash) "
                    "@ 10 kg/acre daalein. "
                    "Khet mein extra paani nikalne ka intezam karein."
                )
            })

        # ── RULE 2: Severe heat → urgent irrigation ──
        if temp > 38:
            alerts.append({
                "type": TYPES["HEAT"],
                "priority": "urgent",
                "title": "🔴 URGENT: Bahut Zyada Garmi — Fasal Khatra Mein!",
                "message": (
                    f"KHATARNAK STHITI: {city} mein temperature "
                    f"{temp}°C hai jo {crop} fasal ke liye bahut zyada hai. "
                    f"Abhi kuch nahi kiya toh aaj hi badi nuksan ho sakti hai."
                ),
                "action": (
                    "AABHI: Kal subah 5-7 baje ke beech sinchai zaroor karein. "
                    "Dopahar 12-4 baje khet mein kaam bilkul mat karein. "
                    "Mumkin ho toh shade net lagaein."
                )
            })
        elif temp > 35:
            alerts.append({
                "type": TYPES["HEAT"],
                "priority": "high",
                "title": "🌡️ Garmi Alert — Sinchai Zaroori",
                "message": (
                    f"{name} ji, {city} mein aaj temperature {temp}°C hai. "
                    f"Yeh {crop} fasal ke liye stress ka karan ban sakta hai. "
                    f"Paidawar {round((temp-35)*3)}% kam ho sakti hai agar "
                    f"dhyan nahi diya."
                ),
                "action": (
                    "Kal subah 8 baje se pehle sinchai karein. "
                    "Shaam ko bhi halki sinchai faydemand rahegi."
                )
            })

        # ── RULE 3: Frost risk → protect crops ──
        if temp < 8:
            alerts.append({
                "type": TYPES["COLD"],
                "priority": "urgent",
                "title": "❄️ URGENT: Pala Padne Ka Khatra!",
                "message": (
                    f"{name} ji, {city} mein temperature {temp}°C tak gir gaya hai. "
                    f"Raat ko pala pad sakta hai jo {crop} fasal ko "
                    f"poori tarah barbaad kar sakta hai."
                ),
                "action": (
                    "Shaam ko khet mein halka paani de dein — nami pala se bachati hai. "
                    "Agar ho sake toh fasal par kapda ya plastic sheet daal dein. "
                    "Dhuan jalaane ka purana nuskha bhi kaam karta hai."
                )
            })

        # ── RULE 4: Very high humidity without rain → fungal risk ──
        if humidity > 88 and not raining:
            alerts.append({
                "type": TYPES["HUMID"],
                "priority": "medium",
                "title": "💧 Zyada Nami — Fungal Bimari Ka Khatra",
                "message": (
                    f"{city} mein nami {humidity}% hai bina baarish ke. "
                    f"Aise mausam mein {crop} mein fungal bimari bahut tezi "
                    f"se failti hai, khas kar raat ko."
                ),
                "action": (
                    "Agle 2 din mein preventive fungicide spray karein: "
                    "Mancozeb 75% WP @ 2g/litre paani mein milakaar. "
                    "Khet mein hawaa ke liye pathon ke beech gap rakhein."
                )
            })

        # ── RULE 5: High wind → crop lodging ──
        if wind > 40:
            alerts.append({
                "type": TYPES["WIND"],
                "priority": "high" if wind > 50 else "medium",
                "title": "💨 Tez Hawa Alert — Fasal Girne Ka Khatra",
                "message": (
                    f"{city} mein {wind} km/h ki tez hawa chal rahi hai. "
                    f"Lambi {crop} fasal ke girne (lodging) ka khatra hai "
                    f"jo kaafi nuksan kar sakta hai."
                ),
                "action": (
                    "Agar fasal lambi hai toh bamboo se sahara dein. "
                    "Khet mein koi kaam karna ho toh hawa kam hone ka intezar karein."
                )
            })

        # ── RULE 6: NPK from last scan ──
        if last_scan:
            try:
                n_status = last_scan.get('n_status', 'Optimal')
                p_status = last_scan.get('p_status', 'Optimal')
                k_status = last_scan.get('k_status', 'Optimal')

                days_since_scan = self._days_since(last_scan.get('created_at'))

                # Only remind if scan was recent (within 7 days)
                if days_since_scan <= 7:
                    if n_status in ('Critical Low', 'DEFICIENT'):
                        alerts.append({
                            "type": TYPES["N_LOW"],
                            "priority": "urgent",
                            "title": "🔴 URGENT: Nitrogen Bahut Kam! Aaj Hi Khaad Daalein",
                            "message": (
                                f"{name} ji, aapke {days_since_scan} din pehle "
                                f"ke scan mein {crop} mein Nitrogen bahut kam "
                                f"(Critical Low) paya gaya tha. Abhi tak nahi "
                                f"diya toh paidawar 30% tak kam ho sakti hai."
                            ),
                            "action": (
                                "AABHI Urea (46% N) @ 30 kg/acre daalein. "
                                "Jaldi asar ke liye 2% Urea solution pattiyon par spray karein."
                            )
                        })
                    elif n_status == 'Low':
                        alerts.append({
                            "type": TYPES["N_LOW"],
                            "priority": "high",
                            "title": "🟡 Nitrogen Kam Hai — 3 Din Mein Daalein",
                            "message": (
                                f"Aapke {crop} scan mein Nitrogen Low aaya tha. "
                                f"Pattiyaan peeli pad rahi hain. "
                                f"Jaldi action lein warna asar hoga."
                            ),
                            "action": "Urea (46% N) @ 15 kg/acre — agli 3 din mein zaroor daalein."
                        })

                    if p_status in ('Low', 'DEFICIENT', 'Critical Low'):
                        alerts.append({
                            "type": TYPES["P_LOW"],
                            "priority": "medium",
                            "title": "🟠 Phosphorus Kam Hai",
                            "message": (
                                f"Scan mein {crop} ka Phosphorus {p_status} aaya tha. "
                                f"Iska seedha asar jadon ki mazbooti aur "
                                f"phal/bij banane par padta hai."
                            ),
                            "action": "DAP (18-46-0) @ 25 kg/acre ya SSP @ 50 kg/acre — agli 5 din mein daalein."
                        })

                    if k_status in ('Low', 'DEFICIENT', 'Critical Low'):
                        alerts.append({
                            "type": TYPES["K_LOW"],
                            "priority": "medium",
                            "title": "🟡 Potassium Kam Hai",
                            "message": (
                                f"Scan mein {crop} ka Potassium {k_status} mila. "
                                f"Potassium fasal ki immunity aur paani rokne ki "
                                f"kshamta ke liye zaroori hai."
                            ),
                            "action": "MOP (0-0-60) @ 10 kg/acre — agli 5 din mein daalein."
                        })

                # Disease from last scan
                disease = last_scan.get('disease', 'Healthy')
                confidence = last_scan.get('disease_confidence', 0)
                if disease not in ('Healthy', 'None', 'Unknown', 'Healthy_Plant', '') and confidence > 70:
                    alerts.append({
                        "type": TYPES["DISEASE"],
                        "priority": "high",
                        "title": f"🐛 Bimari Alert: {disease}",
                        "message": (
                            f"{name} ji, aapke {crop} mein {disease} bimari detect hui thi "
                            f"({confidence}% confidence). Agar ilaj nahi kiya toh "
                            f"puri fasal kharab ho sakti hai."
                        ),
                        "action": (
                            f"Affected pattiyaan turant tod dein. "
                            f"Fungicide / insecticide spray karein. "
                            f"AgriScan app mein detail treatment dekhein."
                        )
                    })

            except Exception as e:
                logger.error(f"[NOTIF] NPK/Disease check error: {e}")

        return alerts

    # ── Morning & Weekly updates ─────────────────────────────────────────────

    def _send_morning_update(self):
        """Daily 7 AM: send weather summary to all farmers."""
        logger.info(f"[NOTIF] 🌅 Sending morning updates at {datetime.now()}")
        try:
            farmers = self._get_farmers_from_db()
            for farmer in farmers:
                try:
                    weather = self._fetch_weather(
                        farmer.get('lat', 20.5937),
                        farmer.get('lon', 78.9629)
                    )
                    self._save_alert(farmer['id'], {
                        "type": TYPES["MORNING"],
                        "priority": "low",
                        "title": f"🌅 Subah Ka Farm Update — {datetime.now().strftime('%d %b')}",
                        "message": (
                            f"Namaste {farmer.get('name', 'Kisan')} ji! "
                            f"Aaj {weather.get('city', 'aapke ilake')} mein "
                            f"temperature {weather.get('temp_c', 25)}°C rahega. "
                            f"Mausam: {weather.get('condition', 'theek')}. "
                            f"Aapki {farmer.get('crop_type', 'fasal')} ki dekhbhaal karte rahein! 🌾"
                        ),
                        "action": "Kheton ka mausamana daura zaroor karein."
                    })
                except Exception as e:
                    logger.error(f"[NOTIF] Morning update error for {farmer.get('name')}: {e}")
        except Exception as e:
            logger.error(f"[NOTIF] Morning update error: {e}")

    def _send_weekly_summary(self):
        """Sunday 8 AM: weekly farm summary."""
        logger.info(f"[NOTIF] 📊 Sending weekly summaries at {datetime.now()}")
        try:
            farmers = self._get_farmers_from_db()
            for farmer in farmers:
                try:
                    scan_count = self._get_scan_count_this_week(farmer['id'])
                    self._save_alert(farmer['id'], {
                        "type": TYPES["WEEKLY"],
                        "priority": "low",
                        "title": "📊 Hafte Ka Farm Summary",
                        "message": (
                            f"{farmer.get('name', 'Kisan')} ji, is hafte aapne {scan_count} "
                            f"baar {farmer.get('crop_type', 'fasal')} ka scan kiya. "
                            f"Regular monitoring se paidawar 15-20% tak badh sakti hai. "
                            f"Agli week bhi dhyan rakhein! 💪"
                        ),
                        "action": "Agla scan 7 din baad karein."
                    })
                except Exception as e:
                    logger.error(f"[NOTIF] Weekly error for {farmer.get('name')}: {e}")
        except Exception as e:
            logger.error(f"[NOTIF] Weekly summary error: {e}")

    # ── Weather Fetch ────────────────────────────────────────────────────────

    def _fetch_weather(self, lat, lon) -> dict:
        """Fetch current weather from OpenWeatherMap."""
        try:
            resp = requests.get(
                "https://api.openweathermap.org/data/2.5/weather",
                params={"lat": lat, "lon": lon,
                        "appid": self.api_key, "units": "metric"},
                timeout=5
            )
            data = resp.json()
            return {
                "temp_c":       round(data["main"]["temp"], 1),
                "humidity_pct": data["main"]["humidity"],
                "is_raining":   "rain" in data,
                "wind_kmh":     round(data["wind"].get("speed", 0) * 3.6, 1),
                "condition":    data["weather"][0]["description"],
                "city":         data.get("name", "Unknown")
            }
        except Exception:
            return {"temp_c": 25, "humidity_pct": 60,
                    "is_raining": False, "wind_kmh": 10,
                    "condition": "Unknown", "city": "Unknown"}

    # ── Database Helpers ─────────────────────────────────────────────────────

    def _get_farmers_from_db(self) -> list:
        """Get all farmers (max 50 per cycle)."""
        try:
            conn = sqlite3.connect(self.db_path)
            conn.row_factory = sqlite3.Row
            rows = conn.execute(
                "SELECT id, name, crop_type, lat, lon FROM farmers LIMIT 50"
            ).fetchall()
            conn.close()
            return [dict(r) for r in rows]
        except Exception as e:
            logger.error(f"[NOTIF] DB farmer fetch error: {e}")
            return []

    def _get_last_scan(self, farmer_id) -> dict:
        """Get the most recent scan for a farmer."""
        try:
            conn = sqlite3.connect(self.db_path)
            conn.row_factory = sqlite3.Row
            row = conn.execute(
                "SELECT * FROM scans WHERE farmer_id=? ORDER BY created_at DESC LIMIT 1",
                (farmer_id,)
            ).fetchone()
            conn.close()
            return dict(row) if row else None
        except Exception as e:
            logger.error(f"[NOTIF] DB scan fetch error: {e}")
            return None

    def _save_alert(self, farmer_id, alert: dict):
        """Save one alert to notifications table."""
        try:
            conn = sqlite3.connect(self.db_path)
            conn.execute("""
                INSERT INTO notifications (farmer_id, notif_type, priority, title, message, action)
                VALUES (?, ?, ?, ?, ?, ?)
            """, (farmer_id, alert["type"], alert["priority"],
                  alert["title"], alert["message"], alert.get("action", "")))
            conn.commit()
            conn.close()
        except Exception as e:
            logger.error(f"[NOTIF] DB save alert error: {e}")

    def _days_since(self, timestamp_str) -> int:
        """How many days since a given timestamp string."""
        try:
            dt = datetime.fromisoformat(str(timestamp_str))
            return (datetime.now() - dt).days
        except Exception:
            return 999

    def _get_scan_count_this_week(self, farmer_id) -> int:
        """Count scans in the last 7 days."""
        try:
            conn = sqlite3.connect(self.db_path)
            week_ago = (datetime.now() - timedelta(days=7)).isoformat()
            count = conn.execute(
                "SELECT COUNT(*) FROM scans WHERE farmer_id=? AND created_at > ?",
                (farmer_id, week_ago)
            ).fetchone()[0]
            conn.close()
            return count
        except Exception:
            return 0

    def trigger_now(self):
        """Manually trigger one alert cycle. For testing."""
        logger.info("[NOTIF] Manual trigger requested")
        self._run_alert_cycle()


# ── Also keep the old NotificationEngine for backwards compatibility ─────────

class NotificationEngine:
    """Legacy in-memory notification engine (kept for backward compat)."""

    def generate_weather_notification(self, farmer_name, crop, weather_data):
        rain_prob = weather_data.get("rain_probability", 0)
        is_raining = weather_data.get("is_raining", False)
        temp_c = weather_data.get("temp_c", 25)
        humidity = weather_data.get("humidity_pct", 50)
        import uuid, datetime as dt

        if rain_prob > 70 or is_raining:
            notif = {"type": "weather", "priority": "high", "title": "Baarish Alert ☔",
                     "message": f"{farmer_name}ji, kal tez baarish ho sakti hai."}
        elif temp_c > 38:
            notif = {"type": "weather", "priority": "high", "title": "Garmi Alert 🌡️",
                     "message": f"Temperature {temp_c}°C hai. Subah sinchai karein."}
        elif humidity > 85:
            notif = {"type": "disease", "priority": "medium", "title": "Fungal Risk ⚠️",
                     "message": "Zyada nami se fungal infection ka khatra hai."}
        else:
            notif = {"type": "general", "priority": "low", "title": "Daily Update 🌾",
                     "message": f"Aaj ka mausam {crop} ke liye anukul hai."}
        notif["id"] = str(uuid.uuid4())
        notif["created_at"] = dt.datetime.now().isoformat()
        return notif

    def generate_disease_alert(self, farmer_name, crop, disease, confidence):
        import uuid, datetime as dt
        notif = {"id": str(uuid.uuid4()), "type": "disease",
                 "title": f"Crop Alert: {crop} 🚨",
                 "message": f"{disease} detect hua hai ({confidence}%).",
                 "created_at": dt.datetime.now().isoformat()}
        notif["priority"] = "high" if confidence > 70 else ("medium" if confidence >= 40 else "low")
        return notif

    def save_and_get_notifications(self, farmer_name, notifications):
        return len(notifications)

    def get_notifications_for_user(self, farmer_name, user_history=None):
        return []


# ── Global instance ──────────────────────────────────────────────────────────
_service_instance = None


def init_notification_service(api_key: str, db_path: str = None):
    """Initialize and start. Call ONCE in app.py at startup."""
    global _service_instance
    _service_instance = NotificationService(api_key, db_path)
    _service_instance.start()
    return _service_instance


def get_notification_service():
    """Get the running instance from anywhere."""
    return _service_instance
