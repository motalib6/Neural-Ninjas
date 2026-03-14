/**
 * AgriScan AI - Frontend API Integration Guide
 * =============================================
 * 
 * This file contains JavaScript (Fetch API) code snippets for integrating
 * with the AgriScan AI backend from React Native, Flutter (using JavaScript),
 * or any web frontend.
 * 
 * Backend Base URL: http://localhost:8000
 * API Documentation: http://localhost:8000/docs
 */

// ============================================================================
// CONFIGURATION
// ============================================================================

const API_BASE_URL = 'http://localhost:8000';

// Helper function for handling API responses
async function handleResponse(response) {
    if (!response.ok) {
        const errorData = await response.json().catch(() => ({}));
        throw new Error(errorData.detail || `HTTP error! status: ${response.status}`);
    }
    return response.json();
}

// ============================================================================
// 1. PEST & DISEASE DETECTION (Roboflow)
// ============================================================================

/**
 * Analyze an image for pests and diseases
 * @param {File|Blob} imageFile - The image file to analyze
 * @returns {Promise<Object>} Detection results with predictions
 */
async function detectPest(imageFile) {
    const formData = new FormData();
    formData.append('file', imageFile);

    try {
        const response = await fetch(`${API_BASE_URL}/analyze/pest`, {
            method: 'POST',
            body: formData,
            // Don't set Content-Type header - browser will set it with boundary for FormData
        });

        const result = await handleResponse(response);

        console.log('Pest Detection Result:', result);

        // Example response structure:
        // {
        //     "status": "success",
        //     "predictions": [
        //         {"class": "Aphid", "confidence": 87.5, "bounding_box": {...}}
        //     ],
        //     "total_detections": 1
        // }

        return result;
    } catch (error) {
        console.error('Pest detection failed:', error.message);
        throw error;
    }
}

// Example usage for React Native with expo-image-picker:
/*
import * as ImagePicker from 'expo-image-picker';

const pickAndAnalyzePest = async () => {
    const result = await ImagePicker.launchImageLibraryAsync({
        mediaTypes: ImagePicker.MediaTypeOptions.Images,
        quality: 0.8,
    });

    if (!result.canceled) {
        const imageUri = result.assets[0].uri;
        const filename = imageUri.split('/').pop();
        const match = /\.(\w+)$/.exec(filename);
        const type = match ? `image/${match[1]}` : 'image/jpeg';

        const formData = new FormData();
        formData.append('file', {
            uri: imageUri,
            name: filename,
            type: type,
        });

        const response = await fetch(`${API_BASE_URL}/analyze/pest`, {
            method: 'POST',
            body: formData,
        });
        
        const data = await response.json();
        console.log('Pest Analysis:', data);
    }
};
*/


// ============================================================================
// 2. PLANT IDENTIFICATION (PlantNet)
// ============================================================================

/**
 * Identify a plant species from an image
 * @param {File|Blob} imageFile - The image file of the plant
 * @param {string} organs - Comma-separated organ types: 'leaf', 'flower', 'fruit', 'bark', 'auto'
 * @returns {Promise<Object>} Plant identification results
 */
async function identifyPlant(imageFile, organs = 'auto') {
    const formData = new FormData();
    formData.append('file', imageFile);

    const url = new URL(`${API_BASE_URL}/analyze/plant`);
    url.searchParams.append('organs', organs);

    try {
        const response = await fetch(url.toString(), {
            method: 'POST',
            body: formData,
        });

        const result = await handleResponse(response);

        console.log('Plant Identification Result:', result);

        // Example response structure:
        // {
        //     "status": "success",
        //     "best_match": {
        //         "scientific_name": "Oryza sativa",
        //         "family": "Poaceae",
        //         "common_names": ["Rice", "Asian Rice"],
        //         "confidence_score": 92.5
        //     },
        //     "all_matches": [...]
        // }

        return result;
    } catch (error) {
        console.error('Plant identification failed:', error.message);
        throw error;
    }
}

// Example: Identify a plant with multiple organ hints
/*
const fileInput = document.getElementById('plantImageInput');
const imageFile = fileInput.files[0];

// If you can see both leaf and flower in the image
identifyPlant(imageFile, 'leaf,flower')
    .then(result => {
        if (result.best_match) {
            alert(`This is likely: ${result.best_match.common_names[0]} (${result.best_match.scientific_name})`);
        }
    });
*/


