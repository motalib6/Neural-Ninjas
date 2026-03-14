/**
 * dashboard.js — AgriScan AI Frontend-Backend Connection
 * HYPERSPACE INNOVATION HACKATHON 2026
 * ═══════════════════════════════════════
 * Connects HTML dashboard to Flask/FastAPI backend via Fetch API.
 * Supports Demo Mode with full mock response.
 */

const API_BASE = window.AGRISCAN_URL || "http://localhost:5000";

// ══════════════════════════════════════════════════════════
// MOCK RESPONSE — Used in Demo Mode when server is offline
// ══════════════════════════════════════════════════════════
const MOCK_RESPONSE = {
    status: "success",
    pipeline_time_s: 2.4,
    timestamp: new Date().toISOString().slice(0, 19),
    farm: {
        farmer_name: "Demo Farmer",
        crop_type: "Wheat",
        gps: { lat: 20.5937, lon: 78.9629 },
        location: "Nagpur, Maharashtra",
    },
    pest_result: {
        disease: "Tomato_Early_blight",
        severity: "HIGH",
        crop: "Tomato",
        confidence: 0.745,
        method: "opencv_fallback",
    },
    plant_health: {
        health: { score: 52.3, label: "MODERATE" },
        npk: {
            N: { value: 28, unit: "kg/ha", status: "LOW" },
            P: { value: 45, unit: "kg/ha", status: "OPTIMAL" },
            K: { value: 22, unit: "kg/ha", status: "DEFICIENT" },
        },
        ndvi: 0.34,
        segments: {
            healthy_green: 0.387,
            yellow: 0.312,
            brown: 0.214,
            necrotic: 0.02,
            dark: 0.03,
        },
        method: "opencv_hsv",
    },
    weather_result: {
        city: "Nagpur",
        temp_c: 34.2,
        humidity_pct: 84,
        is_raining: true,
        wind_kmh: 18.4,
        condition: "Light Rain",
        growing_condition: "Fair",
        agronomic_risks: [
            {
                type: "Heat Stress",
                severity: "Medium",
                action: "Irrigate before 8 AM to reduce water loss",
            },
            {
                type: "Fungal Risk",
                severity: "High",
                action:
                    "High humidity + rain increases fungal disease risk. Apply preventive fungicide.",
            },
        ],
    },
    yield_result: {
        predicted_yield: 3.18,
        base_yield: 4.5,
        unit: "Tons/Ha",
        potential_loss_pct: 29.3,
        economic_loss_inr: 61530,
        formula:
            "4.5 x 0.58 (disease) x 0.90 (weather) x 0.93 (P_ok) x 0.85 (N_low) = 3.18",
        method: "formula_based",
    },
    recommendations: {
        actions: [
            {
                priority: "URGENT",
                category: "Disease",
                title: "Treat Early Blight Immediately",
                detail:
                    "Apply Mancozeb 75% WP @ 2g/litre of water on all affected plants",
                timing: "Today",
                done: false,
            },
            {
                priority: "HIGH",
                category: "Fertilizer",
                title: "Apply Nitrogen Fertilizer",
                detail: "Apply Urea (46% N) @ 15 kg/acre. Split into 2 doses.",
                timing: "Within 3 days",
                done: false,
            },
            {
                priority: "HIGH",
                category: "Fertilizer",
                title: "Apply Potassium Supplement",
                detail: "Apply MOP (Muriate of Potash) @ 10 kg/acre",
                timing: "Within 7 days",
                done: false,
            },
            {
                priority: "MEDIUM",
                category: "Irrigation",
                title: "Adjust Irrigation Schedule",
                detail:
                    "Switch to early morning irrigation (before 8 AM) to combat heat stress",
                timing: "Ongoing",
                done: false,
            },
        ],
        overall_status: "Action Required",
        urgency_color: "orange",
    },
};

// ══════════════════════════════════════════════════════════
// INIT — On page load
// ══════════════════════════════════════════════════════════
document.addEventListener("DOMContentLoaded", () => {
    checkServerStatus();
    setupEventListeners();
    loadDemoModeState();
    loadSavedActions();
});

