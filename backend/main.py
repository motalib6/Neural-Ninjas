from fastapi import FastAPI, UploadFile, File, HTTPException, Query, Depends, Form
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from sqlalchemy.orm import Session
from services.ai_service import ai_service
from services import agri_external_services
from datetime import datetime
import os
import json
from typing import Optional, List

# Database Imports
import models, schemas, crud
from database import SessionLocal, engine

models.Base.metadata.create_all(bind=engine)

app = FastAPI(
    title="AgriScan AI Backend",
    description="Precision Agriculture API for Drone Analysis with External API Integrations",
    version="2.0.0",
    docs_url="/docs",
    redoc_url="/redoc"
)

# CORS Configuration
origins = [
    "http://localhost:5173",
    "http://localhost:5174",
    "http://localhost:3000",
    "*"
]

app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

os.makedirs("static/scans", exist_ok=True)
app.mount("/static", StaticFiles(directory="static"), name="static")

os.makedirs("temp", exist_ok=True)
app.mount("/temp", StaticFiles(directory="temp"), name="temp")

# Dependency
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

@app.get("/")
async def root():
    return {"message": "AgriScan AI API is running with SQLite Database!"}

@app.post("/api/v1/scan/upload")
async def upload_scan(
    file: UploadFile = File(...),
    user_name: str = Query("Farmer", description="Name of the user"),
    lang: str = Query("en", description="Language for action plan"),
    lat: float = Query(20.296, description="GPS Latitude"),
    lon: float = Query(85.824, description="GPS Longitude"),
    crop_type: str = Query("auto", description="Crop type: auto | rice | corn | plant"),
    db: Session = Depends(get_db)
):
    if not file.content_type.startswith("image/"):
        print(f"[ERROR] Invalid content type: {file.content_type}")
        raise HTTPException(status_code=400, detail="File must be an image")
    
    print(f"[INFO] Upload started: {file.filename} by {user_name} crop={crop_type}")
    os.makedirs("temp", exist_ok=True)
    
    try:
        file_location = f"temp/{file.filename}"
        with open(file_location, "wb+") as file_object:
            file_object.write(await file.read())
            
        # 1. Run AI Analysis
        result = await ai_service.analyze_image(
            file_location, user_name=user_name, lat=lat, lon=lon, crop_type=crop_type
        )
        
        # 2. Save to Database
        scan_create = schemas.ScanCreate(
            image_path=file_location,
            user_name=user_name,
            location_lat=lat,
            location_lon=lon
        )
        
        result_create = schemas.ScanResultCreate(
            health_score=float(result.get('health_score', 0)),
            yield_prediction=result.get('yield_forecast', {}).get('value', "Unknown"),
            pest_detected_count=int(result.get('pest_count', 0)),
            weather_temp=result.get('weather_temp'),
            weather_humidity=result.get('weather_humidity'),
            weather_desc=result.get('weather_desc'),
            n_level=result.get('n_level', "Optimal"),
            p_level=result.get('p_level', "Optimal"),
            k_level=result.get('k_level', "Optimal"),
            raw_json_output=result
        )
        
        db_scan = crud.create_scan_entry(db, scan_create, result_create)
        
        # 3. Translation Logic for Response
        if lang == 'hi':
            translated_actions = []
            for action in result.get('action_plan', []):
                if "Nitrogen" in action:
                    translated_actions.append("ज़ोन ए में नाइट्रोजन उर्वरक डालें")
                elif "Pest" in action:
                    translated_actions.append("कीटों का पता चला: तुरंत कीटनाशक का छिड़काव करें")
                elif "Irrigation" in action:
                    translated_actions.append("नियमित सिंचाई बनाए रखें")
                else:
                    translated_actions.append(action)
            result['action_plan'] = translated_actions
            
        # Add DB ID to response for tracking
        result['db_id'] = db_scan.id
            
        return result
    except Exception as e:
        print(f"Error processing image: {e}")
        raise HTTPException(status_code=500, detail="AI Processing Failed")

