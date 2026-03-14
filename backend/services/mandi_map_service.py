import requests

GOOGLE_KEY = "AIzaSyCN6uId7lR5SicFnSL-s8cDqpMzuPAtRHo"
MANDI_KEY  = "579b464db66ec23bdd000001802685514eaf4b1c527e95dd13897a53"
MANDI_URL  = "https://api.data.gov.in/resource/9ef84268-d588-465a-a308-a864a43d0070"

# India administrative hierarchy
INDIA_STATES = [
    "Andhra Pradesh", "Assam", "Bihar", "Chhattisgarh",
    "Goa", "Gujarat", "Haryana", "Himachal Pradesh",
    "Jharkhand", "Karnataka", "Kerala", "Madhya Pradesh",
    "Maharashtra", "Manipur", "Meghalaya", "Mizoram",
    "Nagaland", "Odisha", "Punjab", "Rajasthan",
    "Sikkim", "Tamil Nadu", "Telangana", "Tripura",
    "Uttar Pradesh", "Uttarakhand", "West Bengal",
    "Delhi", "Jammu and Kashmir", "Ladakh",
]

def get_nearby_mandis(lat: float, lon: float,
                      crop: str, radius_km: int = 50) -> dict:
    """
    Find nearest mandis using Google Maps + data.gov.in.
    Returns mandis sorted by distance with prices.
    """
    # Get mandi prices from data.gov.in
    try:
        resp = requests.get(MANDI_URL, params={
            "api-key":   MANDI_KEY,
            "format":    "json",
            "limit":     50,
            "filters[commodity]": crop,
        }, timeout=10)

        mandis = []
        if resp.status_code == 200:
            records = resp.json().get("records", [])

            for r in records:
                market = r.get("market", "")
                state  = r.get("state", "")
                modal  = float(r.get("modal_price", 0))

                # Geocode mandi location using Google Maps
                geo = _geocode_mandi(market, state)
                if geo:
                    dist = _calc_distance(
                        lat, lon, geo["lat"], geo["lng"])
                    if dist <= radius_km:
                        mandis.append({
                            "name":        market,
                            "state":       state,
                            "district":    r.get("district", ""),
                            "lat":         geo["lat"],
                            "lng":         geo["lng"],
                            "distance_km": round(dist, 1),
                            "modal_price": modal,
                            "min_price":   float(r.get("min_price",0)),
                            "max_price":   float(r.get("max_price",0)),
                            "date":        r.get("arrival_date",""),
                            "crop":        crop,
                        })

        # Sort by distance
        mandis.sort(key=lambda x: x["distance_km"])

        # Best mandi recommendation
        best = mandis[0] if mandis else None

        return {
            "mandis":        mandis[:10],  # top 10 nearest
            "best_mandi":    best,
            "total_found":   len(mandis),
            "radius_km":     radius_km,
            "farmer_lat":    lat,
            "farmer_lon":    lon,
            "recommendation": _best_mandi_advice(mandis, crop),
            "source":        "google_maps_data_gov"
        }

    except Exception as e:
        print(f"[MANDI MAP] Error: {e}")
        return _demo_nearby_mandis(lat, lon, crop)

def _demo_nearby_mandis(lat, lon, crop):
    # Fallback to a single dummy record for safety
    return {
        "mandis": [],
        "best_mandi": None,
        "total_found": 0,
        "radius_km": 50,
        "farmer_lat": lat,
        "farmer_lon": lon,
        "recommendation": "No nearby mandi found",
        "source": "fallback"
    }

def _geocode_mandi(market: str, state: str) -> dict:
    """Get lat/lng for a mandi using Google Geocoding API."""
    try:
        resp = requests.get(
            "https://maps.googleapis.com/maps/api/geocode/json",
            params={
                "address": f"{market} mandi {state} India",
                "key":     GOOGLE_KEY,
            },
            timeout=5
        )
        if resp.status_code == 200:
            results = resp.json().get("results", [])
            if results:
                loc = results[0]["geometry"]["location"]
                return {"lat": loc["lat"], "lng": loc["lng"]}
    except:
        pass
    return None

def _calc_distance(lat1, lon1, lat2, lon2) -> float:
    """Haversine distance in km."""
    from math import radians, sin, cos, sqrt, atan2
    R = 6371
    d_lat = radians(lat2 - lat1)
    d_lon = radians(lon2 - lon1)
    a = (sin(d_lat/2)**2 +
         cos(radians(lat1)) * cos(radians(lat2)) *
         sin(d_lon/2)**2)
    return R * 2 * atan2(sqrt(a), sqrt(1-a))

def _best_mandi_advice(mandis, crop) -> str:
    if not mandis:
        return "Koi mandi nahi mili 50km mein."
    best = mandis[0]
    return (f"Sabse paas: {best['name']} ({best['distance_km']}km) "
            f"— ₹{best['modal_price']:,.0f}/quintal. "
            f"Yahan bechna best hai!")

