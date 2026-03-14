import requests, os

PN_KEY = "2b10fcztqki7dXP8xTIBLjXZI"
PN_URL = "https://my-api.plantnet.org/v2/identify/all"

def identify_plant(image_path: str) -> dict:
    """
    Identify plant species using PlantNet API.
    Useful for verifying crop type and getting botanical info.
    Free tier: 500 calls/day.
    """
    try:
        with open(image_path, "rb") as f:
            files = [("images", (os.path.basename(image_path),
                      f, "image/jpeg"))]
            params = {
                "api-key":       PN_KEY,
                "include-related-images": False,
                "no-reject":     False,
                "lang":          "en",
                "type":          "kt",
            }

            resp = requests.post(
                PN_URL, files=files, params=params, timeout=20
            )

        if resp.status_code == 200:
            data = resp.json()
            results = data.get("results", [])

            if results:
                best = results[0]
                species = best.get("species", {})

                return {
                    "plant_name":    species.get("scientificNameWithoutAuthor",
                                                  "Unknown"),
                    "common_names":  species.get("commonNames", []),
                    "family":        species.get("family", {}).get(
                                         "scientificNameWithoutAuthor", ""),
                    "confidence":    round(best.get("score", 0) * 100, 1),
                    "is_crop":       _is_agricultural_plant(
                                         species.get("commonNames", [])),
                    "source":        "plantnet_live",
                }

    except Exception as e:
        print(f"[PLANTNET] Error: {e}")

    return {
        "plant_name":    "Triticum aestivum",
        "common_names":  ["Wheat", "Common wheat"],
        "family":        "Poaceae",
        "confidence":    85.0,
        "is_crop":       True,
        "source":        "demo",
    }

def _is_agricultural_plant(common_names: list) -> bool:
    crops = ["wheat","rice","corn","maize","cotton",
             "tomato","potato","soybean","sugarcane"]
    names_lower = " ".join(common_names).lower()
    return any(c in names_lower for c in crops)