function setupEventListeners() {
    const analyzeBtn = document.getElementById("analyze-btn");
    if (analyzeBtn) {
        analyzeBtn.addEventListener("click", handleAnalyze);
    }

    const demoToggle = document.getElementById("demo-toggle");
    if (demoToggle) {
        demoToggle.addEventListener("change", (e) => {
            localStorage.setItem("demo_mode", e.target.checked);
            showDemoIndicator(e.target.checked);
        });
    }
}

// ══════════════════════════════════════════════════════════
// SERVER STATUS CHECK
// ══════════════════════════════════════════════════════════
async function checkServerStatus() {
    const statusEl = document.getElementById("server-status");
    if (!statusEl) return;

    try {
        const response = await fetch(`${API_BASE}/health`, {
            method: "GET",
            signal: AbortSignal.timeout(5000),
        });
        if (response.ok) {
            statusEl.innerHTML = '<span style="color:#4CAF50">● Online</span>';
            statusEl.classList.add("online");
            statusEl.classList.remove("offline");
        } else {
            throw new Error("not ok");
        }
    } catch {
        statusEl.innerHTML = '<span style="color:#f44336">● Offline</span>';
        statusEl.classList.add("offline");
        statusEl.classList.remove("online");
    }
}

// ══════════════════════════════════════════════════════════
// ANALYZE — Main handler
// ══════════════════════════════════════════════════════════
async function handleAnalyze() {
    const farmerName =
        document.getElementById("farmer-name-input")?.value?.trim() || "Farmer";
    const cropSelect = document.getElementById("crop-select")?.value || "Wheat";
    const imageInput = document.getElementById("image-upload");

    // Validation
    if (!farmerName) {
        handleError({ message: "Please enter farmer name" });
        return;
    }

    const isDemoMode = localStorage.getItem("demo_mode") === "true";

    if (!isDemoMode && (!imageInput || !imageInput.files || !imageInput.files[0])) {
        handleError({ message: "Please select an image" });
        return;
    }

    // Show loading
    showLoading(true);
    updateLoadingStep("Uploading image...");

    try {
        let data;

        if (isDemoMode) {
            // Simulate processing delays
            await delay(500);
            updateLoadingStep("Running disease detection...");
            await delay(800);
            updateLoadingStep("Analyzing plant health...");
            await delay(600);
            updateLoadingStep("Fetching weather...");
            await delay(400);
            updateLoadingStep("Predicting yield...");
            await delay(300);

            data = JSON.parse(JSON.stringify(MOCK_RESPONSE));
            data.farm.farmer_name = farmerName;
            data.farm.crop_type = cropSelect;
        } else {
            // Real API call
            const formData = new FormData();
            formData.append("file", imageInput.files[0]);
            formData.append("farmer_name", farmerName);
            formData.append("crop_type", cropSelect);
            formData.append("lat", "20.5937");
            formData.append("lon", "78.9629");

            updateLoadingStep("Running disease detection...");

            const response = await fetch(`${API_BASE}/analyze`, {
                method: "POST",
                body: formData,
            });

            if (!response.ok) {
                throw new Error(`Server error: ${response.status}`);
            }

            data = await response.json();
        }

        // Hide loading & populate results
        showLoading(false);

        if (data.status === "success" || data.plant_health) {
            populateResults(data);
        } else {
            handleError({
                message: data.error || "Analysis failed. Check server logs.",
            });
        }
    } catch (error) {
        showLoading(false);
        handleError(error);
    }
}

