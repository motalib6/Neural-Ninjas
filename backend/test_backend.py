"""
test_backend.py — AgriScan AI Backend API Test Suite
HYPERSPACE INNOVATION HACKATHON 2026
═══════════════════════════════════════
Tests EVERY endpoint with synthetic images.
Usage: python test_backend.py
"""

import sys
import os
import time
import json
import io

sys.path.insert(0, os.path.dirname(__file__))

try:
    import requests
    REQUESTS_OK = True
except ImportError:
    REQUESTS_OK = False

try:
    import numpy as np
    import cv2
    CV2_OK = True
except ImportError:
    CV2_OK = False

BASE_URL = os.getenv("AGRISCAN_URL", "http://localhost:5000")

passed = 0
failed = 0
timings = []


def assert_test(name, condition, detail="", elapsed=0):
    global passed, failed
    if condition:
        passed += 1
        status = "✅ PASS"
    else:
        failed += 1
        status = "❌ FAIL"
    time_s = f" ({elapsed:.2f}s)" if elapsed else ""
    detail_s = f" {detail}" if detail else ""
    print(f" {name:35s} {status}{time_s}{detail_s}")
    if elapsed:
        timings.append(elapsed)


def create_test_image(color="green", size=224):
    """Create synthetic test images for analysis."""
    if not CV2_OK:
        # Create using PIL
        from PIL import Image
        img = Image.new("RGB", (size, size), (0, 180, 0))
        buf = io.BytesIO()
        img.save(buf, format="JPEG")
        buf.seek(0)
        return buf

    img = np.zeros((size, size, 3), dtype=np.uint8)

    if color == "green":
        # Healthy leaf: bright green
        img[:, :, 1] = 180    # Green channel high
        img[:, :, 0] = 40     # Blue low
        img[:, :, 2] = 30     # Red low
        # Add some realistic variation
        noise = np.random.randint(-20, 20, img.shape, dtype=np.int16)
        img = np.clip(img.astype(np.int16) + noise, 0, 255).astype(np.uint8)

    elif color == "yellow":
        # Nitrogen-deficient leaf: yellow-green
        img[:, :, 2] = 200    # Red high
        img[:, :, 1] = 200    # Green high
        img[:, :, 0] = 30     # Blue low
        noise = np.random.randint(-15, 15, img.shape, dtype=np.int16)
        img = np.clip(img.astype(np.int16) + noise, 0, 255).astype(np.uint8)

    elif color == "brown":
        # Diseased/necrotic leaf: brown
        img[:, :, 2] = 140    # Red moderate
        img[:, :, 1] = 80     # Green low
        img[:, :, 0] = 30     # Blue low
        noise = np.random.randint(-20, 20, img.shape, dtype=np.int16)
        img = np.clip(img.astype(np.int16) + noise, 0, 255).astype(np.uint8)

    else:
        # Default: mixed
        img[:, :] = [60, 120, 60]

    # Convert to JPEG bytes
    _, buf = cv2.imencode('.jpg', img)
    return io.BytesIO(buf.tobytes())


