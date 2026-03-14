"""
AgriScan - Crop Yield Prediction Model
=======================================
Trains Random Forest on Indian crop yield data and saves yield_model.pkl.

Features  : Crop, Season, State, Annual_Rainfall, Fertilizer, Pesticide, Area
Target    : Yield (hg/ha or tonnes/ha)

Usage:
    python backend/services/yield_model.py          # train & save
    python backend/services/yield_model.py predict  # test prediction
"""

import json
import logging
import pickle
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestRegressor, GradientBoostingRegressor
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import LabelEncoder
from sklearn.metrics import r2_score, mean_absolute_error

logger = logging.getLogger(__name__)

# ── Paths ──────────────────────────────────────────────────────────────────────
_HERE      = Path(__file__).parent
_ROOT      = _HERE.parent.parent
MODEL_DIR  = _ROOT / "backend" / "models"
MODEL_PATH = MODEL_DIR / "yield_model.pkl"
META_PATH  = MODEL_DIR / "yield_model_meta.json"

INDIAN_CSV = Path(r"C:\Users\91720\.cache\kagglehub\datasets\akshatgupta7"
                  r"\crop-yield-in-indian-states-dataset\versions\1\crop_yield.csv")
GLOBAL_CSV = Path(r"C:\Users\91720\.cache\kagglehub\datasets\patelris"
                  r"\crop-yield-prediction-dataset\versions\1\yield_df.csv")


# ── Encoders (kept in memory for prediction) ──────────────────────────────────
_le_crop    = LabelEncoder()
_le_season  = LabelEncoder()
_le_state   = LabelEncoder()
_model      = None
_meta: dict = {}


def _load_indian_data() -> pd.DataFrame:
    df = pd.read_csv(INDIAN_CSV)
    df = df.rename(columns={
        "Crop":            "crop",
        "Crop_Year":       "year",
        "Season":          "season",
        "State":           "state",
        "Area":            "area",
        "Annual_Rainfall": "rainfall",
        "Fertilizer":      "fertilizer",
        "Pesticide":       "pesticide",
        "Yield":           "yield",
    })
    df = df.dropna(subset=["yield","rainfall","fertilizer","pesticide","area"])
    df = df[df["yield"] > 0]
    # Cap extreme outliers (bad data entries — real crop yields are < 50 t/ha)
    df = df[df["yield"] <= 50]
    return df


def train_yield_model() -> dict:
    """Train Random Forest on Indian yield data; save model + meta."""
    MODEL_DIR.mkdir(parents=True, exist_ok=True)

    print("\n[→] Loading Indian crop yield dataset...")
    df = _load_indian_data()
    print(f"    Rows: {len(df):,}   Crops: {df['crop'].nunique()}   States: {df['state'].nunique()}")

    # ── Encode categorical features ───────────────────────────────────────────
    df["crop_enc"]   = _le_crop.fit_transform(df["crop"].astype(str))
    df["season_enc"] = _le_season.fit_transform(df["season"].fillna("Unknown").astype(str))
    df["state_enc"]  = _le_state.fit_transform(df["state"].astype(str))

    FEATURES = ["crop_enc", "season_enc", "state_enc",
                "area", "rainfall", "fertilizer", "pesticide"]
    TARGET   = "yield"

    X = df[FEATURES].values
    y = df[TARGET].values

    X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)

    # ── Train ─────────────────────────────────────────────────────────────────
    print("[→] Training Random Forest...")
    model = RandomForestRegressor(
        n_estimators=150,
        max_depth=20,
        min_samples_leaf=2,
        n_jobs=-1,
        random_state=42,
    )
    model.fit(X_train, y_train)

    # ── Evaluate ──────────────────────────────────────────────────────────────
    preds = model.predict(X_test)
    r2    = r2_score(y_test, preds)
    mae   = mean_absolute_error(y_test, preds)
    print(f"[✓] R² = {r2:.3f}   MAE = {mae:.3f}")

    # ── Save ──────────────────────────────────────────────────────────────────
    bundle = {
        "model":      model,
        "le_crop":    _le_crop,
        "le_season":  _le_season,
        "le_state":   _le_state,
        "features":   FEATURES,
    }
    with open(MODEL_PATH, "wb") as f:
        pickle.dump(bundle, f)

    meta = {
        "r2": round(r2, 4), "mae": round(mae, 4),
        "crops":   list(_le_crop.classes_),
        "seasons": list(_le_season.classes_),
        "states":  list(_le_state.classes_),
        "rows":    len(df),
    }
    META_PATH.write_text(json.dumps(meta, indent=2))

    print(f"[✓] Model saved → {MODEL_PATH}")
    print(f"[✓] Meta  saved → {META_PATH}")

    # Update globals
    global _model, _meta
    _model = model
    _meta  = meta

    return meta