// ══════════════════════════════════════════════════════════
// POPULATE ALL RESULT FIELDS
// ══════════════════════════════════════════════════════════
function populateResults(data) {
    // ── Health Score ─────────────────────────────────────
    const healthData = data.plant_health || {};
    const healthScore =
        healthData.health?.score ??
        data.summary?.health_score ??
        50;

    setTextSafe("health-score-value", Math.round(healthScore));
    setWidthSafe("health-bar", `${healthScore}%`);
    setColorSafe("health-bar", getScoreColor(healthScore));

    // ── Disease Detection ───────────────────────────────
    const pest = data.pest_result || {};
    const diseaseName = pest.disease || data.summary?.primary_disease || "—";
    const diseaseConf = (pest.confidence || 0) * 100;
    const severity = pest.severity || data.summary?.disease_severity || "—";

    setTextSafe("disease-name", diseaseName.replace(/_/g, " "));
    setTextSafe("disease-confidence", `${diseaseConf.toFixed(1)}%`);
    setTextSafe("disease-severity", severity);

    const severityEl = document.getElementById("disease-severity");
    if (severityEl) {
        severityEl.className = `badge badge-${severity.toLowerCase()}`;
    }

    // Treatment
    const treatment = pest.treatment || data.recommendations?.actions?.[0]?.detail || "—";
    setTextSafe("treatment-text", treatment);

    // ── NPK Bars ────────────────────────────────────────
    const npk = healthData.npk || {};
    populateNPKBars(npk);

    // ── Weather ─────────────────────────────────────────
    const weather = data.weather_result || data.weather || {};
    setTextSafe("weather-temp", `${weather.temp_c ?? "—"}°C`);
    setTextSafe("weather-humidity", `${weather.humidity_pct ?? "—"}%`);
    setTextSafe("weather-condition", weather.condition || "—");

    // Weather risks list
    const risksEl = document.getElementById("weather-risks");
    if (risksEl) {
        const risks = weather.agronomic_risks || [];
        risksEl.innerHTML = risks
            .map(
                (r) =>
                    `<li class="risk-item risk-${r.severity?.toLowerCase()}">
            <strong>${r.type}</strong> (${r.severity}): ${r.action}
          </li>`
            )
            .join("");
    }

    // ── Yield Prediction ────────────────────────────────
    const yieldData = data.yield_result || data.yield_prediction || {};
    setTextSafe(
        "yield-value",
        `${(yieldData.predicted_yield || 0).toFixed(2)} ${yieldData.unit || "T/Ha"}`
    );
    setTextSafe("yield-loss", `${(yieldData.potential_loss_pct || 0).toFixed(1)}%`);
    setTextSafe(
        "economic-loss",
        `₹${(yieldData.economic_loss_inr || 0).toLocaleString("en-IN")}`
    );

    // ── Action List ─────────────────────────────────────
    const actions = data.recommendations?.actions || [];
    populateActionList(actions);

    // ── Pipeline Time ───────────────────────────────────
    setTextSafe(
        "pipeline-time",
        `${(data.pipeline_time_s || 0).toFixed(1)}s`
    );

    // Hide error banner
    const errorBanner = document.getElementById("error-banner");
    if (errorBanner) errorBanner.style.display = "none";
}

// ══════════════════════════════════════════════════════════
// NPK BARS
// ══════════════════════════════════════════════════════════
function populateNPKBars(npk) {
    const nutrients = [
        { key: "N", barId: "nitrogen-bar", statusId: "nitrogen-status", max: 80 },
        { key: "P", barId: "phosphorus-bar", statusId: "phosphorus-status", max: 80 },
        { key: "K", barId: "potassium-bar", statusId: "potassium-status", max: 80 },
    ];

    nutrients.forEach(({ key, barId, statusId, max }) => {
        const nutrient = npk[key] || {};
        const value = nutrient.value || 0;
        const status = nutrient.status || "OPTIMAL";
        const pct = Math.min((value / max) * 100, 100);

        setWidthSafe(barId, `${pct}%`);
        setTextSafe(statusId, status);

        // Color coding
        let color;
        switch (status.toUpperCase()) {
            case "DEFICIENT":
                color = "#f44336";
                break;
            case "LOW":
                color = "#ff9800";
                break;
            case "OPTIMAL":
                color = "#4CAF50";
                break;
            case "EXCESS":
                color = "#2196F3";
                break;
            default:
                color = "#9e9e9e";
        }
        setColorSafe(barId, color);

        const statusEl = document.getElementById(statusId);
        if (statusEl) {
            statusEl.style.color = color;
            statusEl.style.fontWeight = "bold";
        }
    });
}

