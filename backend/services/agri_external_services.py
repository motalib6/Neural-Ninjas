"""
AgriScan AI - External Agricultural API Services
================================================
This module handles all external API integrations for:
- Pest & Disease Detection (Roboflow)
- Plant Identification (PlantNet)
- Yield Prediction Weather Data (NASA POWER API)
- Soil Data (USDA API)

Author: AgriScan AI Backend Team
"""

import httpx
import asyncio
import base64
import logging
import json
from typing import Optional, Dict, Any, Tuple
from pathlib import Path

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# ============================================================================
# API CREDENTIALS (Hardcoded as per requirements)
# ============================================================================

# Roboflow - Pest & Disease Detection
ROBOFLOW_API_KEY = "rf_6mD59DdUZTavg16WJAEg9Ss1HfO2"
ROBOFLOW_BASE_URL = "https://detect.roboflow.com"
ROBOFLOW_MODEL_ID = "plant-disease-detection"  # You may need to update this
ROBOFLOW_MODEL_VERSION = "1"

# PlantNet - Plant Identification
PLANTNET_API_KEY = "2b10fcztqki7dXP8xTIBLjXZI"
PLANTNET_BASE_URL = "https://my-api.plantnet.org/v2/identify/all"

# NASA POWER API - Weather Data for Yield Prediction
NASA_POWER_BASE_URL = "https://power.larc.nasa.gov/api/temporal/monthly/point"

# USDA API - Soil Data
USDA_API_KEY = "6KVX1WSS9snkNBku6Dn4V3vIwIKyYcGFXyKWMwwO"
USDA_SOIL_BASE_URL = "https://SDMDataAccess.sc.egov.usda.gov/Tabular/post.rest"

# HTTP Client Configuration
TIMEOUT_SECONDS = 30.0


# ============================================================================
# PEST & DISEASE DETECTION (ROBOFLOW)
# ============================================================================

async def detect_pest(image_file_path: str) -> Dict[str, Any]:
    """
    Upload an image to Roboflow for pest and disease detection.
    
    Args:
        image_file_path: Path to the image file to analyze
        
    Returns:
        Dictionary containing detection results with:
        - predictions: List of detected pests/diseases with confidence scores
        - image_info: Image metadata
        - status: 'success' or 'error'
    """
    try:
        # Read and encode the image
        image_path = Path(image_file_path)
        if not image_path.exists():
            return {
                "status": "error",
                "message": f"Image file not found: {image_file_path}",
                "predictions": []
            }
        
        with open(image_path, "rb") as img_file:
            image_data = img_file.read()
        
        # Base64 encode the image
        image_base64 = base64.b64encode(image_data).decode("utf-8")
        
        # Construct the API URL
        api_url = f"{ROBOFLOW_BASE_URL}/{ROBOFLOW_MODEL_ID}/{ROBOFLOW_MODEL_VERSION}"
        
        params = {
            "api_key": ROBOFLOW_API_KEY,
            "confidence": 40,  # Minimum confidence threshold
            "overlap": 30,     # Overlap threshold for NMS
        }
        
        headers = {
            "Content-Type": "application/x-www-form-urlencoded"
        }
        
        async with httpx.AsyncClient(timeout=TIMEOUT_SECONDS) as client:
            response = await client.post(
                api_url,
                params=params,
                data=image_base64,
                headers=headers
            )
            
            if response.status_code == 200:
                result = response.json()
                
                # Format the response
                predictions = []
                for pred in result.get("predictions", []):
                    predictions.append({
                        "class": pred.get("class", "Unknown"),
                        "confidence": round(pred.get("confidence", 0) * 100, 2),
                        "bounding_box": {
                            "x": pred.get("x"),
                            "y": pred.get("y"),
                            "width": pred.get("width"),
                            "height": pred.get("height")
                        }
                    })
                
                return {
                    "status": "success",
                    "predictions": predictions,
                    "total_detections": len(predictions),
                    "image_dimensions": {
                        "width": result.get("image", {}).get("width"),
                        "height": result.get("image", {}).get("height")
                    },
                    "model_info": {
                        "model_id": ROBOFLOW_MODEL_ID,
                        "version": ROBOFLOW_MODEL_VERSION
                    }
                }
            else:
                logger.error(f"Roboflow API Error: {response.status_code} - {response.text}")
                return {
                    "status": "error",
                    "message": f"Roboflow API returned status {response.status_code}",
                    "predictions": [],
                    "fallback_data": _get_mock_pest_detection()
                }
                
    except httpx.TimeoutException:
        logger.error("Roboflow API request timed out")
        return {
            "status": "error",
            "message": "Request to pest detection service timed out. Please try again.",
            "predictions": [],
            "fallback_data": _get_mock_pest_detection()
        }
    except Exception as e:
        logger.error(f"Pest detection failed: {str(e)}")
        return {
            "status": "error",
            "message": f"Pest detection service unavailable: {str(e)}",
            "predictions": [],
            "fallback_data": _get_mock_pest_detection()
        }


