import requests

SOIL_URL = "https://rest.isric.org/soilgrids/v2.0/properties/query"

SOIL_PROPERTIES = [
    "phh2o",      # Soil pH
    "soc",        # Organic carbon
    "clay",       # Clay %
    "sand",       # Sand %
    "silt",       # Silt %
    "bdod",       # Bulk density
    "nitrogen",   # Total nitrogen
    "ocd",        # Organic carbon density
]

def get_soil_data(lat: float, lon: float) -> dict:
    """
    Fetch real soil properties from SoilGrids (ISRIC).
    No API key needed — free international soil database.
    
    Returns soil data at 0-5cm, 5-15cm, 15-30cm depth.
    """
    try:
        params = {
            "lat":   lat,
            "lon":   lon,
            "property": SOIL_PROPERTIES,
            "depth": ["0-5cm", "5-15cm", "15-30cm"],
            "value": ["mean"],
        }

        resp = requests.get(SOIL_URL, params=params, timeout=15)

        if resp.status_code == 200:
            data = resp.json()
            layers = data.get("properties", {}).get("layers", [])

            result = {}
            for layer in layers:
                name = layer["name"]
                depths = layer.get("depths", [])
                if depths:
                    # Get top layer (0-5cm) mean value
                    raw_val = depths[0]["values"].get("mean")

                    # Convert units (SoilGrids uses raw units)
                    if name == "phh2o" and raw_val:
                        result["soil_ph"] = round(raw_val / 10, 1)
                    elif name == "soc" and raw_val:
                        result["organic_carbon"] = round(raw_val / 10, 2)
                    elif name == "clay" and raw_val:
                        result["clay_pct"] = round(raw_val / 10, 1)
                    elif name == "sand" and raw_val:
                        result["sand_pct"] = round(raw_val / 10, 1)
                    elif name == "silt" and raw_val:
                        result["silt_pct"] = round(raw_val / 10, 1)
                    elif name == "bdod" and raw_val:
                        result["bulk_density"] = round(raw_val / 100, 2)
                    elif name == "nitrogen" and raw_val:
                        result["soil_nitrogen"] = round(raw_val / 100, 2)

            # Determine soil type from texture
            clay = result.get("clay_pct", 30)
            sand = result.get("sand_pct", 40)
            result["soil_type"] = _classify_soil(clay, sand)

            # Soil health score
            ph = result.get("soil_ph", 6.5)
            oc = result.get("organic_carbon", 1.0)
            result["soil_health_score"] = _calc_soil_health(ph, oc, clay)

            result["source"] = "soilgrids_live"
            result["lat"]    = lat
            result["lon"]    = lon

            print(f"[SOIL] ✅ pH:{result.get('soil_ph')} "
                  f"OC:{result.get('organic_carbon')} "
                  f"Type:{result.get('soil_type')}")
            return result

    except Exception as e:
        print(f"[SOIL] Error: {e}")

    # Demo fallback
    return {
        "soil_ph":           6.8,
        "organic_carbon":    1.2,
        "clay_pct":          32.0,
        "sand_pct":          38.0,
        "silt_pct":          30.0,
        "bulk_density":      1.35,
        "soil_nitrogen":     0.12,
        "soil_type":         "Loamy",
        "soil_health_score": 72,
        "source":            "demo",
    }

def _classify_soil(clay: float, sand: float) -> str:
    if clay > 40:    return "Clay"
    elif sand > 70:  return "Sandy"
    elif clay > 25:  return "Clay Loam"
    else:            return "Loamy"

def _calc_soil_health(ph, oc, clay) -> int:
    score = 50
    # pH 6-7 is ideal
    if 6.0 <= ph <= 7.0:  score += 20
    elif 5.5 <= ph <= 7.5: score += 10
    # Organic carbon
    if oc > 2.0:   score += 20
    elif oc > 1.0: score += 10
    # Clay (moderate is good)
    if 20 <= clay <= 40: score += 10
    return min(score, 100)