# ============================================================================
# UNIFIED /analyze ENDPOINT  (Flutter / React Native / Demo-ready)
# Matches the simple Flask API design requested — 1 POST, full output
# ============================================================================
@app.post("/analyze", tags=["Analyze"])
async def analyze(
    image: UploadFile = File(...),
    lat:   float = Form(28.6139,  description="GPS Latitude"),
    lon:   float = Form(77.2090,  description="GPS Longitude"),
    name:  str   = Form("Farmer", description="Farmer name"),
    lang:  str   = Form("en",     description="Response language (en/hi)"),
    crop_type: str = Form("auto", description="Crop type: auto | rice | corn | plant"),
):
    """
    **Full AgriScan Pipeline — single endpoint for app integration**

    Steps executed:
      1. YOLOv8 pest detection
      2. OpenCV chlorophyll health score (green/yellow pixel ratio)
      3. OpenWeatherMap real weather call (lat/lon)
      4. NPK Decision Engine (deterministic logic)
      5. FarmVibes yield prediction (Base × modifiers)

    Accepts multipart/form-data with `image` file + `lat`, `lon`, `name`.
    """
    if not image.content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail="File must be an image")

    os.makedirs("temp", exist_ok=True)
    temp_path = f"temp/analyze_{image.filename}"

    try:
        with open(temp_path, "wb+") as f:
            f.write(await image.read())

        result = await ai_service.analyze_image(
            temp_path, user_name=name, lat=lat, lon=lon, crop_type=crop_type
        )

        # Build clean unified response
        response = {
            "farmer_name":    name,
            "health_score":   result["health_score"],
            "chlorophyll_pct": result.get("chlorophyll_pct", 0),
            "stress_pct":      result.get("stress_pct", 0),
            "weather": {
                "temp":        result["weather_temp"],
                "humidity":    result["weather_humidity"],
                "rain":        result.get("weather_rain", False),
                "description": result.get("weather_desc", ""),
            },
            "npk_analysis": {
                "nitrogen":    result["n_level"],
                "n_action":    result["n_action"],
                "potassium":   result["k_level"],
                "k_action":    result["k_action"],
                "phosphorus":  result.get("p_level", "Adequate"),
                "p_action":    result.get("p_action", ""),
            },
            "yield_prediction": {
                "value":    result["yield_forecast"]["value"],
                "trend":    result["yield_forecast"]["trend"],
                "formula":  result.get("yield_formula", ""),
                "modifiers": result.get("yield_modifiers", {}),
            },
            "pest_detections": result.get("pest_detections", []),
            "pest_count":      result.get("pest_count", 0),
            "diagnosis":       result.get("diagnosis", ""),
            "remedy_chemical": result.get("remedy_chemical", ""),
            "remedy_organic":  result.get("remedy_organic", ""),
            "advisory_text":   result.get("advisory_text", ""),
            "demo_narrative":  result.get("demo_narrative", ""),
            "timestamp":       str(datetime.now()),
            "gps":             {"lat": lat, "lon": lon},
        }

        # Hindi translation pass
        if lang == "hi" and result.get("n_level") == "Low":
            response["npk_analysis"]["n_action"] = (
                "ज़ोन ए में नाइट्रोजन उर्वरक डालें — Urea 46% @ 15 kg/acre 3 दिन में"
            )

        return JSONResponse(content=response)

    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Analysis failed: {str(e)}")
    finally:
        if os.path.exists(temp_path):
            os.remove(temp_path)


@app.get("/api/v1/scans")
async def get_scans(skip: int = 0, limit: int = 10, db: Session = Depends(get_db)):
    scans = db.query(models.Scan).order_by(models.Scan.timestamp.desc()).offset(skip).limit(limit).all()
    # Ensure nested relationships are loaded if needed, but Pydantic orm_mode handles lazy access mostly.
    return scans

@app.get("/api/v1/dashboard/stats")
async def get_dashboard_stats():
    return ai_service.get_dashboard_stats()

@app.get("/api/v1/map/layers/{scan_id}")
async def get_map_layers(scan_id: str):
    return {
        "rgb_url": "https://images.unsplash.com/photo-1625246333195-5848c4281413?q=80&w=1000&auto=format&fit=crop",
        "ndvi_url": "https://upload.wikimedia.org/wikipedia/commons/thumb/1/18/NDVI_map.jpg/640px-NDVI_map.jpg", 
        "pest_map_url": "https://images.unsplash.com/photo-1599596818167-937d2b23a525"
    }

@app.get("/video_feed")
async def video_feed(file_path: str = None):
    from fastapi.responses import StreamingResponse
    
    # Default simulation video if none provided
    # In a real scenario, this would come from the database or an upload
    if not file_path:
        # Check if we have a demo video, otherwise fail gracefully
        file_path = "static/demo_simulation.mp4" 
        if not os.path.exists(file_path):
             return JSONResponse(status_code=404, content={"message": "No video source available for simulation."})

    return StreamingResponse(
        ai_service.generate_video_stream(file_path), 
        media_type="multipart/x-mixed-replace; boundary=frame"
    )