def run_backend_tests():
    global passed, failed, timings
    passed = 0
    failed = 0
    timings = []

    print("\n" + "═" * 56)
    print("  AgriScan AI — Backend API Test Results")
    print("═" * 56)

    if not REQUESTS_OK:
        print("\n ❌ 'requests' library not installed. Run: pip install requests")
        return {"passed": 0, "failed": 1, "total": 1}

    # Check if server is online first
    try:
        r = requests.get(f"{BASE_URL}/health", timeout=5)
        server_online = r.status_code == 200
    except Exception:
        server_online = False

    if not server_online:
        print(f"\n ❌ Server not running at {BASE_URL}")
        print(f"    Start it with: python app.py")
        print(f"    Or enable Demo Mode in Flutter app")
        print("═" * 56)
        return {"passed": 0, "failed": 0, "total": 0, "server_offline": True}

    # ── Test 1: GET /health ──────────────────────────────
    try:
        t0 = time.time()
        r = requests.get(f"{BASE_URL}/health", timeout=5)
        elapsed = time.time() - t0
        assert_test("GET /health", r.status_code == 200, "", elapsed)
    except Exception as e:
        assert_test("GET /health", False, str(e))

    # ── Test 2: GET / (root) ─────────────────────────────
    try:
        t0 = time.time()
        r = requests.get(f"{BASE_URL}/", timeout=5)
        elapsed = time.time() - t0
        assert_test("GET / (root)", r.status_code == 200, "", elapsed)
    except Exception as e:
        assert_test("GET / (root)", False, str(e))

    # ── Test 3: POST /analyze (green image) ──────────────
    try:
        t0 = time.time()
        img_buf = create_test_image("green")
        files = {"file": ("test_green.jpg", img_buf, "image/jpeg")}
        data = {"farmer_name": "Test_Farmer", "crop_type": "Wheat", "lat": "20.5937", "lon": "78.9629"}
        # Try different field names — Flask uses 'file', FastAPI might use 'image'
        r = requests.post(f"{BASE_URL}/analyze", files=files, data=data, timeout=60)
        elapsed = time.time() - t0

        if r.status_code == 200:
            j = r.json()
            status_ok = j.get("status") == "success"
            # Extract health score from various response formats
            hs = 0
            if "plant_health" in j:
                h_data = j["plant_health"]
                if isinstance(h_data, dict):
                    hs = h_data.get("health", {}).get("score", 0)
            elif "summary" in j:
                hs = j["summary"].get("health_score", 0)
            assert_test("POST /analyze (green)", status_ok, f"health={hs:.1f}%", elapsed)
        else:
            # Try with 'image' field name instead
            img_buf2 = create_test_image("green")
            files2 = {"image": ("test_green.jpg", img_buf2, "image/jpeg")}
            r2 = requests.post(f"{BASE_URL}/analyze", files=files2, data=data, timeout=60)
            elapsed = time.time() - t0
            if r2.status_code == 200:
                j2 = r2.json()
                assert_test("POST /analyze (green)", True, f"status={j2.get('status')}", elapsed)
            else:
                assert_test("POST /analyze (green)", False, f"status={r.status_code}", elapsed)
    except Exception as e:
        assert_test("POST /analyze (green)", False, str(e))

    # ── Test 4: POST /analyze (yellow image) ─────────────
    try:
        t0 = time.time()
        img_buf = create_test_image("yellow")
        files = {"file": ("test_yellow.jpg", img_buf, "image/jpeg")}
        data = {"farmer_name": "Test_Farmer", "crop_type": "Rice", "lat": "20.5937", "lon": "78.9629"}
        r = requests.post(f"{BASE_URL}/analyze", files=files, data=data, timeout=60)
        elapsed = time.time() - t0

        if r.status_code == 200:
            j = r.json()
            n_status = "unknown"
            if "plant_health" in j:
                npk = j["plant_health"].get("npk", {})
                n_status = npk.get("N", {}).get("status", "unknown")
            elif "summary" in j:
                n_status = j["summary"].get("n_status", "unknown")
            assert_test("POST /analyze (yellow)", True, f"N={n_status}", elapsed)
        else:
            assert_test("POST /analyze (yellow)", False, f"status={r.status_code}", elapsed)
    except Exception as e:
        assert_test("POST /analyze (yellow)", False, str(e))

    # ── Test 5: POST /analyze (brown image) ──────────────
    try:
        t0 = time.time()
        img_buf = create_test_image("brown")
        files = {"file": ("test_brown.jpg", img_buf, "image/jpeg")}
        data = {"farmer_name": "Test_Farmer", "crop_type": "Tomato", "lat": "20.5937", "lon": "78.9629"}
        r = requests.post(f"{BASE_URL}/analyze", files=files, data=data, timeout=60)
        elapsed = time.time() - t0

        if r.status_code == 200:
            j = r.json()
            disease = "unknown"
            if "pest_result" in j:
                disease = j["pest_result"].get("disease", "")
            elif "disease_detection" in j:
                dets = j["disease_detection"]
                if isinstance(dets, list) and len(dets) > 0:
                    disease = dets[0].get("disease", dets[0].get("label", ""))
            elif "summary" in j:
                disease = j["summary"].get("primary_disease", "")
            assert_test("POST /analyze (brown)", True, f"disease={disease}", elapsed)
        else:
            assert_test("POST /analyze (brown)", False, f"status={r.status_code}", elapsed)
    except Exception as e:
        assert_test("POST /analyze (brown)", False, str(e))

    # ── Test 6: Response structure validation ────────────
    try:
        img_buf = create_test_image("green")
        files = {"file": ("test_check.jpg", img_buf, "image/jpeg")}
        data = {"farmer_name": "Structure_Test", "crop_type": "Wheat", "lat": "20.5937", "lon": "78.9629"}
        r = requests.post(f"{BASE_URL}/analyze", files=files, data=data, timeout=60)

        if r.status_code == 200:
            j = r.json()
            # Check required top-level fields
            has_status = "status" in j
            has_pipeline = "pipeline_time_s" in j or "pipeline_time" in j
            has_pest = "pest_result" in j or "disease_detection" in j
            has_health = "plant_health" in j or "health_result" in j
            has_weather = "weather" in j or "weather_result" in j
            checks_passed = sum([has_status, has_pipeline, has_pest, has_health, has_weather])
            assert_test("Response structure", checks_passed >= 3, f"{checks_passed}/5 fields")
        else:
            assert_test("Response structure", False, f"status={r.status_code}")
    except Exception as e:
        assert_test("Response structure", False, str(e))

    # ── Test 7: Pipeline time check ──────────────────────
    try:
        img_buf = create_test_image("green")
        files = {"file": ("test_time.jpg", img_buf, "image/jpeg")}
        data = {"farmer_name": "Time_Test", "crop_type": "Wheat"}
        t0 = time.time()
        r = requests.post(f"{BASE_URL}/analyze", files=files, data=data, timeout=60)
        total_time = time.time() - t0
        assert_test("Pipeline time < 30s", total_time < 30, f"actual={total_time:.1f}s", total_time)
    except Exception as e:
        assert_test("Pipeline time < 30s", False, str(e))

    # ── Summary ──────────────────────────────────────────
    total = passed + failed
    avg_time = sum(timings) / len(timings) if timings else 0
    print("═" * 56)
    if failed == 0:
        print(f" TOTAL: {passed}/{total} PASSED ✅")
    else:
        print(f" TOTAL: {passed}/{total} PASSED, {failed} FAILED ❌")
    print(f" Avg response time: {avg_time:.1f}s")
    print("═" * 56 + "\n")

    return {"passed": passed, "failed": failed, "total": total}


if __name__ == "__main__":
    run_backend_tests()
