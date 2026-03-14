import requests
from datetime import datetime

NASA_URL = "https://power.larc.nasa.gov/api/temporal/monthly/point"

def get_historical_climate(lat: float, lon: float) -> dict:
    """
    Fetch last 12 months climate data from NASA POWER.
    NO API KEY needed — completely free US government data.
    Used for yield prediction accuracy.
    """
    year = datetime.now().year
    
    try:
        params = {
            "start":      year - 1,
            "end":        year,
            "latitude":   lat,
            "longitude":  lon,
            "community":  "ag",
            "parameters": "PRECTOTCORR,T2M,RH2M",
            "format":     "json",
            "header":     "true",
            "time-standard": "lst"
        }

        resp = requests.get(NASA_URL, params=params, timeout=15)

        if resp.status_code == 200:
            data = resp.json()
            props = data["properties"]["parameter"]

            rainfall  = props.get("PRECTOTCORR", {})
            temp      = props.get("T2M", {})
            humidity  = props.get("RH2M", {})

            # Calculate averages
            rain_vals = [v for v in rainfall.values()
                         if v != -999]
            temp_vals = [v for v in temp.values()
                         if v != -999]

            return {
                "annual_rainfall_mm": round(sum(rain_vals)*30, 1),
                "avg_temp_c":         round(sum(temp_vals)/len(temp_vals)
                                            if temp_vals else 25, 1),
                "monthly_rainfall":   rainfall,
                "monthly_temp":       temp,
                "monthly_humidity":   humidity,
                "data_year":          year,
                "source":             "nasa_power_live",
                "lat":                lat,
                "lon":                lon,
            }

    except Exception as e:
        print(f"[NASA] Error: {e}")

    # Demo fallback
    return {
        "annual_rainfall_mm": 850,
        "avg_temp_c":         28.5,
        "monthly_rainfall":   {},
        "monthly_temp":       {},
        "monthly_humidity":   {},
        "source":             "demo",
    }
