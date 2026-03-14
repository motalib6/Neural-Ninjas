import axios from 'axios';

// ─────────────────────────────────────────────────────────────────────────────
// Use RELATIVE paths so all requests go through Vite's dev-proxy
// → No cross-origin requests → No CORS "Network Error"
// In production, point VITE_API_BASE to the deployed backend URL.
// ─────────────────────────────────────────────────────────────────────────────
const API_BASE_URL = import.meta.env.VITE_API_BASE
    ? `${import.meta.env.VITE_API_BASE}/api/v1`
    : '/api/v1';

const API_ROOT_URL = import.meta.env.VITE_API_BASE || '';

const api = axios.create({
    baseURL: API_BASE_URL,
    timeout: 30000,          // 30 s — image uploads can be slow
    headers: { 'Content-Type': 'application/json' },
});

const apiRoot = axios.create({
    baseURL: API_ROOT_URL,
    timeout: 30000,
    headers: { 'Content-Type': 'application/json' },
});

// ── Global response interceptor: friendlier error messages ───────────────────
const handleError = (error) => {
    if (!error.response) {
        // No response at all = backend is down or unreachable
        const msg = 'Backend server is not running. Start it with: cd backend && uvicorn main:app --reload';
        console.error('[API]', msg);
        error.friendlyMessage = msg;
    } else {
        const detail = error.response?.data?.detail;
        error.friendlyMessage = Array.isArray(detail)
            ? detail.map(d => d.msg || JSON.stringify(d)).join(', ')
            : (detail || `Server error ${error.response.status}`);
    }
    return Promise.reject(error);
};

api.interceptors.response.use(r => r, handleError);
apiRoot.interceptors.response.use(r => r, handleError);

// ── Health check  ─────────────────────────────────────────────────────────────
export const checkBackendHealth = async () => {
    try {
        const response = await apiRoot.get('/', { timeout: 4000 });
        return !!response.data;
    } catch {
        return false;
    }
};

export const getDashboardStats = async () => {
    try {
        const response = await api.get('/dashboard/stats');
        return response.data;
    } catch (error) {
        console.warn('[API] getDashboardStats failed:', error.friendlyMessage || error.message);
        return null;
    }
};

export const uploadScan = async (file, userName = 'Farmer', lang = 'en', lat = 20.296, lon = 85.824) => {
    const formData = new FormData();
    formData.append('file', file);

    try {
        const response = await api.post(
            `/scan/upload?user_name=${encodeURIComponent(userName)}&lang=${lang}&lat=${lat}&lon=${lon}`,
            formData,
            { headers: { 'Content-Type': undefined } }
        );
        return response.data;
    } catch (error) {
        console.error('Error uploading scan:', error);
        throw error;
    }
};

/**
 * Unified /analyze endpoint — full pipeline in one call.
 * Returns health, weather, NPK actions, yield formula breakdown.
 * Use this for the Flutter / React Native app integration.
 */
export const analyzeImage = async (
    file,
    farmerName = 'Farmer',
    lat = 28.6139,
    lon = 77.2090,
    lang = 'en',
    cropType = 'auto'
) => {
    const formData = new FormData();
    formData.append('image', file);
    formData.append('name', farmerName);
    formData.append('lat', String(lat));
    formData.append('lon', String(lon));
    formData.append('lang', lang);
    formData.append('crop_type', cropType);

    try {
        const response = await apiRoot.post('/analyze', formData, {
            headers: { 'Content-Type': undefined },
        });
        return response.data;
    } catch (error) {
        console.error('analyzeImage failed:', error);
        throw error;
    }
};

export const getMapLayers = async (scanId) => {
    try {
        const response = await api.get(`/map/layers/${scanId}`);
        return response.data;
    } catch (error) {
        console.error('Error fetching map layers:', error);
        return null;
    }
};

export const getYieldPrediction = async ({
    crop = 'Rice',
    state = 'Uttar Pradesh',
    season = 'Kharif',
    area = 1,
    annualRainfall = 1000,
    fertilizer = 100,
    pesticide = 10,
}) => {
    try {
        const response = await api.post('/yield', null, {
            params: {
                crop,
                state,
                season,
                area,
                annual_rainfall: annualRainfall,
                fertilizer,
                pesticide,
            },
        });
        return response.data;
    } catch (error) {
        console.error('Yield prediction failed:', error);
        throw error;
    }
};

export const analyzeNpkImage = async (file) => {
    const formData = new FormData();
    formData.append('file', file);

    try {
        const response = await api.post('/npk', formData, {
            headers: { 'Content-Type': undefined },
        });
        return response.data;
    } catch (error) {
        console.error('NPK image analysis failed:', error);
        throw error;
    }
};

// --- New External API Functions ---

export const detectPest = async (file) => {
    const formData = new FormData();
    formData.append('file', file);
    try {
        // Explicitly format as FormData just in case, though axios handles it
        const response = await apiRoot.post('/analyze/pest', formData, {
            headers: { 'Content-Type': undefined }
        });
        return response.data;
    } catch (error) {
        console.error('Pest detection failed:', error);
        throw error;
    }
};

export const identifyPlant = async (file, organs = 'auto') => {
    const formData = new FormData();
    formData.append('file', file);
    try {
        const response = await apiRoot.post(`/analyze/plant?organs=${organs}`, formData, {
            headers: { 'Content-Type': undefined }
        });
        return response.data;
    } catch (error) {
        console.error('Plant identification failed:', error);
        throw error;
    }
};

export const getYieldWeather = async (lat, lon) => {
    try {
        const response = await apiRoot.get(`/yield/weather?lat=${lat}&lon=${lon}`);
        return response.data;
    } catch (error) {
        console.error('Weather data fetch failed:', error);
        throw error;
    }
};

export const getSoilInfo = async (lat, lon) => {
    try {
        const response = await apiRoot.get(`/soil/info?lat=${lat}&lon=${lon}`);
        return response.data;
    } catch (error) {
        console.error('Soil data fetch failed:', error);
        throw error;
    }
};

// ── Farm Advisor Chatbot APIs ─────────────────────────────────────────────────

export const initChatSession = async ({
    farmerName = 'Farmer',
    crop = 'Rice',
    healthScore = 75,
    disease = 'Healthy',
    npk = {},
    yieldPrediction = 3.5,
    language = 'hindi',
} = {}) => {
    try {
        const response = await apiRoot.post('/chat/init', {
            farmer_name: farmerName,
            crop,
            health_score: healthScore,
            disease,
            npk,
            yield: yieldPrediction,
            language,
        });
        return response.data;
    } catch (error) {
        console.error('Chat init failed:', error);
        throw error;
    }
};

export const sendChatMessage = async (sessionId, message) => {
    try {
        const response = await apiRoot.post('/chat/message', {
            session_id: sessionId,
            message,
        });
        return response.data;
    } catch (error) {
        console.error('Chat message failed:', error);
        throw error;
    }
};

export const getChatTips = async (sessionId) => {
    try {
        const response = await apiRoot.get(`/chat/tips/${sessionId}`);
        return response.data;
    } catch (error) {
        console.error('Chat tips failed:', error);
        throw error;
    }
};

export default api;