@app.post("/api/v1/chat", response_model=schemas.ChatResponse)
async def chat_with_agriscan(request: schemas.ChatRequest):
    """
    Mode 2: Kisan Chatbot for Q&A
    """
    return ai_service.chat_with_kisan(request.query)


# ============================================================================
# EXTERNAL API INTEGRATION ROUTES
# ============================================================================

@app.post("/analyze/pest", tags=["External APIs"])
async def analyze_pest(file: UploadFile = File(...)):
    """
    **Pest & Disease Detection (Roboflow)**
    
    Upload a crop/plant image to detect pests and diseases using AI.
    
    - **file**: Image file (JPEG, PNG) of the crop/plant
    - **Returns**: List of detected pests/diseases with confidence scores and bounding boxes
    
    Example Response:
    ```json
    {
        "status": "success",
        "predictions": [
            {"class": "Aphid", "confidence": 87.5, "bounding_box": {...}}
        ],
        "total_detections": 1
    }
    ```
    """
    if not file.content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail="File must be an image (JPEG, PNG)")
    
    # Save the uploaded file temporarily
    os.makedirs("temp", exist_ok=True)
    temp_path = f"temp/pest_{file.filename}"
    
    try:
        with open(temp_path, "wb+") as temp_file:
            content = await file.read()
            temp_file.write(content)
        
        # Call the Roboflow pest detection service
        result = await agri_external_services.detect_pest(temp_path)
        
        return JSONResponse(content=result)
        
    except Exception as e:
        raise HTTPException(
            status_code=500, 
            detail=f"Pest detection failed: {str(e)}"
        )
    finally:
        # Clean up temp file
        if os.path.exists(temp_path):
            os.remove(temp_path)


@app.post("/analyze/plant", tags=["External APIs"])
async def analyze_plant(
    file: UploadFile = File(...),
    organs: Optional[str] = Query(
        "auto", 
        description="Plant organs visible in image (comma-separated): leaf, flower, fruit, bark, auto"
    )
):
    """
    **Plant Identification (PlantNet)**
    
    Upload an image to identify the plant species using PlantNet AI.
    
    - **file**: Image file (JPEG, PNG) of the plant
    - **organs**: Which plant parts are visible (helps improve accuracy)
    - **Returns**: Top matching plant species with scientific names and confidence scores
    
    Example Response:
    ```json
    {
        "status": "success",
        "best_match": {
            "scientific_name": "Oryza sativa",
            "common_names": ["Rice", "Asian Rice"],
            "confidence_score": 92.5
        },
        "all_matches": [...]
    }
    ```
    """
    if not file.content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail="File must be an image (JPEG, PNG)")
    
    # Save the uploaded file temporarily
    os.makedirs("temp", exist_ok=True)
    temp_path = f"temp/plant_{file.filename}"
    
    try:
        with open(temp_path, "wb+") as temp_file:
            content = await file.read()
            temp_file.write(content)
        
        # Parse organs parameter
        organs_list = [o.strip() for o in organs.split(",")] if organs else ["auto"]
        
        # Call the PlantNet identification service
        result = await agri_external_services.identify_plant(temp_path, organs=organs_list)
        
        return JSONResponse(content=result)
        
    except Exception as e:
        raise HTTPException(
            status_code=500, 
            detail=f"Plant identification failed: {str(e)}"
        )
    finally:
        # Clean up temp file
        if os.path.exists(temp_path):
            os.remove(temp_path)


@app.get("/yield/weather", tags=["External APIs"])
async def get_yield_weather(
    lat: float = Query(..., description="Latitude of the location", ge=-90, le=90),
    lon: float = Query(..., description="Longitude of the location", ge=-180, le=180)
):
    """
    **Yield Prediction Weather Data (NASA POWER API)**
    
    Fetch historical weather data for agricultural yield prediction.
    
    - **lat**: Latitude (e.g., 20.296 for Bhubaneswar)
    - **lon**: Longitude (e.g., 85.824 for Bhubaneswar)
    - **Returns**: Monthly data for humidity, temperature, and precipitation (2024-2025)
    
    Example Response:
    ```json
    {
        "status": "success",
        "location": {"latitude": 20.296, "longitude": 85.824},
        "data": {
            "humidity": {"avg": 12.5, "monthly_values": {...}},
            "temperature": {"avg": 28.3, "monthly_values": {...}},
            "precipitation": {"avg": 4.2, "monthly_values": {...}}
        },
        "yield_prediction_factors": {...}
    }
    ```
    """
    try:
        result = await agri_external_services.get_historical_weather(lat, lon)
        return JSONResponse(content=result)
        
    except Exception as e:
        raise HTTPException(
            status_code=500,
            detail=f"Weather data fetch failed: {str(e)}"
        )


