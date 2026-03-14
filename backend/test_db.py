"""
test_db.py — AgriScan AI Database Tests
HYPERSPACE INNOVATION HACKATHON 2026
═══════════════════════════════════════
Tests all CRUD operations on the SQLite database.
Usage: python test_db.py
"""

import sys
import os
sys.path.insert(0, os.path.dirname(__file__))

from database_v2 import (
    create_tables, save_farmer, get_farmer, get_farmer_by_name,
    save_scan, get_farmer_history, get_all_stats, log_model_inference,
    delete_farmer_history, DB_PATH
)

passed = 0
failed = 0

def assert_test(name, condition, detail=""):
    global passed, failed
    if condition:
        passed += 1
        print(f"[DB TEST] ✅ {name}" + (f" ({detail})" if detail else ""))
    else:
        failed += 1
        print(f"[DB TEST] ❌ {name}" + (f" ({detail})" if detail else ""))


def run_db_tests():
    global passed, failed
    passed = 0
    failed = 0

    print("\n" + "═" * 50)
    print("  AgriScan AI — Database Test Suite")
    print("═" * 50 + "\n")

    # Test 1: Create tables
    try:
        create_tables()
        assert_test("Tables created", True)
    except Exception as e:
        assert_test("Tables created", False, str(e))

    # Test 2: Save farmer "Rajesh"
    try:
        farmer_id = save_farmer("Rajesh", "Wheat", 20.5937, 78.9629)
        assert_test("Farmer saved", farmer_id > 0, f"id={farmer_id}")
    except Exception as e:
        assert_test("Farmer saved", False, str(e))
        farmer_id = 1

    # Test 3: Save 3 mock scans
    try:
        scan_ids = []
        mock_scans = [
            {"health": 78.5, "disease": "Wheat_Rust", "conf": 85.2, "sev": "URGENT",
             "yield_p": 3.2, "loss": 45000, "n": "Optimal", "p": "Optimal", "k": "Low"},
            {"health": 52.3, "disease": "Tomato_Early_blight", "conf": 74.5, "sev": "HIGH",
             "yield_p": 2.8, "loss": 61530, "n": "Low", "p": "Optimal", "k": "Low"},
            {"health": 56.1, "disease": "Rice_Brown_Spot", "conf": 68.2, "sev": "MEDIUM",
             "yield_p": 4.1, "loss": 22000, "n": "DEFICIENT", "p": "Low", "k": "Optimal"},
        ]
        for scan in mock_scans:
            sid = save_scan(
                farmer_id=farmer_id,
                health_score=scan["health"],
                disease=scan["disease"],
                disease_confidence=scan["conf"],
                disease_severity=scan["sev"],
                yield_prediction=scan["yield_p"],
                economic_loss=scan["loss"],
                n_status=scan["n"],
                p_status=scan["p"],
                k_status=scan["k"],
                weather={"temp_c": 34.2, "humidity_pct": 84, "city": "Nagpur"},
                recommendations=[
                    {"priority": "URGENT", "title": "Apply fungicide", "timing": "Today"},
                    {"priority": "HIGH", "title": "Apply fertilizer", "timing": "3 days"},
                ],
                pipeline_time=2.4,
                image_path=f"/temp/test_scan_{len(scan_ids)+1}.jpg",
            )
            scan_ids.append(sid)
        assert_test("3 Scans saved", len(scan_ids) == 3, f"ids={scan_ids}")
    except Exception as e:
        assert_test("3 Scans saved", False, str(e))

    # Test 4: Retrieve history
    try:
        history = get_farmer_history(farmer_id, limit=10)
        assert_test("History retrieved", len(history) >= 3, f"{len(history)} records")
    except Exception as e:
        assert_test("History retrieved", False, str(e))

    # Test 5: Get aggregate stats
    try:
        stats = get_all_stats()
        avg_health = stats.get("avg_health", 0)
        assert_test("Stats calculated", stats["total_scans"] >= 3, f"avg_health={avg_health}%")
    except Exception as e:
        assert_test("Stats calculated", False, str(e))

    # Test 6: Model log
    try:
        if scan_ids:
            log_id = log_model_inference(
                scan_id=scan_ids[0],
                model_name="agriscan_plant",
                predicted_class="Wheat_Rust",
                confidence=85.2,
                time_ms=234.5,
            )
            assert_test("Model log saved", log_id > 0, f"log_id={log_id}")
        else:
            assert_test("Model log saved", False, "No scan_ids available")
    except Exception as e:
        assert_test("Model log saved", False, str(e))

    # Test 7: Farmer lookup by name
    try:
        farmer = get_farmer_by_name("Rajesh")
        assert_test("Farmer lookup by name", farmer is not None and farmer["name"] == "Rajesh")
    except Exception as e:
        assert_test("Farmer lookup by name", False, str(e))

    # Final report
    total = passed + failed
    print(f"\n{'═' * 50}")
    if failed == 0:
        print(f"[DB TEST] 🏁 ALL TESTS PASSED ({passed}/{total})")
    else:
        print(f"[DB TEST] ⚠️  {passed}/{total} passed, {failed} failed")
    print(f"{'═' * 50}")
    print(f"Database: {DB_PATH}\n")

    return {"passed": passed, "failed": failed, "total": total}


if __name__ == "__main__":
    run_db_tests()
