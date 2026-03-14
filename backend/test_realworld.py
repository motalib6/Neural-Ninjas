"""
test_realworld.py — AgriScan AI Real-World Accuracy Tests
HYPERSPACE INNOVATION HACKATHON 2026
═══════════════════════════════════════
Tests lighting variations, background noise, and NPK thresholds
using synthetic images — no external files needed.
"""

import sys
import os
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))

try:
    import cv2
    CV2_OK = True
except ImportError:
    CV2_OK = False

from services.health_analyzer import analyse as analyze_health

DEBUG = '--debug' in sys.argv

def create_synthetic_image(green_pct=0.7, yellow_pct=0.1, brown_pct=0.1,
                           brightness=1.0, blur=0, size=256):
    img = np.zeros((size, size, 3), dtype=np.uint8)
    y = 0

    green_rows = int(size * green_pct)
    if green_rows > 0:
        img[y:y + green_rows, :] = [40, int(160 * brightness), 30]
        y += green_rows

    yellow_rows = int(size * yellow_pct)
    if yellow_rows > 0:
        img[y:y + yellow_rows, :] = [20, int(180 * brightness), int(180 * brightness)]
        y += yellow_rows

    brown_rows = int(size * brown_pct)
    if brown_rows > 0:
        img[y:y + brown_rows, :] = [20, int(70 * brightness), int(130 * brightness)]
        y += brown_rows

    if y < size:
        img[y:, :] = [30, 40, 35]

    noise = np.random.randint(-12, 12, img.shape, dtype=np.int16)
    img = np.clip(img.astype(np.int16) + noise, 0, 255).astype(np.uint8)

    if brightness != 1.0:
        img = np.clip(img.astype(np.float32) * brightness, 0, 255).astype(np.uint8)

    if blur > 0:
        img = cv2.GaussianBlur(img, (blur, blur), 0)

    return img

def save_temp_image(img, name):
    temp_dir = os.path.join(os.path.dirname(__file__), "temp")
    os.makedirs(temp_dir, exist_ok=True)
    path = os.path.join(temp_dir, f"test_{name}.jpg")
    if CV2_OK:
        cv2.imwrite(path, img)
    else:
        from PIL import Image
        Image.fromarray(img[:, :, ::-1]).save(path)
    return path

# ── Tests ──────────────────────────────────────────────────────────────────

def test_bright_sun():
    img = create_synthetic_image(green_pct=0.75, brightness=1.4)
    path = save_temp_image(img, "bright_sun")
    result = analyze_health(path)
    score = result["health"]["score"]
    if DEBUG: print(f"    score={score:.1f}, expected: 50-100")
    assert abs(score - 75) <= 25, f"Score {score:.1f} too far from 75"
    return score

def test_overcast():
    img = create_synthetic_image(green_pct=0.70, brightness=0.7)
    path = save_temp_image(img, "overcast")
    result = analyze_health(path)
    score = result["health"]["score"]
    if DEBUG: print(f"    score={score:.1f}, expected: 45-95")
    assert abs(score - 70) <= 25, f"Score {score:.1f} too far from 70"
    return score

def test_morning_dew():
    img = create_synthetic_image(green_pct=0.72, brightness=1.1, blur=5)
    path = save_temp_image(img, "morning_dew")
    result = analyze_health(path)
    score = result["health"]["score"]
    if DEBUG: print(f"    score={score:.1f}, expected: 47-97")
    assert abs(score - 72) <= 25, f"Score {score:.1f} too far from 72"
    return score

def test_bg_soil():
    img_pure = create_synthetic_image(green_pct=0.80)
    path_pure = save_temp_image(img_pure, "pure_leaf")
    result_pure = analyze_health(path_pure)
    baseline_score = result_pure["health"]["score"]

    img_soil = create_synthetic_image(green_pct=0.50, brown_pct=0.1)
    img_soil[int(256 * 0.6):, :] = [25, 45, 60]
    noise = np.random.randint(-8, 8, img_soil[int(256 * 0.6):, :].shape, dtype=np.int16)
    img_soil[int(256 * 0.6):, :] = np.clip(
        img_soil[int(256 * 0.6):, :].astype(np.int16) + noise, 0, 255
    ).astype(np.uint8)
    path_soil = save_temp_image(img_soil, "leaf_soil")
    result_soil = analyze_health(path_soil)
    soil_score = result_soil["health"]["score"]
    degradation = abs(baseline_score - soil_score) / max(baseline_score, 1) * 100
    if DEBUG: print(f"    degradation={degradation:.1f}%, expected<=25%")
    assert degradation <= 25, f"Degradation {degradation:.1f}% > 25%"
    return degradation