// ============================================================================
// 3. YIELD PREDICTION WEATHER DATA (NASA POWER)
// ============================================================================

/**
 * Get historical weather data for yield prediction
 * @param {number} latitude - Location latitude
 * @param {number} longitude - Location longitude
 * @returns {Promise<Object>} Weather data with humidity, temperature, precipitation
 */
async function getYieldWeather(latitude, longitude) {
    const url = new URL(`${API_BASE_URL}/yield/weather`);
    url.searchParams.append('lat', latitude);
    url.searchParams.append('lon', longitude);

    try {
        const response = await fetch(url.toString(), {
            method: 'GET',
            headers: {
                'Accept': 'application/json',
            },
        });

        const result = await handleResponse(response);

        console.log('Weather Data for Yield Prediction:', result);

        // Example response structure:
        // {
        //     "status": "success",
        //     "location": {"latitude": 20.296, "longitude": 85.824},
        //     "data": {
        //         "humidity": {"avg": 12.5, "monthly_values": {...}},
        //         "temperature": {"avg": 28.3, "monthly_values": {...}},
        //         "precipitation": {"avg": 4.2, "monthly_values": {...}}
        //     },
        //     "yield_prediction_factors": {
        //         "optimal_temp_range": "20-30°C",
        //         "humidity_assessment": "Optimal",
        //         "precipitation_assessment": "Optimal"
        //     }
        // }

        return result;
    } catch (error) {
        console.error('Weather data fetch failed:', error.message);
        throw error;
    }
}

// Example: Get weather for Bhubaneswar, India
/*
getYieldWeather(20.296, 85.824)
    .then(data => {
        const temp = data.data.temperature.statistics.avg;
        const humidity = data.data.humidity.statistics.avg;
        console.log(`Average Temperature: ${temp}°C, Humidity: ${humidity} g/kg`);
    });
*/


// ============================================================================
// 4. SOIL DATA (USDA)
// ============================================================================

/**
 * Get soil survey data for a location
 * @param {number} latitude - Location latitude
 * @param {number} longitude - Location longitude
 * @returns {Promise<Object>} Soil properties and recommendations
 */
async function getSoilInfo(latitude, longitude) {
    const url = new URL(`${API_BASE_URL}/soil/info`);
    url.searchParams.append('lat', latitude);
    url.searchParams.append('lon', longitude);

    try {
        const response = await fetch(url.toString(), {
            method: 'GET',
            headers: {
                'Accept': 'application/json',
            },
        });

        const result = await handleResponse(response);

        console.log('Soil Data:', result);

        // Example response structure:
        // {
        //     "status": "success",
        //     "location": {"latitude": 35.0, "longitude": -80.0},
        //     "soil_map_units": [
        //         {"map_unit_name": "Cecil sandy loam", ...}
        //     ],
        //     "detailed_properties": {
        //         "drainage_class": "Well drained"
        //     },
        //     "recommendations": [
        //         {"category": "Irrigation", "action": "Standard practices recommended"}
        //     ]
        // }

        return result;
    } catch (error) {
        console.error('Soil data fetch failed:', error.message);
        throw error;
    }
}


// ============================================================================
// 5. COMPLETE FIELD ANALYSIS (Combining Multiple APIs)
// ============================================================================

/**
 * Perform a complete field analysis by fetching weather and soil data
 * @param {number} latitude - Field latitude
 * @param {number} longitude - Field longitude
 * @returns {Promise<Object>} Combined analysis results
 */
async function getCompleteFieldAnalysis(latitude, longitude) {
    try {
        // Fetch both in parallel for better performance
        const [weatherData, soilData] = await Promise.all([
            getYieldWeather(latitude, longitude),
            getSoilInfo(latitude, longitude),
        ]);

        return {
            success: true,
            location: { latitude, longitude },
            weather: weatherData,
            soil: soilData,
            analysis_timestamp: new Date().toISOString(),
        };
    } catch (error) {
        return {
            success: false,
            error: error.message,
            location: { latitude, longitude },
        };
    }
}


// ============================================================================
// 6. HEALTH CHECK
// ============================================================================