@app.get("/soil/info", tags=["External APIs"])
async def get_soil_info(
    lat: float = Query(..., description="Latitude of the location", ge=-90, le=90),
    lon: float = Query(..., description="Longitude of the location", ge=-180, le=180)
):
    """
    **Soil Survey Data (USDA API)**
    
    Fetch soil composition and properties for a specific location.
    
    - **lat**: Latitude
    - **lon**: Longitude
    - **Returns**: Soil type, drainage class, organic matter, and farming recommendations
    
    Example Response:
    ```json
    {
        "status": "success",
        "location": {"latitude": 35.0, "longitude": -80.0},
        "soil_map_units": [...],
        "detailed_properties": {
            "component_name": "Cecil",
            "drainage_class": "Well drained"
        },
        "recommendations": [...]
    }
    ```
    """
    try:
        result = await agri_external_services.get_soil_data(lat, lon)
        return JSONResponse(content=result)
        
    except Exception as e:
        raise HTTPException(
            status_code=500,
            detail=f"Soil data fetch failed: {str(e)}"
        )


@app.get("/api/v1/external/health", tags=["External APIs"])
async def check_external_apis_health():
    """
    **Health Check for External APIs**
    
    Check the availability status of all external API services.
    Useful for monitoring and debugging connectivity issues.
    """
    result = await agri_external_services.health_check()
    return JSONResponse(content=result)


# ============================================================================
# STANDALONE YIELD PREDICTION ENDPOINT
# ============================================================================
@app.post("/api/v1/yield", tags=["Yield"])
async def predict_yield_endpoint(
    crop: str = Query("Rice", description="Crop name (Rice, Wheat, Maize, ...)"),
    state: str = Query("Uttar Pradesh", description="Indian state name"),
    season: str = Query("Kharif     ", description="Season (Kharif / Rabi / Whole Year)"),
    area: float = Query(1.0, description="Area in hectares"),
    annual_rainfall: float = Query(1000.0, description="Annual rainfall in mm"),
    fertilizer: float = Query(100.0, description="Fertilizer used (kg/ha)"),
    pesticide: float = Query(10.0, description="Pesticide used (kg/ha)"),
):
    """
    **ML Crop Yield Prediction**

    Predicts crop yield (tons/hectare) using a RandomForest model trained on
    19,577 rows of Indian state crop yield data (R²=0.91, MAE=10.18).

    Supports 55 crops across 30 Indian states and 6 growing seasons.
    """
    try:
        from services.yield_model import predict_yield
        prediction = predict_yield(
            crop=crop,
            state=state,
            season=season,
            area_ha=area,
            rainfall_mm=annual_rainfall,
            fertilizer_kg=fertilizer,
            pesticide_kg=pesticide,
        )
        return {
            "crop": prediction.get("crop", crop),
            "state": prediction.get("state", state),
            "season": str(prediction.get("season", season)).strip(),
            "area_ha": area,
            "predicted_yield_tons_ha": prediction.get("predicted_yield", 0.0),
            "estimated_total_tons": round(prediction.get("predicted_yield", 0.0) * area, 2),
            "confidence": prediction.get("confidence", "Unknown"),
            "model_r2": prediction.get("model_r2", None),
            "advisory": prediction.get("advisory", ""),
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Yield prediction failed: {str(e)}")


# ============================================================================
# STANDALONE NPK / VISUAL NUTRIENT DEFICIENCY ENDPOINT
# ============================================================================
@app.post("/api/v1/npk", tags=["NPK"])
async def npk_analysis(file: UploadFile = File(...)):
    """
    **Visual NPK Deficiency Analysis**

    Accepts a leaf/crop image and returns nutrient deficiency assessment
    using OpenCV HSV colour-space analysis.

    Detects: Nitrogen (N), Phosphorus (P), Potassium (K),
             Iron (Fe), Magnesium (Mg), Zinc (Zn) deficiencies.
    """
    if not file.content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail="File must be an image")

    os.makedirs("temp", exist_ok=True)
    temp_path = f"temp/npk_{file.filename}"
    try:
        with open(temp_path, "wb+") as f:
            f.write(await file.read())
        from services.npk_hsv_detector import detect_nutrient_deficiency
        result = detect_nutrient_deficiency(temp_path)
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"NPK analysis failed: {str(e)}")
    finally:
        if os.path.exists(temp_path):
            os.remove(temp_path)


if __name__ == "__main__":
    import uvicorn
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)

