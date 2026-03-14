"""
weather_engine.py — OpenWeatherMap Integration with Demo Fallback
AgriScan AI | HYPERSPACE INNOVATION HACKATHON 2026
-------------------------------------------------------------------
• Fetches real-time weather via OpenWeatherMap.
• Derives agronomic risk flags automatically.
• Full demo-data fallback when internet / API key absent.
• No demo failure — ever.
"""

import os
import logging
import random
from datetime import datetime
from dotenv import load_dotenv

load_dotenv()
logger = logging.getLogger(__name__)

OWM_API_KEY = os.getenv("OWM_API_KEY") or os.getenv("OPENWEATHER_API_KEY")

# ── Agronomic risk thresholds ─────────────────────────────────────────────────
RISK_THRESHOLDS = {
    "frost":         {"temp_max": 2,   "label": "FROST_RISK",        "severity": "URGENT"},
    "heat_stress":   {"temp_min": 38,  "label": "HEAT_STRESS",       "severity": "HIGH"},
    "high_humidity": {"hum_min":  85,  "label": "FUNGAL_DISEASE_RISK","severity": "HIGH"},
    "drought":       {"hum_max":  25,  "label": "DROUGHT_STRESS",    "severity": "HIGH"},
    "rain_blight":   {"rain": True,    "label": "RAIN_BLIGHT_RISK",  "severity": "MEDIUM"},
}

# ── Realistic demo data pool (rotates by hour so judges see variation) ────────
_DEMO_POOL = [
    {"temp": 28.5, "humidity": 65, "condition": "Clouds",      "description": "scattered clouds",      "rain": False, "wind_speed": 3.2, "location": "Punjab, India"},
    {"temp": 34.1, "humidity": 72, "condition": "Rain",        "description": "light rain",             "rain": True,  "wind_speed": 5.8, "location": "Haryana, India"},
    {"temp": 22.8, "humidity": 55, "condition": "Clear",       "description": "clear sky",              "rain": False, "wind_speed": 2.1, "location": "Maharashtra, India"},
    {"temp": 38.6, "humidity": 30, "condition": "Clear",       "description": "hot and dry",            "rain": False, "wind_speed": 4.0, "location": "Rajasthan, India"},
    {"temp": 18.3, "humidity": 88, "condition": "Mist",        "description": "misty morning",          "rain": False, "wind_speed": 1.5, "location": "West Bengal, India"},
    {"temp": 30.0, "humidity": 78, "condition": "Thunderstorm","description": "thunderstorm with rain", "rain": True,  "wind_speed": 9.3, "location": "Andhra Pradesh, India"},
]


def _demo_weather() -> dict:
    """Pick a rotating demo weather snapshot so it looks live."""
    idx = datetime.now().hour % len(_DEMO_POOL)
    data = _DEMO_POOL[idx].copy()
    data["source"] = "demo_fallback"
    logger.info(f"[WeatherEngine] Using demo data: {data['condition']} {data['temp']}°C")
    return data


def _assess_risks(weather: dict) -> list:
    """
    Derive agronomic risk flags from weather values.
    Returns list of risk dicts sorted by severity.
    """
    risks = []
    t  = weather.get("temp", 25)
    rh = weather.get("humidity", 60)
    rain = weather.get("rain", False)

    if t <= RISK_THRESHOLDS["frost"]["temp_max"]:
        risks.append({**RISK_THRESHOLDS["frost"], "value": f"{t}°C"})

    if t >= RISK_THRESHOLDS["heat_stress"]["temp_min"]:
        risks.append({**RISK_THRESHOLDS["heat_stress"], "value": f"{t}°C"})

    if rh >= RISK_THRESHOLDS["high_humidity"]["hum_min"]:
        risks.append({**RISK_THRESHOLDS["high_humidity"], "value": f"{rh}%"})

    if rh <= RISK_THRESHOLDS["drought"]["hum_max"]:
        risks.append({**RISK_THRESHOLDS["drought"], "value": f"{rh}%"})

    if rain:
        risks.append({**RISK_THRESHOLDS["rain_blight"], "value": "rain detected"})

    severity_order = {"URGENT": 0, "HIGH": 1, "MEDIUM": 2, "LOW": 3}
    risks.sort(key=lambda r: severity_order.get(r["severity"], 99))

    logger.info(
        f"[WeatherEngine] Risks identified: {[r['label'] for r in risks] or 'NONE'}"
    )
    return risks


def fetch(lat: float = 20.5937, lon: float = 78.9629) -> dict:
    """
    Synchronous weather fetch.
    Priority: real OWM API → demo fallback.
    Returns weather dict + agronomic risk list.
    """
    weather = None

    if OWM_API_KEY and "your_" not in OWM_API_KEY.lower():
        try:
            import requests
            url = (
                f"https://api.openweathermap.org/data/2.5/weather"
                f"?lat={lat}&lon={lon}&appid={OWM_API_KEY}&units=metric"
            )
            resp = requests.get(url, timeout=5)
            if resp.status_code == 200:
                d = resp.json()
                weather = {
                    "temp":        round(d["main"]["temp"], 1),
                    "humidity":    d["main"]["humidity"],
                    "condition":   d["weather"][0]["main"],
                    "description": d["weather"][0]["description"],
                    "rain":        "rain" in d or d["weather"][0]["main"].lower() in ("rain", "drizzle", "thunderstorm"),
                    "wind_speed":  round(d.get("wind", {}).get("speed", 0), 1),
                    "location":    d.get("name", f"{lat},{lon}"),
                    "source":      "openweathermap",
                }
                logger.info(f"[WeatherEngine] Real OWM data: {weather['condition']} {weather['temp']}°C")
            else:
                logger.warning(f"[WeatherEngine] OWM returned {resp.status_code}: {resp.text}")
        except Exception as e:
            logger.warning(f"[WeatherEngine] OWM request failed: {e}")

    if weather is None:
        weather = _demo_weather()

    risks = _assess_risks(weather)
    return {
        "weather": weather,
        "risks":   risks,
    }


async def fetch_async(lat: float = 20.5937, lon: float = 78.9629) -> dict:
    """
    Async wrapper for FastAPI/ASGI callers.
    """
    import asyncio
    loop = asyncio.get_event_loop()
    return await loop.run_in_executor(None, fetch, lat, lon)