def _get_mock_pest_detection() -> Dict[str, Any]:
    """Returns mock pest detection data for fallback scenarios"""
    return {
        "predictions": [
            {"class": "Aphid", "confidence": 87.5, "severity": "moderate"},
            {"class": "Leaf_Spot", "confidence": 72.3, "severity": "low"}
        ],
        "note": "This is simulated data - API was unavailable"
    }


# ============================================================================
# PLANT IDENTIFICATION (PLANTNET)
# ============================================================================

async def identify_plant(image_file_path: str, organs: list = None) -> Dict[str, Any]:
    """
    Send an image to PlantNet API for plant species identification.
    
    Args:
        image_file_path: Path to the image file to analyze
        organs: List of plant organs visible in image (e.g., ['leaf', 'flower', 'fruit'])
                Defaults to ['auto'] for automatic detection
        
    Returns:
        Dictionary containing:
        - species: List of possible plant species with confidence scores
        - common_names: Common names for the plant
        - status: 'success' or 'error'
    """
    if organs is None:
        organs = ["auto"]
    
    try:
        image_path = Path(image_file_path)
        if not image_path.exists():
            return {
                "status": "error",
                "message": f"Image file not found: {image_file_path}",
                "species": []
            }
        
        # Prepare the multipart form data
        files = {
            "images": (image_path.name, open(image_path, "rb"), "image/jpeg")
        }
        
        # API parameters
        params = {
            "api-key": PLANTNET_API_KEY,
            "include-related-images": "false",
            "no-reject": "false",
            "lang": "en"
        }
        
        # Add organs parameter
        data = {
            "organs": organs
        }
        
        async with httpx.AsyncClient(timeout=TIMEOUT_SECONDS) as client:
            response = await client.post(
                PLANTNET_BASE_URL,
                params=params,
                files=files,
                data=data
            )
            
            if response.status_code == 200:
                result = response.json()
                
                # Parse and format the results
                species_list = []
                for species in result.get("results", [])[:5]:  # Top 5 results
                    species_info = species.get("species", {})
                    species_list.append({
                        "scientific_name": species_info.get("scientificNameWithoutAuthor", "Unknown"),
                        "scientific_name_authorship": species_info.get("scientificNameAuthorship", ""),
                        "family": species_info.get("family", {}).get("scientificNameWithoutAuthor", "Unknown"),
                        "genus": species_info.get("genus", {}).get("scientificNameWithoutAuthor", "Unknown"),
                        "common_names": species_info.get("commonNames", []),
                        "confidence_score": round(species.get("score", 0) * 100, 2),
                        "gbif_id": species.get("gbif", {}).get("id")
                    })
                
                return {
                    "status": "success",
                    "best_match": species_list[0] if species_list else None,
                    "all_matches": species_list,
                    "total_results": len(result.get("results", [])),
                    "query_info": {
                        "organs_detected": result.get("query", {}).get("organs", []),
                        "project": result.get("query", {}).get("project", "all")
                    }
                }
            elif response.status_code == 404:
                return {
                    "status": "not_found",
                    "message": "No plant species could be identified from this image",
                    "species": [],
                    "suggestions": [
                        "Try uploading a clearer image",
                        "Focus on leaves, flowers, or fruits",
                        "Ensure good lighting in the photo"
                    ]
                }
            else:
                logger.error(f"PlantNet API Error: {response.status_code} - {response.text}")
                return {
                    "status": "error",
                    "message": f"PlantNet API returned status {response.status_code}",
                    "species": [],
                    "fallback_data": _get_mock_plant_identification()
                }
                
    except httpx.TimeoutException:
        logger.error("PlantNet API request timed out")
        return {
            "status": "error",
            "message": "Request to plant identification service timed out. Please try again.",
            "species": [],
            "fallback_data": _get_mock_plant_identification()
        }
    except Exception as e:
        logger.error(f"Plant identification failed: {str(e)}")
        return {
            "status": "error",
            "message": f"Plant identification service unavailable: {str(e)}",
            "species": [],
            "fallback_data": _get_mock_plant_identification()
        }


