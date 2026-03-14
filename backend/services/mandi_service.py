import requests

MANDI_KEY = "579b464db66ec23bdd000001802685514eaf4b1c527e95dd13897a53"
MANDI_URL = "https://api.data.gov.in/resource/9ef84268-d588-465a-a308-a864a43d0070"

# MSP 2024-25 (Government Minimum Support Price)
MSP_PRICES = {
    "Wheat":      2275,
    "Rice":       2300,
    "Maize":      2090,
    "Cotton":     7121,
    "Soybean":    4892,
    "Groundnut":  6783,
    "Potato":     600,
    "Tomato":     800,
    "Onion":      1050,
}

CROP_MAP = {
    "Wheat": "Wheat", "Rice": "Rice", "Maize": "Maize(White)",
    "Cotton": "Cotton", "Soybean": "Soya bean",
    "Potato": "Potato", "Tomato": "Tomato", "Onion": "Onion",
}

def get_mandi_prices(crop: str,
                     state: str = "Maharashtra") -> dict:
    """
    Fetch live mandi prices from data.gov.in AGMARKNET.
    Returns prices + MSP comparison + selling advice.
    """
    commodity = CROP_MAP.get(crop, crop)

    try:
        resp = requests.get(MANDI_URL, params={
            "api-key":              MANDI_KEY,
            "format":               "json",
            "limit":                10,
            "filters[commodity]":   commodity,
            "filters[state]":       state,
        }, timeout=10)

        if resp.status_code == 200:
            data    = resp.json()
            records = data.get("records", [])

            if records:
                prices = []
                for r in records:
                    try:
                        prices.append({
                            "market":       r.get("market", ""),
                            "district":     r.get("district", ""),
                            "min_price":    float(r.get("min_price", 0)),
                            "max_price":    float(r.get("max_price", 0)),
                            "modal_price":  float(r.get("modal_price", 0)),
                            "arrival_date": r.get("arrival_date", ""),
                        })
                    except:
                        continue

                if prices:
                    avg = round(sum(p["modal_price"]
                                    for p in prices) / len(prices))
                    msp = MSP_PRICES.get(crop, 0)

                    return {
                        "crop":          crop,
                        "state":         state,
                        "prices":        prices,
                        "average_modal": avg,
                        "msp":           msp,
                        "vs_msp":        avg - msp if msp else 0,
                        "advice":        _selling_advice(crop, avg, msp),
                        "total_markets": len(prices),
                        "source":        "data_gov_in_live",
                    }

    except Exception as e:
        print(f"[MANDI] Error: {e}")

    return _demo_mandi(crop)

def _selling_advice(crop, modal, msp) -> str:
    if not msp:
        return f"Aaj ki average price ₹{modal:,}/quintal hai."
    diff = modal - msp
    if diff > 200:
        return (f"✅ Rate MSP se ₹{diff:,} zyada! Abhi bechna faaydemand hai.")
    elif diff >= 0:
        return (f"⚠️ Rate MSP ke karib hai (₹{abs(diff):,} upar). "
                f"Thoda intezar kar sakte hain.")
    else:
        return (f"❌ Rate MSP se ₹{abs(diff):,} kam. "
                f"Sarkar ke MSP kendra mein bechein ya ruko.")

def _demo_mandi(crop) -> dict:
    demo = {"Wheat":2280,"Rice":2180,"Maize":1890,
            "Cotton":6850,"Soybean":4650,"Potato":1200}
    modal = demo.get(crop, 2000)
    msp   = MSP_PRICES.get(crop, 0)
    return {
        "crop": crop, "state": "Maharashtra",
        "prices": [
            {"market":"Nagpur APMC","modal_price":modal,
             "min_price":modal-150,"max_price":modal+200},
        ],
        "average_modal": modal, "msp": msp,
        "vs_msp": modal - msp if msp else 0,
        "advice": _selling_advice(crop, modal, msp),
        "source": "demo",
    }

fetch_mandi_prices = get_mandi_prices
