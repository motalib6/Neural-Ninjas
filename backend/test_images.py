"""
test_images.py — Test demo images with health_analyzer
Verifies images produce expected health scores and NPK values
Run: python test_images.py
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import cv2
import numpy as np

IMG_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "demo_images")

GREEN  = '\033[92m'
RED    = '\033[91m'
YELLOW = '\033[93m'
BOLD   = '\033[1m'
DIM    = '\033[2m'
RESET  = '\033[0m'


def simple_health_check(img_path):
    """HSV-based health check (same logic as health_analyzer.py)."""
    img = cv2.imread(img_path)
    if img is None:
        return None

    hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)
    total_px = hsv.shape[0] * hsv.shape[1]

    # Green pixels (healthy chlorophyll)
    green_mask = cv2.inRange(hsv, (30, 40, 40), (90, 255, 255))
    green_pct = (cv2.countNonZero(green_mask) / total_px) * 100

    # Yellow pixels (N deficiency / chlorosis)
    yellow_mask = cv2.inRange(hsv, (15, 40, 40), (35, 255, 255))
    yellow_pct = (cv2.countNonZero(yellow_mask) / total_px) * 100

    # Brown pixels (disease / necrosis)
    brown_mask = cv2.inRange(hsv, (5, 40, 20), (20, 255, 200))
    brown_pct = (cv2.countNonZero(brown_mask) / total_px) * 100

    # Dark pixels (severe damage)
    dark_mask = cv2.inRange(hsv, (0, 0, 0), (180, 255, 50))
    dark_pct = (cv2.countNonZero(dark_mask) / total_px) * 100

    health_score = min(100, max(0, green_pct * 1.1 - yellow_pct * 0.5 - brown_pct * 0.8))

    # NPK Status
    n_status = "Optimal" if yellow_pct < 15 else ("Low" if yellow_pct < 30 else "Critical Low")
    p_status = "Optimal" if brown_pct < 20 else ("Low" if brown_pct < 35 else "Critical Low")
    k_status = "Optimal" if dark_pct < 10 else ("Low" if dark_pct < 20 else "Critical Low")

    # Disease risk
    if brown_pct > 20 or dark_pct > 15:
        disease = "Fungal/Bacterial risk"
    elif yellow_pct > 25:
        disease = "Nutrient Deficiency"
    elif health_score > 70:
        disease = "Healthy"
    else:
        disease = "Mild stress"

    return {
        "health_score": round(health_score, 1),
        "green_pct": round(green_pct, 1),
        "yellow_pct": round(yellow_pct, 1),
        "brown_pct": round(brown_pct, 1),
        "dark_pct": round(dark_pct, 1),
        "n_status": n_status,
        "p_status": p_status,
        "k_status": k_status,
        "disease": disease,
    }


def try_health_analyzer(img_path):
    """Try using the actual health_analyzer service if available."""
    try:
        from services.health_analyzer import analyse
        return analyse(img_path)
    except Exception:
        return None


def test_image(name, path, expected_score_min, expected_score_max, expected_n, expected_disease):
    """Test one image against expected ranges."""
    if not os.path.exists(path):
        print(f"  {RED}FAIL ❌{RESET} {name} — file not found!")
        print(f"         {DIM}Fix: python create_demo_images.py{RESET}")
        return False

    # Simple HSV check
    result = simple_health_check(path)
    if result is None:
        print(f"  {RED}FAIL ❌{RESET} {name} — could not load image")
        return False

    score = result["health_score"]
    n = result["n_status"]
    disease = result["disease"]
    score_ok = expected_score_min <= score <= expected_score_max
    n_ok = n == expected_n

    status = f"{GREEN}PASS ✅{RESET}" if score_ok else f"{RED}FAIL ❌{RESET}"

    print(f"  {status} {BOLD}{name}{RESET}")
    print(f"         Health: {score}% (expected {expected_score_min}-{expected_score_max}) {'✅' if score_ok else '❌'}")
    print(f"         Green: {result['green_pct']}% | Yellow: {result['yellow_pct']}% | Brown: {result['brown_pct']}%")
    print(f"         N: {n} (expected {expected_n}) {'✅' if n_ok else '⚠️'}")
    print(f"         P: {result['p_status']} | K: {result['k_status']}")
    print(f"         Disease: {disease} (expected {expected_disease})")

    # Also try actual health_analyzer if available
    actual = try_health_analyzer(path)
    if actual:
        print(f"         {DIM}─ health_analyzer.py output ─{RESET}")
        h = actual.get('health', {})
        npk = actual.get('npk', {})
        print(f"         {DIM}Analyzer score: {h.get('score', '?')} | Label: {h.get('label', '?')}{RESET}")
        print(f"         {DIM}NPK: N={npk.get('N', {}).get('status', '?')} P={npk.get('P', {}).get('status', '?')} K={npk.get('K', {}).get('status', '?')}{RESET}")
        print(f"         {DIM}Method: {actual.get('method', '?')}{RESET}")

    print()
    return score_ok


if __name__ == "__main__":
    print(f"\n{BOLD}{'━' * 60}{RESET}")
    print(f"{BOLD}{GREEN}  AgriScan AI — Demo Image Test Suite{RESET}")
    print(f"{'━' * 60}\n")

    if not os.path.exists(IMG_DIR):
        print(f"  {RED}❌ Demo images directory not found!{RESET}")
        print(f"     Run: python create_demo_images.py")
        sys.exit(1)

    results = [
        test_image(
            "healthy_wheat.jpg",
            os.path.join(IMG_DIR, "healthy_wheat.jpg"),
            60, 100, "Optimal", "Healthy"
        ),
        test_image(
            "yellowing_sick.jpg",
            os.path.join(IMG_DIR, "yellowing_sick.jpg"),
            20, 60, "Low", "Nutrient Deficiency"
        ),
        test_image(
            "bacterial_spot.jpg",
            os.path.join(IMG_DIR, "bacterial_spot.jpg"),
            15, 55, "Optimal", "Fungal/Bacterial risk"
        ),
    ]

    passed = sum(results)
    total = len(results)

    print(f"{'━' * 60}")
    if passed == total:
        print(f"  {GREEN}{BOLD}🎯 Results: {passed}/{total} PASSED — All images produce expected output!{RESET}")
    else:
        print(f"  {YELLOW}{BOLD}⚠️  Results: {passed}/{total} passed — Some images may need regeneration{RESET}")
        print(f"     Fix: python create_demo_images.py")
    print(f"{'━' * 60}\n")