/**
 * Check the health of all external API services
 * @returns {Promise<Object>} Service availability status
 */
async function checkApiHealth() {
    try {
        const response = await fetch(`${API_BASE_URL}/api/v1/external/health`);
        return await handleResponse(response);
    } catch (error) {
        return {
            status: 'backend_unavailable',
            error: error.message,
        };
    }
}


// ============================================================================
// REACT NATIVE SPECIFIC EXAMPLES
// ============================================================================

/**
 * React Native Example: Upload image from camera for pest detection
 */
/*
// For React Native with react-native-image-picker

import { launchCamera } from 'react-native-image-picker';

const captureAndAnalyzePest = async () => {
    const options = {
        mediaType: 'photo',
        quality: 0.8,
        includeBase64: false,
    };

    launchCamera(options, async (response) => {
        if (response.didCancel) {
            console.log('User cancelled camera');
            return;
        }

        if (response.errorCode) {
            console.error('Camera Error:', response.errorMessage);
            return;
        }

        const asset = response.assets[0];
        
        const formData = new FormData();
        formData.append('file', {
            uri: asset.uri,
            type: asset.type || 'image/jpeg',
            name: asset.fileName || 'pest_image.jpg',
        });

        try {
            const apiResponse = await fetch(`${API_BASE_URL}/analyze/pest`, {
                method: 'POST',
                body: formData,
                headers: {
                    'Content-Type': 'multipart/form-data',
                },
            });

            const result = await apiResponse.json();
            console.log('Pest Analysis:', result);
            
            // Update your React Native state here
            // setPestResults(result.predictions);
            
        } catch (error) {
            console.error('API call failed:', error);
        }
    });
};
*/


// ============================================================================
// FLUTTER (DART) EQUIVALENT
// ============================================================================

/**
 * For Flutter developers, here's the equivalent Dart code:
 */
/*
// Add to pubspec.yaml:
// dependencies:
//   http: ^1.1.0
//   image_picker: ^1.0.4

import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'dart:convert';

class AgriScanApi {
  static const String baseUrl = 'http://localhost:8000';

  // Pest Detection
  static Future<Map<String, dynamic>> detectPest(File imageFile) async {
    var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/analyze/pest'));
    request.files.add(await http.MultipartFile.fromPath('file', imageFile.path));
    
    var response = await request.send();
    var responseBody = await response.stream.bytesToString();
    return json.decode(responseBody);
  }

  // Plant Identification
  static Future<Map<String, dynamic>> identifyPlant(File imageFile, {String organs = 'auto'}) async {
    var uri = Uri.parse('$baseUrl/analyze/plant').replace(queryParameters: {'organs': organs});
    var request = http.MultipartRequest('POST', uri);
    request.files.add(await http.MultipartFile.fromPath('file', imageFile.path));
    
    var response = await request.send();
    var responseBody = await response.stream.bytesToString();
    return json.decode(responseBody);
  }

  // Weather Data
  static Future<Map<String, dynamic>> getYieldWeather(double lat, double lon) async {
    var uri = Uri.parse('$baseUrl/yield/weather').replace(
      queryParameters: {'lat': lat.toString(), 'lon': lon.toString()}
    );
    var response = await http.get(uri);
    return json.decode(response.body);
  }

  // Soil Data
  static Future<Map<String, dynamic>> getSoilInfo(double lat, double lon) async {
    var uri = Uri.parse('$baseUrl/soil/info').replace(
      queryParameters: {'lat': lat.toString(), 'lon': lon.toString()}
    );
    var response = await http.get(uri);
    return json.decode(response.body);
  }
}

// Usage in Flutter Widget:
// final result = await AgriScanApi.detectPest(imageFile);
// setState(() { pestResults = result['predictions']; });
*/


// ============================================================================
// EXPORT (for ES6 modules)
// ============================================================================

export {
    API_BASE_URL,
    detectPest,
    identifyPlant,
    getYieldWeather,
    getSoilInfo,
    getCompleteFieldAnalysis,
    checkApiHealth,
};

// For CommonJS (Node.js)
// module.exports = { detectPest, identifyPlant, getYieldWeather, getSoilInfo, getCompleteFieldAnalysis, checkApiHealth };