def _get_mock_plant_identification() -> Dict[str, Any]:
    """Returns mock plant identification data for fallback scenarios"""
    return {
        "best_match": {
            "scientific_name": "Oryza sativa",
            "family": "Poaceae",
            "common_names": ["Rice", "Asian Rice", "Paddy"],
            "confidence_score": 92.5
        },
        "note": "This is simulated data - API was unavailable"
    }


# ============================================================================
# YIELD PREDICTION WEATHER DATA (NASA POWER API)
# ============================================================================

async def get_historical_weather(lat: float, lon: float) -> Dict[str, Any]:
    """
    Fetch historical weather data from NASA POWER API for yield prediction.
    Combines data for Humidity (QV2M), Temperature (T2M), and Precipitation (PRECTOT).
    
    Args:
        lat: Latitude of the location
        lon: Longitude of the location
        
    Returns:
        Dictionary containing combined weather data with:
        - humidity_data: Monthly humidity values
        - temperature_data: Monthly temperature values
        - precipitation_data: Monthly precipitation values
        - summary_statistics: Aggregated statistics
    """
    try:
        # Parameters for NASA POWER API
        base_params = {
            "start": "2024",
            "end": "2025",
            "latitude": lat,
            "longitude": lon,
            "community": "re",  # Renewable Energy community
            "format": "json",
            "header": "true"
        }
        
        # Define the three parameters we need
        weather_params = ["QV2M", "T2M", "PRECTOTCORR"]  # NASA uses PRECTOTCORR instead of PRECTOT
        
        # Fetch all three parameters in a single request
        params = base_params.copy()
        params["parameters"] = ",".join(weather_params)
        
        async with httpx.AsyncClient(timeout=TIMEOUT_SECONDS) as client:
            response = await client.get(NASA_POWER_BASE_URL, params=params)
            
            if response.status_code == 200:
                result = response.json()
                
                # Extract the parameters data
                parameters = result.get("properties", {}).get("parameter", {})
                
                humidity_data = parameters.get("QV2M", {})
                temperature_data = parameters.get("T2M", {})
                precipitation_data = parameters.get("PRECTOTCORR", {})
                
                # Calculate summary statistics
                def calc_stats(data: dict) -> dict:
                    values = [v for v in data.values() if v is not None and v != -999]
                    if not values:
                        return {"avg": None, "min": None, "max": None}
                    return {
                        "avg": round(sum(values) / len(values), 2),
                        "min": round(min(values), 2),
                        "max": round(max(values), 2)
                    }
                
                return {
                    "status": "success",
                    "location": {
                        "latitude": lat,
                        "longitude": lon,
                        "elevation": result.get("geometry", {}).get("coordinates", [None, None, None])[2]
                    },
                    "time_range": {
                        "start": "2024",
                        "end": "2025"
                    },
                    "data": {
                        "humidity": {
                            "parameter_code": "QV2M",
                            "unit": "g/kg",
                            "description": "Specific Humidity at 2 Meters",
                            "monthly_values": humidity_data,
                            "statistics": calc_stats(humidity_data)
                        },
                        "temperature": {
                            "parameter_code": "T2M",
                            "unit": "°C",
                            "description": "Temperature at 2 Meters",
                            "monthly_values": temperature_data,
                            "statistics": calc_stats(temperature_data)
                        },
                        "precipitation": {
                            "parameter_code": "PRECTOTCORR",
                            "unit": "mm/day",
                            "description": "Precipitation Corrected",
                            "monthly_values": precipitation_data,
                            "statistics": calc_stats(precipitation_data)
                        }
                    },
                    "yield_prediction_factors": {
                        "optimal_temp_range": "20-30°C",
                        "humidity_assessment": _assess_humidity(calc_stats(humidity_data).get("avg")),
                        "precipitation_assessment": _assess_precipitation(calc_stats(precipitation_data).get("avg"))
                    }
                }
            else:
                logger.error(f"NASA POWER API Error: {response.status_code} - {response.text}")
                return {
                    "status": "error",
                    "message": f"NASA POWER API returned status {response.status_code}",
                    "fallback_data": _get_mock_weather_data(lat, lon)
                }
                
    except httpx.TimeoutException:
        logger.error("NASA POWER API request timed out")
        return {
            "status": "error",
            "message": "Request to weather data service timed out. Please try again.",
            "fallback_data": _get_mock_weather_data(lat, lon)
        }
    except Exception as e:
        logger.error(f"Historical weather fetch failed: {str(e)}")
        return {
            "status": "error",
            "message": f"Weather data service unavailable: {str(e)}",
            "fallback_data": _get_mock_weather_data(lat, lon)
        }