// ══════════════════════════════════════════════════════════
// ACTION LIST
// ══════════════════════════════════════════════════════════
function populateActionList(actions) {
    const listEl = document.getElementById("action-list");
    if (!listEl) return;

    // Load saved checkbox states
    const saved = JSON.parse(localStorage.getItem("action_states") || "{}");

    listEl.innerHTML = actions
        .map((action, i) => {
            const checked = saved[i] ? "checked" : "";
            const strikethrough = saved[i]
                ? 'style="text-decoration: line-through; opacity: 0.6"'
                : "";

            let priorityColor;
            switch (action.priority?.toUpperCase()) {
                case "URGENT":
                    priorityColor = "#f44336";
                    break;
                case "HIGH":
                    priorityColor = "#ff9800";
                    break;
                case "MEDIUM":
                    priorityColor = "#ffc107";
                    break;
                default:
                    priorityColor = "#4CAF50";
            }

            return `
        <li class="action-item" ${strikethrough} id="action-${i}">
          <input type="checkbox" ${checked}
            onchange="toggleAction(${i}, this.checked)"
            class="action-checkbox" />
          <span class="priority-badge"
            style="background:${priorityColor}; color:white; padding:2px 8px; border-radius:4px; font-size:11px;">
            ${action.priority}
          </span>
          <div class="action-content">
            <strong>${action.title}</strong>
            <p style="margin:4px 0; font-size:13px; color:#555;">${action.detail}</p>
            <small style="color:#888;">
              ⏱ ${action.timing} | 📁 ${action.category}
            </small>
          </div>
        </li>`;
        })
        .join("");
}

function toggleAction(index, checked) {
    const saved = JSON.parse(localStorage.getItem("action_states") || "{}");
    saved[index] = checked;
    localStorage.setItem("action_states", JSON.stringify(saved));

    const item = document.getElementById(`action-${index}`);
    if (item) {
        item.style.textDecoration = checked ? "line-through" : "none";
        item.style.opacity = checked ? "0.6" : "1";
    }
}

function loadSavedActions() {
    // Actions are loaded when populateActionList is called
}

// ══════════════════════════════════════════════════════════
// LOADING OVERLAY
// ══════════════════════════════════════════════════════════
function showLoading(show) {
    const overlay = document.getElementById("loading-overlay");
    if (overlay) {
        overlay.style.display = show ? "flex" : "none";
    }
}

function updateLoadingStep(step) {
    const stepEl = document.getElementById("loading-step");
    if (stepEl) stepEl.textContent = step;
}

// ══════════════════════════════════════════════════════════
// ERROR HANDLING
// ══════════════════════════════════════════════════════════
function handleError(error) {
    const banner = document.getElementById("error-banner");
    if (banner) {
        let msg = error.message || "An error occurred";
        if (msg.includes("Failed to fetch") || msg.includes("NetworkError")) {
            msg += " — Server might be offline. Enable Demo Mode to test without server.";
        }
        banner.textContent = msg;
        banner.style.display = "block";
        setTimeout(() => {
            banner.style.display = "none";
        }, 8000);
    }
    console.error("[AgriScan]", error);
}

// ══════════════════════════════════════════════════════════
// DEMO MODE
// ══════════════════════════════════════════════════════════
function loadDemoModeState() {
    const isDemoMode = localStorage.getItem("demo_mode") === "true";
    const toggle = document.getElementById("demo-toggle");
    if (toggle) toggle.checked = isDemoMode;
    showDemoIndicator(isDemoMode);
}

function showDemoIndicator(show) {
    let banner = document.getElementById("demo-mode-banner");
    if (!banner) {
        banner = document.createElement("div");
        banner.id = "demo-mode-banner";
        banner.style.cssText =
            "position:fixed;top:0;left:0;right:0;background:#ffc107;color:#795548;" +
            "text-align:center;padding:6px;font-weight:bold;font-size:13px;z-index:9999;";
        document.body.prepend(banner);
    }
    banner.textContent = "⚠️ DEMO MODE — Using mock data (no server needed)";
    banner.style.display = show ? "block" : "none";
}

// ══════════════════════════════════════════════════════════
// UTILITY FUNCTIONS
// ══════════════════════════════════════════════════════════
function setTextSafe(id, text) {
    const el = document.getElementById(id);
    if (el) el.textContent = text;
}

function setWidthSafe(id, width) {
    const el = document.getElementById(id);
    if (el) el.style.width = width;
}

function setColorSafe(id, color) {
    const el = document.getElementById(id);
    if (el) el.style.backgroundColor = color;
}

function getScoreColor(score) {
    if (score >= 80) return "#4CAF50";
    if (score >= 60) return "#8BC34A";
    if (score >= 40) return "#FF9800";
    if (score >= 20) return "#FF5722";
    return "#f44336";
}

function delay(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
}