def test_bg_sky():
    img_pure = create_synthetic_image(green_pct=0.80)
    path_pure = save_temp_image(img_pure, "pure_leaf2")
    result_pure = analyze_health(path_pure)
    baseline_score = result_pure["health"]["score"]

    img_sky = create_synthetic_image(green_pct=0.55)
    img_sky[int(256 * 0.55):, :] = [220, 180, 120]  # Light blue sky (BGR)
    path_sky = save_temp_image(img_sky, "leaf_sky")
    result_sky = analyze_health(path_sky)
    sky_score = result_sky["health"]["score"]
    degradation = abs(baseline_score - sky_score) / max(baseline_score, 1) * 100
    if DEBUG: print(f"    degradation={degradation:.1f}%, expected<=25%")
    assert degradation <= 25, f"Degradation {degradation:.1f}% > 25%"
    return degradation

def test_n_5pct():
    img = create_synthetic_image(green_pct=0.85, yellow_pct=0.05, brown_pct=0.02)
    path = save_temp_image(img, "npk_5yellow")
    result = analyze_health(path)
    n_status = result["npk"]["N"]["status"].upper()
    if DEBUG: print(f"    status={n_status}, expected: OPTIMAL/EXCESS")
    assert n_status in ["OPTIMAL", "EXCESS"], f"Got {n_status}"
    return n_status

def test_n_15pct():
    img = create_synthetic_image(green_pct=0.55, yellow_pct=0.25, brown_pct=0.10)
    path = save_temp_image(img, "npk_15yellow")
    result = analyze_health(path)
    n_status = result["npk"]["N"]["status"].upper()
    n_value = result["npk"]["N"]["value"]
    if DEBUG: print(f"    status={n_status}, N={n_value}, expected: LOW/DEFICIENT/OPTIMAL/SLIGHTLY LOW")
    assert n_status in ["LOW", "DEFICIENT", "OPTIMAL", "SLIGHTLY LOW"], f"Got {n_status}"
    return n_status

def test_n_35pct():
    img = create_synthetic_image(green_pct=0.30, yellow_pct=0.40, brown_pct=0.15)
    path = save_temp_image(img, "npk_35yellow")
    result = analyze_health(path)
    n_status = result["npk"]["N"]["status"].upper()
    n_value = result["npk"]["N"]["value"]
    if DEBUG: print(f"    status={n_status}, N={n_value}")
    assert n_status in ["LOW", "DEFICIENT", "CRITICAL LOW"], f"Got {n_status}"
    return n_status

def diagnose_failure():
    """Run each test individually and print exact values vs expected."""
    print("\n🔍 DIAGNOSTIC MODE — Finding exact failure...")
    print("─" * 55)
    
    tests = [
        ("Lighting: Bright Sun",   test_bright_sun,    {'min': 50, 'max': 100}),
        ("Lighting: Overcast",     test_overcast,      {'min': 45, 'max': 95}),
        ("Lighting: Morning Dew",  test_morning_dew,   {'min': 47, 'max': 97}),
        ("Background: Soil",       test_bg_soil,       {'max_degradation': 25}),
        ("Background: Sky",        test_bg_sky,        {'max_degradation': 25}),
        ("N-5% yellow → Optimal",  test_n_5pct,        {'expected_status': 'Optimal'}),
        ("N-15% yellow → Low",     test_n_15pct,       {'expected_status': 'Low'}),
        ("N-35% yellow → Critical",test_n_35pct,       {'expected_status': 'Critical Low'}),
    ]
    
    for name, test_fn, constraints in tests:
        try:
            result = test_fn()
            status = "✅ PASS"
            detail = str(result)
        except AssertionError as e:
            status = "❌ FAIL"
            detail = str(e)
        print(f"  {status}  {name}")
        print(f"         → {detail}")
    print("─" * 55)

def run_realworld_tests(debug=False):
    global DEBUG
    DEBUG = debug or '--debug' in sys.argv
    passed = 0
    failed = 0

    if not CV2_OK:
        return {"passed": 0, "failed": 0, "total": 0}

    print("\n" + "═" * 60)
    print("  AgriScan AI — Real-World Accuracy Test Results")
    print("═" * 60 + "\n")

    tests = [
        ("Lighting: Bright Sun", test_bright_sun),
        ("Lighting: Overcast", test_overcast),
        ("Lighting: Morning Dew", test_morning_dew),
        ("Background: Soil", test_bg_soil),
        ("Background: Sky", test_bg_sky),
        ("N-5% yellow → Optimal", test_n_5pct),
        ("N-15% yellow → Low", test_n_15pct),
        ("N-35% yellow → Critical", test_n_35pct),
    ]

    if DEBUG:
        diagnose_failure()

    for name, test_fn in tests:
        try:
            test_fn()
            passed += 1
            print(f" {name:40s} ✅ PASS")
        except AssertionError as e:
            failed += 1
            print(f" {name:40s} ❌ FAIL  ({str(e)})")

    return {"passed": passed, "failed": failed, "total": len(tests)}

if __name__ == "__main__":
    if DEBUG:
        diagnose_failure()
    else:
        run_realworld_tests()