def _ensure_model():
    """Load saved model if not loaded yet."""
    global _model, _meta, _le_crop, _le_season, _le_state
    if _model is not None:
        return
    if not MODEL_PATH.exists():
        logger.info("Yield model not found — training now...")
        train_yield_model()
        return
    with open(MODEL_PATH, "rb") as f:
        bundle = pickle.load(f)
    _model      = bundle["model"]
    _le_crop    = bundle["le_crop"]
    _le_season  = bundle["le_season"]
    _le_state   = bundle["le_state"]
    if META_PATH.exists():
        _meta = json.loads(META_PATH.read_text())


def predict_yield(
    crop: str,
    state: str,
    season: str = "Kharif",
    area_ha: float = 1.0,
    rainfall_mm: float = 1000.0,
    fertilizer_kg: float = 100.0,
    pesticide_kg: float = 10.0,
) -> dict:
    """
    Predict crop yield using the trained Random Forest model.

    Returns
    -------
    {
        "predicted_yield":  2.54,
        "unit":             "tonnes/ha",
        "confidence":       "High",
        "crop":             "Rice",
        "state":            "Punjab",
        "advisory":         "..."
    }
    """
    _ensure_model()

    known_crops   = list(_le_crop.classes_)
    known_seasons = list(_le_season.classes_)
    known_states  = list(_le_state.classes_)

    # Fuzzy match crop / state
    crop_match   = _fuzzy_match(crop,   known_crops)
    state_match  = _fuzzy_match(state,  known_states)
    season_match = _fuzzy_match(season, known_seasons) or known_seasons[0]

    crop_enc   = int(_le_crop.transform([crop_match])[0])
    state_enc  = int(_le_state.transform([state_match])[0])
    season_enc = int(_le_season.transform([season_match])[0])

    # Dataset stores *total* fertilizer/pesticide for the whole field, not per-ha
    total_fertilizer = fertilizer_kg * area_ha
    total_pesticide  = pesticide_kg  * area_ha

    X = np.array([[crop_enc, season_enc, state_enc,
                   area_ha, rainfall_mm, total_fertilizer, total_pesticide]])

    raw_yield = float(_model.predict(X)[0])

    # Dataset Yield is in tonnes/ha; clamp to realistic crop range (<= 50 t/ha)
    yield_t_ha = max(0.0, min(raw_yield, 50.0))

    r2 = _meta.get("r2", 0.0)
    confidence = "High" if r2 > 0.8 else "Moderate" if r2 > 0.6 else "Low"

    advisory = _yield_advisory(crop_match, yield_t_ha, rainfall_mm)

    return {
        "predicted_yield": round(yield_t_ha, 2),
        "unit":            "tonnes/ha",
        "confidence":      confidence,
        "model_r2":        round(r2, 3),
        "crop":            crop_match,
        "state":           state_match,
        "season":          season_match,
        "advisory":        advisory,
    }


def _fuzzy_match(query: str, options: list) -> str:
    """Case-insensitive substring match; fallback to first item."""
    q = query.lower().strip()
    for opt in options:
        if q == opt.lower():
            return opt
    for opt in options:
        if q in opt.lower() or opt.lower() in q:
            return opt
    return options[0]


def _yield_advisory(crop: str, yield_t: float, rainfall: float) -> str:
    tips = []
    if yield_t < 1.5:
        tips.append("Paidawar kam hai. Mitti jaanch (soil test) zaroor karwayein.")
    if rainfall < 600:
        tips.append("Paani ki kami ho sakti hai — drip irrigation use karein.")
    if rainfall > 2000:
        tips.append("Zyada baarish se pani jamne ka darr — drainage ka intezaam karein.")
    tips.append(f"{crop} ki behtar paidawar ke liye certified beej (HYV seeds) use karein.")
    return "  ".join(tips)


# ── CLI ───────────────────────────────────────────────────────────────────────
if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == "predict":
        res = predict_yield("Rice", "Punjab", "Kharif", rainfall_mm=1200, fertilizer_kg=150)
        print("\nSample Prediction:")
        for k, v in res.items():
            print(f"  {k:<22}: {v}")
    else:
        train_yield_model()
        print("\n--- Sample Predictions ---")
        for crop, state in [("Rice","Punjab"),("Wheat","Uttar Pradesh"),("Maize","Karnataka")]:
            r = predict_yield(crop, state, "Kharif")
            print(f"  {crop:<12} {state:<20} → {r['predicted_yield']} tonnes/ha  (conf: {r['confidence']})")