def get_price_history(crop: str, state: str = "Maharashtra") -> dict:
    """
    Get historical price data for chart.
    Returns monthly prices for 2024, 2025, 2026.
    """
    # Demo historical data (in real app, fetch from AGMARKNET archive)
    PRICE_HISTORY = {
        "Wheat": {
            2024: {1:2100,2:2150,3:2200,4:2300,5:2400,6:2500,
                   7:2450,8:2350,9:2250,10:2200,11:2150,12:2100},
            2025: {1:2200,2:2250,3:2300,4:2400,5:2500,6:2600,
                   7:2550,8:2450,9:2350,10:2300,11:2250,12:2200},
            2026: {1:2280,2:2320,3:2380,4:2450,5:2550,6:None,
                   7:None,8:None,9:None,10:None,11:None,12:None},
        },
        "Rice": {
            2024: {1:1900,2:1950,3:2000,4:2050,5:2100,6:2200,
                   7:2300,8:2400,9:2500,10:2400,11:2300,12:2100},
            2025: {1:2000,2:2050,3:2100,4:2150,5:2200,6:2300,
                   7:2400,8:2500,9:2600,10:2500,11:2400,12:2200},
            2026: {1:2100,2:2150,3:2200,4:None,5:None,6:None,
                   7:None,8:None,9:None,10:None,11:None,12:None},
        },
        "Onion": {
            2024: {1:800,2:700,3:600,4:500,5:800,6:1200,
                   7:1500,8:1800,9:2000,10:1800,11:1500,12:1200},
            2025: {1:900,2:750,3:650,4:550,5:900,6:1300,
                   7:1600,8:1900,9:2100,10:1900,11:1600,12:1300},
            2026: {1:950,2:800,3:None,4:None,5:None,6:None,
                   7:None,8:None,9:None,10:None,11:None,12:None},
        },
    }

    history = PRICE_HISTORY.get(crop, PRICE_HISTORY["Wheat"])

    # Find best month to sell
    monthly_avg = {}
    for month in range(1, 13):
        prices = [history[yr][month]
                  for yr in [2024, 2025]
                  if history.get(yr, {}).get(month)]
        if prices:
            monthly_avg[month] = sum(prices) / len(prices)

    best_month = max(monthly_avg, key=monthly_avg.get)
    month_names = {1:"Jan",2:"Feb",3:"Mar",4:"Apr",5:"May",
                   6:"Jun",7:"Jul",8:"Aug",9:"Sep",
                   10:"Oct",11:"Nov",12:"Dec"}

    return {
        "crop":          crop,
        "state":         state,
        "price_history": history,
        "best_month":    best_month,
        "best_month_name": month_names[best_month],
        "best_price_avg": round(monthly_avg[best_month]),
        "advice": (f"{month_names[best_month]} mein {crop} ki "
                   f"price historically sabse zyada hoti hai "
                   f"(avg ₹{monthly_avg[best_month]:,.0f}/quintal). "
                   f"Agar possible ho toh {month_names[best_month]} "
                   f"tak roko!"),
        "monthly_avg":   monthly_avg,
        "source":        "agmarknet_historical"
    }

def get_location_hierarchy() -> dict:
    """Return India → State → District hierarchy for picker."""
    return {
        "Maharashtra": {
            "Nagpur":     ["Nagpur", "Kamptee", "Hingna", "Katol"],
            "Pune":       ["Pune", "Baramati", "Indapur", "Daund"],
            "Nashik":     ["Nashik", "Niphad", "Sinnar", "Yeola"],
            "Aurangabad": ["Aurangabad", "Paithan", "Gangapur"],
            "Amravati":   ["Amravati", "Achalpur", "Daryapur"],
        },
        "Uttar Pradesh": {
            "Lucknow":   ["Lucknow", "Malihabad", "Kakori"],
            "Agra":      ["Agra", "Firozabad", "Mathura"],
            "Varanasi":  ["Varanasi", "Jaunpur", "Ghazipur"],
            "Kanpur":    ["Kanpur", "Unnao", "Fatehpur"],
        },
        "Punjab": {
            "Ludhiana":  ["Ludhiana", "Jagraon", "Samrala"],
            "Amritsar":  ["Amritsar", "Tarn Taran", "Ajnala"],
            "Patiala":   ["Patiala", "Nabha", "Rajpura"],
        },
        "Rajasthan": {
            "Jaipur":    ["Jaipur", "Chomu", "Phulera"],
            "Jodhpur":   ["Jodhpur", "Phalodi", "Bilara"],
            "Kota":      ["Kota", "Baran", "Bundi"],
        },
        "Gujarat": {
            "Ahmedabad": ["Ahmedabad", "Sanand", "Dholka"],
            "Surat":     ["Surat", "Navsari", "Bardoli"],
            "Vadodara":  ["Vadodara", "Anand", "Nadiad"],
        },
    }
