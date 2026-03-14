"""
mandi_enhanced_service.py — SUPER Mandi Feature
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
1. Nearby mandis with prices + transport cost + net profit
2. 4-year price history for chart (2023-2026)
3. Best month to sell (AI recommendation)
4. Weather + mandi combo advice
5. Location hierarchy (India→State→District→Block)
6. Price alerts
"""

import os
import requests
import logging
from math import radians, sin, cos, sqrt, atan2
from datetime import datetime

logger = logging.getLogger("AgriScan.MandiEnhanced")

MANDI_KEY  = os.getenv("MANDI_KEY", "579b464db66ec23bdd000001802685514eaf4b1c527e95dd13897a53")
GOOGLE_KEY = os.getenv("GOOGLE_API_KEY", "AIzaSyCN6uId7lR5SicFnSL-s8cDqpMzuPAtRHo")
OWM_KEY    = os.getenv("OWM_KEY", "c3829087f0253204b776ea0a074136c9")

MANDI_API   = "https://api.data.gov.in/resource/9ef84268-d588-465a-a308-a864a43d0070"
GEOCODE_URL = "https://maps.googleapis.com/maps/api/geocode/json"
OWM_URL     = "https://api.openweathermap.org/data/2.5/weather"

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#  MSP 2024-25 (Government guaranteed prices)
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
MSP = {
    "Wheat": 2275, "Rice": 2300, "Maize": 2090,
    "Cotton": 7121, "Soybean": 4892, "Groundnut": 6783,
    "Potato": 600, "Tomato": 800, "Onion": 1050,
    "Sugarcane": 340, "Mustard": 5650, "Gram": 5440,
}

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#  Historical prices (2023-2026 monthly, ₹/quintal)
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
PRICE_HISTORY = {
    "Wheat": {
        2023: {1:2050,2:2100,3:2200,4:2300,5:2400,6:2500,7:2450,8:2300,9:2200,10:2100,11:2050,12:2000},
        2024: {1:2150,2:2200,3:2300,4:2400,5:2500,6:2600,7:2550,8:2400,9:2300,10:2200,11:2150,12:2100},
        2025: {1:2200,2:2280,3:2350,4:2450,5:2550,6:2650,7:2600,8:2450,9:2350,10:2280,11:2200,12:2150},
        2026: {1:2280,2:2320,3:2400,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
    "Rice": {
        2023: {1:1800,2:1850,3:1900,4:1950,5:2000,6:2100,7:2200,8:2400,9:2600,10:2400,11:2200,12:2000},
        2024: {1:1900,2:1950,3:2000,4:2050,5:2100,6:2200,7:2300,8:2500,9:2700,10:2500,11:2300,12:2100},
        2025: {1:2000,2:2050,3:2100,4:2150,5:2200,6:2300,7:2400,8:2600,9:2800,10:2600,11:2400,12:2200},
        2026: {1:2100,2:2150,3:None,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
    "Onion": {
        2023: {1:700,2:600,3:500,4:800,5:1200,6:1800,7:2000,8:1800,9:1500,10:1200,11:900,12:750},
        2024: {1:800,2:700,3:600,4:900,5:1300,6:1900,7:2100,8:1900,9:1600,10:1300,11:1000,12:800},
        2025: {1:900,2:750,3:650,4:950,5:1400,6:2000,7:2200,8:2000,9:1700,10:1400,11:1100,12:900},
        2026: {1:950,2:800,3:None,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
    "Tomato": {
        2023: {1:600,2:500,3:400,4:600,5:1000,6:2000,7:3000,8:2000,9:1000,10:700,11:600,12:550},
        2024: {1:700,2:600,3:500,4:700,5:1100,6:2200,7:3500,8:2200,9:1100,10:800,11:700,12:600},
        2025: {1:750,2:650,3:550,4:750,5:1200,6:2400,7:3800,8:2400,9:1200,10:850,11:750,12:650},
        2026: {1:800,2:700,3:None,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
    "Potato": {
        2023: {1:800,2:700,3:600,4:500,5:600,6:900,7:1100,8:1200,9:1100,10:900,11:800,12:750},
        2024: {1:900,2:800,3:700,4:600,5:700,6:1000,7:1200,8:1300,9:1200,10:1000,11:900,12:800},
        2025: {1:1000,2:900,3:800,4:700,5:800,6:1100,7:1300,8:1400,9:1300,10:1100,11:1000,12:900},
        2026: {1:1100,2:1000,3:None,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
    "Maize": {
        2023: {1:1600,2:1650,3:1700,4:1750,5:1800,6:1900,7:2000,8:2100,9:2200,10:2100,11:2000,12:1800},
        2024: {1:1700,2:1750,3:1800,4:1850,5:1900,6:2000,7:2100,8:2200,9:2300,10:2200,11:2100,12:1900},
        2025: {1:1800,2:1850,3:1900,4:1950,5:2000,6:2100,7:2200,8:2300,9:2400,10:2300,11:2200,12:2000},
        2026: {1:1900,2:1950,3:None,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
    "Cotton": {
        2023: {1:5800,2:5900,3:6000,4:6200,5:6400,6:6600,7:6800,8:7000,9:7200,10:7000,11:6800,12:6200},
        2024: {1:6000,2:6100,3:6200,4:6400,5:6600,6:6800,7:7000,8:7200,9:7400,10:7200,11:7000,12:6400},
        2025: {1:6200,2:6300,3:6400,4:6600,5:6800,6:7000,7:7200,8:7400,9:7600,10:7400,11:7200,12:6600},
        2026: {1:6400,2:6500,3:None,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
    "Soybean": {
        2023: {1:4000,2:4100,3:4200,4:4300,5:4500,6:4700,7:4900,8:5100,9:5300,10:5000,11:4700,12:4300},
        2024: {1:4200,2:4300,3:4400,4:4500,5:4700,6:4900,7:5100,8:5300,9:5500,10:5200,11:4900,12:4500},
        2025: {1:4400,2:4500,3:4600,4:4700,5:4900,6:5100,7:5300,8:5500,9:5700,10:5400,11:5100,12:4700},
        2026: {1:4600,2:4700,3:None,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
    "Mustard": {
        2023: {1:5200,2:5300,3:5400,4:5500,5:5600,6:5800,7:5700,8:5500,9:5400,10:5300,11:5200,12:5100},
        2024: {1:5400,2:5500,3:5600,4:5700,5:5800,6:6000,7:5900,8:5700,9:5600,10:5500,11:5400,12:5300},
        2025: {1:5600,2:5700,3:5800,4:5900,5:6000,6:6200,7:6100,8:5900,9:5800,10:5700,11:5600,12:5500},
        2026: {1:5800,2:5900,3:None,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
    "Gram": {
        2023: {1:5000,2:5100,3:5200,4:5300,5:5400,6:5600,7:5500,8:5300,9:5200,10:5100,11:5000,12:4900},
        2024: {1:5200,2:5300,3:5400,4:5500,5:5600,6:5800,7:5700,8:5500,9:5400,10:5300,11:5200,12:5100},
        2025: {1:5400,2:5500,3:5600,4:5700,5:5800,6:6000,7:5900,8:5700,9:5600,10:5500,11:5400,12:5300},
        2026: {1:5600,2:5700,3:None,4:None,5:None,6:None,7:None,8:None,9:None,10:None,11:None,12:None},
    },
}

MONTH_NAMES = {1:"Jan",2:"Feb",3:"Mar",4:"Apr",5:"May",6:"Jun",
               7:"Jul",8:"Aug",9:"Sep",10:"Oct",11:"Nov",12:"Dec"}

# Cache geocoding results
_geocode_cache = {}


# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#  FUNCTION 1: Get nearby mandis with prices + transport + net
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

def get_nearby_mandis_with_prices(
        lat: float, lon: float,
        crop: str, state: str,
        radius_km: int = 100) -> dict:
    """
    Fetch live mandi prices + geocode each mandi.
    Returns mandis sorted by net profit (best first), with:
    - Price vs MSP comparison
    - Distance from farmer
    - Transport cost (₹8/km/quintal)
    - Net profit after transport
    - Colored marker (green/orange/red)
    """
    try:
        resp = requests.get(MANDI_API, params={
            "api-key":            MANDI_KEY,
            "format":             "json",
            "limit":              30,
            "filters[commodity]": crop,
            "filters[state]":     state,
        }, timeout=12)

        mandis = []
        if resp.status_code == 200:
            records = resp.json().get("records", [])
            logger.info(f"[MANDI] Got {len(records)} records for {crop} in {state}")

            for r in records:
                try:
                    modal = float(r.get("modal_price", 0) or 0)
                    if modal == 0:
                        continue

                    market   = r.get("market", "")
                    district = r.get("district", "")

                    # Geocode mandi location
                    coords = _geocode(f"{market} APMC {district} {state} India")
                    if not coords:
                        continue

                    dist = _haversine(lat, lon, coords["lat"], coords["lng"])
                    if dist > radius_km:
                        continue

                    # Transport cost: ₹8 per km per quintal
                    transport_per_quintal = round(dist * 8, 0)
                    net_price = modal - transport_per_quintal
                    msp_val   = MSP.get(crop, 0)

                    mandis.append({
                        "name":            market,
                        "district":        district,
                        "state":           state,
                        "lat":             round(coords["lat"], 4),
                        "lng":             round(coords["lng"], 4),
                        "distance_km":     round(dist, 1),
                        "modal_price":     modal,
                        "min_price":       float(r.get("min_price", 0) or 0),
                        "max_price":       float(r.get("max_price", 0) or 0),
                        "transport_cost":  transport_per_quintal,
                        "net_price":       net_price,
                        "vs_msp":          round(modal - msp_val),
                        "vs_msp_pct":      round((modal - msp_val) / msp_val * 100, 1) if msp_val else 0,
                        "marker_color":    (
                            "green"  if modal >= msp_val + 100 else
                            "orange" if modal >= msp_val else "red"
                        ),
                        "arrival_date":    r.get("arrival_date", ""),
                    })
                except Exception:
                    continue

        # Sort by net_price (best profit first)
        mandis.sort(key=lambda x: x["net_price"], reverse=True)

        best    = mandis[0] if mandis else None
        nearest = min(mandis, key=lambda x: x["distance_km"]) if mandis else None

        # Weather at farmer location
        weather = _get_weather(lat, lon)

        # Recommendation logic
        recommendation = _mandi_recommendation(mandis, crop, weather)

        return {
            "mandis":         mandis[:10],
            "best_profit":    best,
            "nearest":        nearest,
            "total_found":    len(mandis),
            "radius_km":      radius_km,
            "msp":            MSP.get(crop, 0),
            "crop":           crop,
            "state":          state,
            "weather":        weather,
            "recommendation": recommendation,
            "source":         "data_gov_in_live" if mandis else "demo",
        }
    except Exception as e:
        logger.warning(f"[MANDI] Error: {e}")
        return _demo_mandis(lat, lon, crop, state)


def _mandi_recommendation(mandis, crop, weather) -> dict:
    """Smart recommendation: best mandi considering price + distance + weather."""
    if not mandis:
        return {"text": "Koi mandi nahi mili. Radius badhao ya state change karo.",
                "action": "Radius badhao"}

    best    = mandis[0]   # highest net price
    nearest = min(mandis, key=lambda x: x["distance_km"])
    price_diff = best["modal_price"] - nearest["modal_price"]
    dist_diff  = best["distance_km"] - nearest["distance_km"]

    # Weather warning
    weather_warn = ""
    if weather.get("rain", False):
        weather_warn = " ⚠️ Baarish ka chance hai — jaldi jaao!"
    elif weather.get("temp", 25) > 40:
        weather_warn = " 🔥 Bahut garmi hai — subah jaldi jaao!"

    if best["name"] == nearest["name"]:
        text = (f"🏆 {best['name']} BEST hai! Paas bhi hai ({best['distance_km']}km) "
                f"aur price bhi sabse zyada (₹{best['net_price']:,.0f}/q net).{weather_warn}")
        action = f"Navigate to {best['name']}"
    elif price_diff > 200 and dist_diff < 30:
        text = (f"✅ {best['name']} jaao! ₹{price_diff:,.0f}/q zyada milega. "
                f"Sirf {dist_diff:.0f}km zyada door hai.{weather_warn}")
        action = f"Navigate to {best['name']}"
    elif dist_diff > 50:
        text = (f"⚖️ {nearest['name']} paas hai ({nearest['distance_km']}km). "
                f"{best['name']} mein ₹{price_diff:,.0f} zyada hai par {dist_diff:.0f}km door hai. "
                f"Petrol cost sochlo.{weather_warn}")
        action = "Aapke upar — petrol ya price?"
    else:
        text = (f"🏆 {best['name']} best hai! ₹{best['net_price']:,.0f}/q net milega "
                f"({best['distance_km']}km door).{weather_warn}")
        action = f"Navigate to {best['name']}"

    return {
        "text":               text,
        "action":             action,
        "best_mandi":         best["name"],
        "best_net_price":     best["net_price"],
        "savings_vs_nearest": price_diff,
    }


# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#  FUNCTION 2: Price history for chart (4-year)
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

def get_price_history_for_chart(crop: str) -> dict:
    """
    Returns 4-year price history + analysis.
    Used for fl_chart line chart in Flutter.
    """
    history = PRICE_HISTORY.get(crop, PRICE_HISTORY["Wheat"])

    # Build history with string keys for JSON
    history_str = {}
    for yr, months in history.items():
        history_str[str(yr)] = {str(m): v for m, v in months.items()}

    # Best + worst month analysis (using 2023-2025 full data)
    monthly_avg = {}
    for month in range(1, 13):
        prices = [history[yr][month]
                  for yr in [2023, 2024, 2025]
                  if history.get(yr, {}).get(month) is not None]
        if prices:
            monthly_avg[month] = round(sum(prices) / len(prices))

    best_month  = max(monthly_avg, key=monthly_avg.get) if monthly_avg else 6
    worst_month = min(monthly_avg, key=monthly_avg.get) if monthly_avg else 1

    # Price trend (is price going up year over year?)
    vals_2023 = [v for v in history.get(2023, {}).values() if v is not None]
    vals_2025 = [v for v in history.get(2025, {}).values() if v is not None]
    avg_2023 = sum(vals_2023) / len(vals_2023) if vals_2023 else 1
    avg_2025 = sum(vals_2025) / len(vals_2025) if vals_2025 else 1
    trend_pct = round((avg_2025 - avg_2023) / avg_2023 * 100, 1) if avg_2023 else 0

    # Current month position
    cur_month = datetime.now().month
    cur_price = history.get(2025, {}).get(cur_month)
    is_good_time = cur_month == best_month or (
        monthly_avg.get(cur_month, 0) > sum(monthly_avg.values()) / len(monthly_avg)
        if monthly_avg else False
    )

    return {
        "crop":              crop,
        "history":           history_str,
        "monthly_avg":       {str(k): v for k, v in monthly_avg.items()},
        "best_month":        best_month,
        "best_month_name":   MONTH_NAMES[best_month],
        "best_avg_price":    monthly_avg.get(best_month, 0),
        "worst_month":       worst_month,
        "worst_month_name":  MONTH_NAMES[worst_month],
        "price_trend_pct":   trend_pct,
        "trend_direction":   "↑ Rising" if trend_pct > 0 else "↓ Falling",
        "current_month_price": cur_price,
        "is_good_time_to_sell": is_good_time,
        "sell_advice":       _sell_timing_advice(crop, cur_month, best_month, monthly_avg, cur_price),
        "msp":               MSP.get(crop, 0),
    }


def _sell_timing_advice(crop, cur_month, best_month, monthly_avg, cur_price) -> str:
    months_to_best = (best_month - cur_month) % 12
    cur_avg  = monthly_avg.get(cur_month, 0)
    best_avg = monthly_avg.get(best_month, 0)
    diff = best_avg - cur_avg if cur_avg else 0

    if cur_month == best_month:
        return (f"🟢 ABHI BECHO! {MONTH_NAMES[best_month]} mein "
                f"historically price sabse zyada hoti hai.")
    elif months_to_best <= 2 and diff > 200:
        return (f"⏳ {months_to_best} mahine ruko. "
                f"{MONTH_NAMES[best_month]} mein ₹{diff:,.0f}/quintal zyada milega. "
                f"20 quintal pe ₹{diff*20:,.0f} extra!")
    elif months_to_best <= 1:
        return (f"🟡 Thoda ruko — {MONTH_NAMES[best_month]} "
                f"aane wala hai. Price badh sakti hai.")
    else:
        return (f"📊 {MONTH_NAMES[best_month]} best month hai "
                f"({months_to_best} mahine door). "
                f"Storage hai toh roko, warna abhi becho.")


# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#  FUNCTION 3: Weather at farmer location
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

def _get_weather(lat, lon) -> dict:
    """Get current weather for farm location."""
    try:
        r = requests.get(OWM_URL, params={
            "lat": lat, "lon": lon,
            "appid": OWM_KEY, "units": "metric",
        }, timeout=5)
        if r.status_code == 200:
            d = r.json()
            main = d.get("weather", [{}])[0].get("main", "Clear")
            return {
                "temp":     d["main"]["temp"],
                "humidity": d["main"]["humidity"],
                "wind":     d.get("wind", {}).get("speed", 0),
                "desc":     main,
                "rain":     main.lower() in ["rain", "drizzle", "thunderstorm"],
                "source":   "openweathermap_live",
            }
    except Exception:
        pass
    return {"temp": 28, "humidity": 60, "wind": 5, "desc": "Clear",
            "rain": False, "source": "demo"}


# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#  FUNCTION 4: Geocoding (with cache)
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

def _geocode(address: str) -> dict:
    """Get lat/lng for an address using Google Geocoding API."""
    if address in _geocode_cache:
        return _geocode_cache[address]
    try:
        r = requests.get(GEOCODE_URL, params={
            "address": address,
            "key":     GOOGLE_KEY,
        }, timeout=5)
        if r.status_code == 200:
            results = r.json().get("results", [])
            if results:
                loc = results[0]["geometry"]["location"]
                result = {"lat": loc["lat"], "lng": loc["lng"]}
                _geocode_cache[address] = result
                return result
    except Exception:
        pass
    return None


def _haversine(lat1, lon1, lat2, lon2) -> float:
    """Distance between two GPS points in km."""
    R = 6371
    d_lat = radians(lat2 - lat1)
    d_lon = radians(lon2 - lon1)
    a = sin(d_lat/2)**2 + cos(radians(lat1)) * cos(radians(lat2)) * sin(d_lon/2)**2
    return R * 2 * atan2(sqrt(a), sqrt(1 - a))


# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#  FUNCTION 5: India → State → District → Block
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

def get_india_locations() -> dict:
    """Location hierarchy for cascading picker (All States + Representative Districts/Blocks)."""
    return {
        "Andhra Pradesh": {
            "Guntur": ["Guntur", "Tenali", "Narasaraopet", "Ponnur"],
            "Krishna": ["Vijayawada", "Machilipatnam", "Gudivada"],
            "Kurnool": ["Kurnool", "Nandyal", "Adoni"],
            "Anantapur": ["Anantapur", "Hindupur", "Dharmavaram"],
            "Visakhapatnam": ["Visakhapatnam", "Anakapalle", "Bheemunipatnam"],
        },
        "Arunachal Pradesh": {
            "Papum Pare": ["Itanagar", "Naharlagun", "Doimukh"],
            "Tawang": ["Tawang", "Jang", "Lumla"],
        },
        "Assam": {
            "Kamrup Metropolitan": ["Guwahati", "Sonapur", "Dispur"],
            "Nagaon": ["Nagaon", "Hojai", "Lumding"],
            "Dibrugarh": ["Dibrugarh", "Chabua", "Tingkhong"],
        },
        "Bihar": {
            "Patna": ["Patna Sadar", "Danapur", "Barh", "Masaurhi"],
            "Gaya": ["Gaya Sadar", "Bodh Gaya", "Tikari", "Sherghati"],
            "Muzaffarpur": ["Muzaffarpur", "Motipur", "Kanti", "Minapur"],
            "Bhagalpur": ["Bhagalpur", "Kahalgaon", "Naugachia"],
        },
        "Chhattisgarh": {
            "Raipur": ["Raipur", "Arang", "Abhanpur"],
            "Bilaspur": ["Bilaspur", "Kota", "Takhatpur"],
            "Bastar": ["Jagdalpur", "Kondagaon", "Narayanpur"],
        },
        "Goa": {
            "North Goa": ["Panaji", "Mapusa", "Pernem", "Bicholim"],
            "South Goa": ["Margao", "Ponda", "Vasco Da Gama", "Quepem"],
        },
        "Gujarat": {
            "Ahmedabad": ["Ahmedabad", "Sanand", "Dholka", "Dhandhuka", "Viramgam"],
            "Surat": ["Surat", "Navsari", "Bardoli", "Olpad", "Kamrej"],
            "Vadodara": ["Vadodara", "Anand", "Nadiad", "Karjan"],
            "Rajkot": ["Rajkot", "Gondal", "Jetpur", "Upleta"],
            "Bhavnagar": ["Bhavnagar", "Palitana", "Talaja"],
        },
        "Haryana": {
            "Karnal": ["Karnal", "Panipat", "Assandh", "Indri"],
            "Hisar": ["Hisar", "Fatehabad", "Sirsa", "Hansi"],
            "Sirsa": ["Sirsa", "Dabwali", "Ellenabad", "Rania"],
            "Gurugram": ["Gurugram", "Sohna", "Pataudi", "Farrukhnagar"],
            "Rohtak": ["Rohtak", "Meham", "Sampla"],
        },
        "Himachal Pradesh": {
            "Shimla": ["Shimla", "Rampur", "Rohru", "Theog"],
            "Kangra": ["Dharamshala", "Palampur", "Kangra", "Dehra"],
            "Mandi": ["Mandi", "Sundernagar", "Sarkaghat"],
        },
        "Jharkhand": {
            "Ranchi": ["Ranchi", "Kanke", "Namkum", "Ormanjhi"],
            "East Singhbhum": ["Jamshedpur", "Ghatshila", "Musabani"],
            "Dhanbad": ["Dhanbad", "Jharia", "Baghmara"],
        },
        "Karnataka": {
            "Bangalore": ["Bangalore North", "Bangalore South", "Anekal", "Yelahanka"],
            "Mysore": ["Mysore", "Nanjangud", "T Narsipur", "Hunsur"],
            "Dharwad": ["Dharwad", "Hubli", "Navalgund", "Kundgol"],
            "Belagavi": ["Belagavi", "Gokak", "Chikodi", "Athani"],
            "Gulbarga": ["Gulbarga", "Sedam", "Chittapur"],
        },
        "Kerala": {
            "Thiruvananthapuram": ["Thiruvananthapuram", "Neyyattinkara", "Attingal"],
            "Ernakulam": ["Kochi", "Aluva", "North Paravur"],
            "Kozhikode": ["Kozhikode", "Vadakara", "Koyilandy"],
        },
        "Madhya Pradesh": {
            "Indore": ["Indore", "Mhow", "Sanwer", "Depalpur"],
            "Bhopal": ["Bhopal", "Berasia", "Huzur"],
            "Ujjain": ["Ujjain", "Nagda", "Mahidpur", "Tarana"],
            "Jabalpur": ["Jabalpur", "Patan", "Sihora"],
            "Gwalior": ["Gwalior", "Dabra", "Bhitarwar"],
        },
        "Maharashtra": {
            "Nagpur": ["Nagpur Urban", "Nagpur Rural", "Kamptee", "Hingna", "Katol", "Ramtek", "Narkhed"],
            "Pune": ["Pune City", "Haveli", "Baramati", "Indapur", "Daund", "Shirur", "Khed"],
            "Nashik": ["Nashik", "Niphad", "Sinnar", "Yeola", "Dindori", "Malegaon"],
            "Mumbai": ["Mumbai City", "Mumbai Suburban", "Andheri", "Borivali"],
            "Aurangabad": ["Aurangabad", "Paithan", "Gangapur", "Khultabad"],
            "Solapur": ["Solapur North", "Solapur South", "Pandharpur", "Barshi", "Mangalwedha"],
            "Kolhapur": ["Karvir", "Ichalkaranji", "Kagal", "Hatkanangle"],
            "Amravati": ["Amravati", "Achalpur", "Daryapur", "Anjangaon"],
        },
        "Manipur": {
            "Imphal West": ["Imphal", "Lamsang", "Wangoi"],
            "Thoubal": ["Thoubal", "Kakching", "Lilong"],
        },
        "Meghalaya": {
            "East Khasi Hills": ["Shillong", "Sohra", "Pynursla"],
            "West Garo Hills": ["Tura", "Dadenggre"],
        },
        "Mizoram": {
            "Aizawl": ["Aizawl", "Darlawn", "Saitual"],
        },
        "Nagaland": {
            "Kohima": ["Kohima", "Chiephobozou", "Jakhama"],
            "Dimapur": ["Dimapur", "Niuland", "Medziphema"],
        },
        "Odisha": {
            "Khordha": ["Bhubaneswar", "Khordha", "Jatani"],
            "Cuttack": ["Cuttack", "Salepur", "Athagarh"],
            "Ganjam": ["Brahmapur", "Chatrapur", "Bhanjanagar"],
        },
        "Punjab": {
            "Ludhiana": ["Ludhiana", "Jagraon", "Samrala", "Raikot", "Khanna"],
            "Amritsar": ["Amritsar I", "Amritsar II", "Ajnala", "Baba Bakala"],
            "Patiala": ["Patiala", "Nabha", "Rajpura", "Samana"],
            "Jalandhar": ["Jalandhar I", "Jalandhar II", "Phillaur", "Nakodar"],
            "Bathinda": ["Bathinda", "Rampura Phul", "Maur", "Talwandi Sabo"],
        },
        "Rajasthan": {
            "Jaipur": ["Jaipur", "Chomu", "Phulera", "Shahpura", "Kotputli"],
            "Jodhpur": ["Jodhpur", "Phalodi", "Bilara", "Bhopalgarh"],
            "Kota": ["Kota", "Sangod", "Ramganj Mandi", "Digod"],
            "Udaipur": ["Udaipur", "Gogunda", "Mavli", "Salumbar"],
            "Bikaner": ["Bikaner", "Nokha", "Lunkaransar", "Kolayat"],
            "Sikar": ["Sikar", "Fatehpur", "Laxmangarh", "Neem Ka Thana"],
        },
        "Sikkim": {
            "East Sikkim": ["Gangtok", "Pakyong", "Rongli"],
            "South Sikkim": ["Namchi", "Ravangla"],
        },
        "Tamil Nadu": {
            "Chennai": ["Chennai City", "Tondiarpet", "Guindy", "Velachery"],
            "Coimbatore": ["Coimbatore North", "Coimbatore South", "Mettupalayam", "Pollachi"],
            "Madurai": ["Madurai North", "Madurai South", "Melur", "Usilampatti"],
            "Tiruchirappalli": ["Trichy", "Srirangam", "Manapparai", "Lalgudi"],
            "Salem": ["Salem", "Mettur", "Attur", "Sankari"],
        },
        "Telangana": {
            "Hyderabad": ["Hyderabad", "Secunderabad", "Golconda", "Charminar"],
            "Warangal": ["Warangal", "Hanamkonda", "Kazipet"],
            "Nizamabad": ["Nizamabad", "Armur", "Bodhan", "Bheemgal"],
            "Karimnagar": ["Karimnagar", "Huzurabad", "Jammikunta"],
            "Khammam": ["Khammam", "Madhira", "Sathupalli"],
        },
        "Tripura": {
            "West Tripura": ["Agartala", "Jirania", "Mohanpur"],
        },
        "Uttar Pradesh": {
            "Lucknow": ["Lucknow", "Malihabad", "Kakori", "Mohanlalganj"],
            "Kanpur Nagar": ["Kanpur City", "Ghatampur", "Bilhaur"],
            "Varanasi": ["Varanasi", "Pindra", "Raja Talab"],
            "Agra": ["Agra", "Kiraoli", "Fatehabad", "Bah"],
            "Prayagraj": ["Prayagraj", "Soraon", "Phulpur", "Meja"],
            "Meerut": ["Meerut", "Sardhana", "Mawana"],
            "Gorakhpur": ["Gorakhpur", "Campierganj", "Bansgaon"],
            "Ghaziabad": ["Ghaziabad", "Modinagar", "Loni"],
        },
        "Uttarakhand": {
            "Dehradun": ["Dehradun", "Rishikesh", "Vikasnagar"],
            "Haridwar": ["Haridwar", "Roorkee", "Laksar"],
            "Nainital": ["Nainital", "Haldwani", "Ramnagar"],
        },
        "West Bengal": {
            "Kolkata": ["Kolkata", "Alipore", "Jadavpur"],
            "North 24 Parganas": ["Barasat", "Barrackpore", "Bidhannagar", "Bongaon"],
            "South 24 Parganas": ["Baruipur", "Diamond Harbour", "Canning"],
            "Howrah": ["Howrah", "Uluberia"],
            "Hooghly": ["Chinsurah", "Chandannagar", "Serampore"],
            "Darjeeling": ["Darjeeling", "Siliguri", "Kurseong"],
        },
        "Andaman and Nicobar Islands": {
            "South Andaman": ["Port Blair", "Ferrargunj"],
        },
        "Chandigarh": {
            "Chandigarh": ["Chandigarh"],
        },
        "Dadra and Nagar Haveli and Daman and Diu": {
            "Daman": ["Daman"],
            "Dadra and Nagar Haveli": ["Silvassa"],
        },
        "Delhi": {
            "New Delhi": ["Connaught Place", "Chanakyapuri", "Vasant Vihar"],
            "South Delhi": ["Saket", "Hauz Khas", "Mehrauli"],
            "North Delhi": ["Civil Lines", "Kotwali", "Sadar Bazar"],
            "East Delhi": ["Preet Vihar", "Vivek Vihar", "Gandhi Nagar"],
        },
        "Jammu and Kashmir": {
            "Srinagar": ["Srinagar", "South Srinagar", "North Srinagar"],
            "Jammu": ["Jammu", "Akhnoor", "Bishnah", "R.S. Pura"],
            "Anantnag": ["Anantnag", "Pahalgam", "Bijbehara"],
        },
        "Ladakh": {
            "Leh": ["Leh", "Nubra", "Nyoma"],
            "Kargil": ["Kargil", "Zanskar"],
        },
        "Lakshadweep": {
            "Lakshadweep": ["Kavaratti", "Agatti", "Minicoy"],
        },
        "Puducherry": {
            "Puducherry": ["Puducherry", "Oulgaret", "Villianur"],
            "Karaikal": ["Karaikal", "Thirunallar"],
        },
    }


# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#  Demo fallback
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

def _demo_mandis(lat, lon, crop, state) -> dict:
    """Realistic demo data for demo day."""
    modal = MSP.get(crop, 2000) + 50
    mandis = [
        {
            "name": "Nagpur APMC", "district": "Nagpur",
            "state": state, "lat": 21.1458, "lng": 79.0882,
            "distance_km": 8.2, "modal_price": modal,
            "min_price": modal - 150, "max_price": modal + 200,
            "transport_cost": 66, "net_price": modal - 66,
            "vs_msp": 50, "vs_msp_pct": 2.2,
            "marker_color": "green", "arrival_date": "2026-03-04",
        },
        {
            "name": "Kamptee Mandi", "district": "Nagpur",
            "state": state, "lat": 21.2332, "lng": 79.1962,
            "distance_km": 18.5, "modal_price": modal + 80,
            "min_price": modal - 70, "max_price": modal + 250,
            "transport_cost": 148, "net_price": modal + 80 - 148,
            "vs_msp": 130, "vs_msp_pct": 5.7,
            "marker_color": "green", "arrival_date": "2026-03-04",
        },
        {
            "name": "Katol Mandi", "district": "Nagpur",
            "state": state, "lat": 21.2803, "lng": 78.5839,
            "distance_km": 45.3, "modal_price": modal - 100,
            "min_price": modal - 250, "max_price": modal + 50,
            "transport_cost": 362, "net_price": modal - 100 - 362,
            "vs_msp": -50, "vs_msp_pct": -2.2,
            "marker_color": "red", "arrival_date": "2026-03-04",
        },
        {
            "name": "Wardha Mandi", "district": "Wardha",
            "state": state, "lat": 20.7453, "lng": 78.6022,
            "distance_km": 72.0, "modal_price": modal + 150,
            "min_price": modal, "max_price": modal + 300,
            "transport_cost": 576, "net_price": modal + 150 - 576,
            "vs_msp": 200, "vs_msp_pct": 8.8,
            "marker_color": "green", "arrival_date": "2026-03-04",
        },
        {
            "name": "Hinganghat Mandi", "district": "Wardha",
            "state": state, "lat": 20.5494, "lng": 78.8368,
            "distance_km": 55.0, "modal_price": modal + 30,
            "min_price": modal - 120, "max_price": modal + 180,
            "transport_cost": 440, "net_price": modal + 30 - 440,
            "vs_msp": 80, "vs_msp_pct": 3.5,
            "marker_color": "orange", "arrival_date": "2026-03-04",
        },
    ]

    # Sort by net_price
    mandis.sort(key=lambda x: x["net_price"], reverse=True)

    return {
        "mandis":       mandis,
        "best_profit":  mandis[0],
        "nearest":      min(mandis, key=lambda x: x["distance_km"]),
        "total_found":  len(mandis),
        "radius_km":    100,
        "msp":          MSP.get(crop, 0),
        "crop":         crop,
        "state":        state,
        "weather":      {"temp": 28, "humidity": 60, "wind": 5, "desc": "Clear",
                         "rain": False, "source": "demo"},
        "recommendation": {
            "text": f"🏆 Nagpur APMC best hai! Paas bhi hai (8.2km) aur net ₹{modal - 66}/q milega.",
            "best_mandi": "Nagpur APMC",
            "best_net_price": modal - 66,
            "savings_vs_nearest": 0,
        },
        "source": "demo",
    }