def _assess_humidity(avg_humidity: Optional[float]) -> str:
    """Assess humidity for crop growth"""
    if avg_humidity is None:
        return "Unknown"
    if avg_humidity < 5:
        return "Low - Consider irrigation"
    elif avg_humidity < 15:
        return "Optimal"
    else:
        return "High - Monitor for fungal diseases"


def _assess_precipitation(avg_precipitation: Optional[float]) -> str:
    """Assess precipitation for crop growth"""
    if avg_precipitation is None:
        return "Unknown"
    if avg_precipitation < 2:
        return "Low - Irrigation required"
    elif avg_precipitation < 10:
        return "Optimal"
    else:
        return "High - Ensure proper drainage"


def _get_mock_weather_data(lat: float, lon: float) -> Dict[str, Any]:
    """Returns mock weather data for fallback scenarios"""
    return {
        "location": {"latitude": lat, "longitude": lon},
        "data": {
            "humidity": {"avg": 12.5, "unit": "g/kg"},
            "temperature": {"avg": 26.3, "unit": "°C"},
            "precipitation": {"avg": 4.2, "unit": "mm/day"}
        },
        "note": "This is simulated data - API was unavailable"
    }


# ============================================================================
# SOIL DATA (USDA API)
# ============================================================================

async def get_soil_data(lat: float, lon: float) -> Dict[str, Any]:
    """
    Fetch soil survey data from USDA Soil Data Access API.
    
    Args:
        lat: Latitude of the location
        lon: Longitude of the location
        
    Returns:
        Dictionary containing soil properties including:
        - soil_type: Classification of soil
        - organic_matter: Organic matter content
        - ph_level: Soil pH
        - drainage_class: How well the soil drains
    """
    try:
        # Construct the SQL query for the USDA API
        # This query gets soil properties for the point location
        sql_query = f"""
        SELECT 
            musym, muname, mukey
        FROM mapunit 
        WHERE mukey IN (
            SELECT mukey FROM SDA_Get_Mukey_from_intersection_with_WktWgs84('POINT({lon} {lat})')
        )
        """
        
        # Alternative simpler point query
        point_query = {
            "format": "JSON",
            "query": f"""
                SELECT 
                    m.mukey, m.musym, m.muname
                FROM sacatalog sc
                INNER JOIN legend l ON sc.areasymbol = l.areasymbol
                INNER JOIN mapunit m ON l.lkey = m.lkey
                WHERE m.mukey IN (
                    SELECT * FROM SDA_Get_Mukey_from_intersection_with_WktWgs84('POINT({lon} {lat})')
                )
                """
        }
        
        headers = {
            "Content-Type": "application/json",
            "Accept": "application/json"
        }
        
        async with httpx.AsyncClient(timeout=TIMEOUT_SECONDS) as client:
            response = await client.post(
                USDA_SOIL_BASE_URL,
                json=point_query,
                headers=headers
            )
            
            if response.status_code == 200:
                result = response.json()
                
                # Parse the USDA response
                table_data = result.get("Table", [])
                
                if table_data and len(table_data) > 1:
                    # First row is headers, subsequent rows are data
                    headers_row = table_data[0]
                    data_rows = table_data[1:] if len(table_data) > 1 else []
                    
                    soil_units = []
                    for row in data_rows[:5]:  # Limit to 5 results
                        soil_units.append({
                            "map_unit_key": row[0] if len(row) > 0 else None,
                            "map_unit_symbol": row[1] if len(row) > 1 else None,
                            "map_unit_name": row[2] if len(row) > 2 else None
                        })
                    
                    # Fetch detailed soil properties for the first map unit
                    detailed_data = await _get_soil_properties(soil_units[0]["map_unit_key"]) if soil_units else {}
                    
                    return {
                        "status": "success",
                        "location": {
                            "latitude": lat,
                            "longitude": lon
                        },
                        "soil_map_units": soil_units,
                        "detailed_properties": detailed_data,
                        "recommendations": _get_soil_recommendations(detailed_data)
                    }
                else:
                    return {
                        "status": "no_data",
                        "message": "No soil data available for this location",
                        "location": {"latitude": lat, "longitude": lon},
                        "fallback_data": _get_mock_soil_data(lat, lon)
                    }
            else:
                logger.error(f"USDA API Error: {response.status_code} - {response.text}")
                return {
                    "status": "error",
                    "message": f"USDA Soil API returned status {response.status_code}",
                    "fallback_data": _get_mock_soil_data(lat, lon)
                }
                
    except httpx.TimeoutException:
        logger.error("USDA API request timed out")
        return {
            "status": "error",
            "message": "Request to soil data service timed out. Please try again.",
            "fallback_data": _get_mock_soil_data(lat, lon)
        }
    except Exception as e:
        logger.error(f"Soil data fetch failed: {str(e)}")
        return {
            "status": "error",
            "message": f"Soil data service unavailable: {str(e)}",
            "fallback_data": _get_mock_soil_data(lat, lon)
        }


