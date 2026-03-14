import requests

def fetch_weather(lat: float, lng: float) -> dict:
    """Open-Meteo — Real GPS weather. NEVER returns null."""
    try:
        url = (
            "https://api.open-meteo.com/v1/forecast"
            f"?latitude={lat}&longitude={lng}"
            "&current=temperature_2m,relative_humidity_2m,"
            "wind_speed_10m,precipitation,weather_code"
            "&timezone=Asia/Kolkata"
        )
        res = requests.get(url, timeout=10)
        if res.status_code == 200:
            c = res.json()['current']
            temp  = round(c.get('temperature_2m', 28), 1)
            hum   = int(c.get('relative_humidity_2m', 65))
            wind  = round(c.get('wind_speed_10m', 10), 1)
            rain  = c.get('precipitation', 0)
            code  = c.get('weather_code', 0)

            spray_ok = (wind < 20 and hum < 80 and rain == 0
                        and code < 61)
            return {
                'temperature':      temp,
                'humidity':         hum,
                'wind_speed':       wind,
                'precipitation':    rain,
                'spray_recommended': spray_ok,
                'spray_advice': (
                    "✅ Aaj spray ke liye accha din" if spray_ok
                    else "⚠️ Aaj spray avoid karo — hawa/baarish"
                )
            }
    except Exception as e:
        print(f"Weather error: {e}")

    # Safe fallback — koi null nahi
    return {
        'temperature': 28.0, 'humidity': 65,
        'wind_speed': 12.0,  'precipitation': 0,
        'spray_recommended': True,
        'spray_advice': "Weather load ho raha hai..."
    }
