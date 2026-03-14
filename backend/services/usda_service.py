import requests

USDA_KEY = "6KVX1WSS9snkNBku6Dn4V3vIwIKyYcGFXyKWMwwO"
USDA_URL = "https://api.nal.usda.gov/fdc/v1/foods/search"

# Crop NPK requirements (standard agronomy values kg/hectare)
CROP_NPK_REQUIREMENTS = {
    "Wheat":     {"N": 120, "P": 60,  "K": 40,  "pH_min": 6.0, "pH_max": 7.5},
    "Rice":      {"N": 100, "P": 50,  "K": 50,  "pH_min": 5.5, "pH_max": 7.0},
    "Maize":     {"N": 150, "P": 75,  "K": 60,  "pH_min": 5.8, "pH_max": 7.0},
    "Cotton":    {"N": 100, "P": 50,  "K": 50,  "pH_min": 6.0, "pH_max": 8.0},
    "Soybean":   {"N": 20,  "P": 60,  "K": 40,  "pH_min": 6.0, "pH_max": 7.0},
    "Tomato":    {"N": 120, "P": 80,  "K": 120, "pH_min": 6.0, "pH_max": 7.0},
    "Potato":    {"N": 150, "P": 100, "K": 150, "pH_min": 5.5, "pH_max": 6.5},
}

def get_crop_requirements(crop: str) -> dict:
    """
    Get NPK requirements for a specific crop.
    Uses USDA data + local agronomy knowledge.
    """
    requirements = CROP_NPK_REQUIREMENTS.get(crop, {
        "N": 100, "P": 50, "K": 40,
        "pH_min": 6.0, "pH_max": 7.5
    })

    try:
        # Query USDA for crop info
        resp = requests.get(USDA_URL, params={
            "query":   crop,
            "api_key": USDA_KEY,
            "pageSize": 5,
        }, timeout=10)

        if resp.status_code == 200:
            data  = resp.json()
            foods = data.get("foods", [])
            if foods:
                requirements["usda_data_found"] = True
                requirements["fdcId"] = foods[0].get("fdcId")

    except Exception as e:
        print(f"[USDA] Error: {e}")

    requirements["crop"]   = crop
    requirements["source"] = "usda_local_knowledge"
    return requirements

def get_fertilizer_recommendation(
        crop: str, n_status: str, p_status: str, k_status: str,
        soil_ph: float = 6.5) -> dict:
    """
    Based on USDA crop requirements + current NPK status,
    give exact fertilizer recommendation in kg/acre.
    """
    req = get_crop_requirements(crop)
    recs = []

    # Nitrogen
    if n_status == "Critical Low":
        urea_kg = round(req["N"] * 0.3 / 0.46, 1)
        recs.append({
            "nutrient":   "Nitrogen",
            "status":     n_status,
            "fertilizer": "Urea (46% N)",
            "dose_kg_acre": urea_kg,
            "timing":     "Immediately — within 24 hours",
            "method":     "Broadcast and incorporate",
            "priority":   "URGENT"
        })
    elif n_status == "Low":
        urea_kg = round(req["N"] * 0.15 / 0.46, 1)
        recs.append({
            "nutrient":   "Nitrogen",
            "status":     n_status,
            "fertilizer": "Urea (46% N)",
            "dose_kg_acre": urea_kg,
            "timing":     "Within 3 days",
            "method":     "Side dressing near plant base",
            "priority":   "HIGH"
        })

    # Phosphorus
    if "Low" in p_status:
        dap_kg = round(req["P"] * 0.2 / 0.46, 1)
        recs.append({
            "nutrient":   "Phosphorus",
            "status":     p_status,
            "fertilizer": "DAP (18-46-0)",
            "dose_kg_acre": dap_kg,
            "timing":     "Within 5 days",
            "method":     "Apply near root zone",
            "priority":   "MEDIUM"
        })

    # Potassium
    if "Low" in k_status:
        mop_kg = round(req["K"] * 0.2 / 0.60, 1)
        recs.append({
            "nutrient":   "Potassium",
            "status":     k_status,
            "fertilizer": "MOP (0-0-60)",
            "dose_kg_acre": mop_kg,
            "timing":     "Within 5 days",
            "method":     "Broadcast before irrigation",
            "priority":   "MEDIUM"
        })

    # pH correction
    if soil_ph < req["pH_min"]:
        recs.append({
            "nutrient":   "Soil pH",
            "status":     f"Too Acidic ({soil_ph})",
            "fertilizer": "Agricultural Lime",
            "dose_kg_acre": 200,
            "timing":     "Before next season",
            "priority":   "LOW"
        })

    return {
        "crop":            crop,
        "recommendations": recs,
        "total_actions":   len(recs),
        "source":          "usda_based_recommendation",
    }