async def _get_soil_properties(mukey: str) -> Dict[str, Any]:
    """Fetch detailed soil properties for a specific map unit"""
    if not mukey:
        return {}
    
    try:
        property_query = {
            "format": "JSON",
            "query": f"""
                SELECT 
                    c.cokey, c.compname, c.comppct_r,
                    c.taxclname, c.drainagecl
                FROM component c
                WHERE c.mukey = '{mukey}'
                ORDER BY c.comppct_r DESC
                """
        }
        
        async with httpx.AsyncClient(timeout=TIMEOUT_SECONDS) as client:
            response = await client.post(
                USDA_SOIL_BASE_URL,
                json=property_query,
                headers={"Content-Type": "application/json"}
            )
            
            if response.status_code == 200:
                result = response.json()
                table_data = result.get("Table", [])
                
                if table_data and len(table_data) > 1:
                    data_row = table_data[1]  # First data row
                    return {
                        "component_key": data_row[0] if len(data_row) > 0 else None,
                        "component_name": data_row[1] if len(data_row) > 1 else None,
                        "component_percentage": data_row[2] if len(data_row) > 2 else None,
                        "taxonomic_class": data_row[3] if len(data_row) > 3 else None,
                        "drainage_class": data_row[4] if len(data_row) > 4 else None
                    }
            return {}
    except Exception as e:
        logger.error(f"Failed to get soil properties: {e}")
        return {}


def _get_soil_recommendations(soil_data: Dict[str, Any]) -> list:
    """Generate agricultural recommendations based on soil data"""
    recommendations = []
    
    drainage = soil_data.get("drainage_class", "").lower() if soil_data else ""
    
    if "poor" in drainage:
        recommendations.append({
            "category": "Drainage",
            "issue": "Poor drainage detected",
            "action": "Consider raised beds or tile drainage for root crops"
        })
    elif "excessive" in drainage:
        recommendations.append({
            "category": "Irrigation",
            "issue": "Excessive drainage",
            "action": "Increase irrigation frequency; consider mulching to retain moisture"
        })
    else:
        recommendations.append({
            "category": "General",
            "issue": "Moderate drainage",
            "action": "Standard irrigation practices recommended"
        })
    
    return recommendations


def _get_mock_soil_data(lat: float, lon: float) -> Dict[str, Any]:
    """Returns mock soil data for fallback scenarios"""
    return {
        "location": {"latitude": lat, "longitude": lon},
        "soil_type": "Loamy Sand",
        "properties": {
            "organic_matter": "2.5%",
            "ph_level": 6.8,
            "drainage_class": "Well drained",
            "texture": "Fine loamy"
        },
        "recommendations": [
            {"category": "General", "action": "Apply organic compost annually"}
        ],
        "note": "This is simulated data - API was unavailable"
    }


# ============================================================================
# UTILITY FUNCTIONS
# ============================================================================

async def health_check() -> Dict[str, Any]:
    """
    Check the health/availability of all external APIs.
    Useful for monitoring and debugging.
    """
    results = {}
    
    # Check NASA POWER API
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            resp = await client.get(
                "https://power.larc.nasa.gov/api/pages",
                params={"version": "v2"}
            )
            results["nasa_power"] = "available" if resp.status_code == 200 else "degraded"
    except:
        results["nasa_power"] = "unavailable"
    
    # Check PlantNet API (just DNS resolution)
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            resp = await client.get("https://my-api.plantnet.org")
            results["plantnet"] = "available" if resp.status_code in [200, 401, 403] else "degraded"
    except:
        results["plantnet"] = "unavailable"
    
    return {
        "status": "healthy" if all(v == "available" for v in results.values()) else "degraded",
        "services": results,
        "timestamp": str(asyncio.get_event_loop().time())
    }
