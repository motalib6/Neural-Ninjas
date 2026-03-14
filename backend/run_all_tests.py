"""
run_all_tests.py — AgriScan AI One-Click Test Runner
HYPERSPACE INNOVATION HACKATHON 2026
═══════════════════════════════════════
Runs ALL tests in sequence and generates a report.
"""

import sys
import os
import time
import subprocess
import socket
from datetime import datetime

sys.path.insert(0, os.path.dirname(__file__))

# ── Parse arguments ──────────────────────────────────────
args = sys.argv[1:] if len(sys.argv) > 1 else []
QUICK_MODE    = "--quick" in args
DB_ONLY       = "--db-only" in args
BACKEND_ONLY  = "--backend-only" in args
DEBUG         = "--debug" in args
RUN_ALL       = not DB_ONLY and not BACKEND_ONLY

def is_server_running(host='localhost', port=5000):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        return s.connect_ex((host, port)) == 0

def start_server():
    print("  🚀 Server not running. Starting app.py automatically...")
    proc = subprocess.Popen(
        [sys.executable, 'app.py'],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        cwd=os.path.dirname(__file__)
    )
    # Wait up to 15 seconds for server to be ready
    for i in range(15):
        time.sleep(1)
        if is_server_running():
            print(f"  ✅ Server started in {i+1}s (PID: {proc.pid})")
            return proc
        print(f"  ⏳ Waiting for server... ({i+1}s)", end='\r')
    print("  ❌ Server failed to start after 15s")
    return None

def print_final_report(results, duration, report_path):
    total_passed = sum(r.get('passed', 0) for r in results.values())
    total_tests  = sum(r.get('total', 0) for r in results.values())
    all_pass     = total_passed == total_tests and total_tests > 0

    print("\n" + "╔" + "═"*42 + "╗")
    print("║   AgriScan AI — Full Test Report" + " "*9 + "║")
    print("╠" + "═"*42 + "╣")
    
    suite_icons = {
        'database': '🗄️ ', 'models': '🤖', 
        'backend': '🌐', 'realworld': '🌾'
    }
    for suite, r in results.items():
        icon   = suite_icons.get(suite, '  ')
        p, t   = r.get('passed', 0), r.get('total', 0)
        status = '✅' if p == t and t > 0 else '⏭️ ' if t == 0 else '❌'
        
        if r.get('status') == 'FAILED':
            status = '❌'
            
        reason = f"  ← {r.get('reason','')}" if p != t and r.get('reason') else ''
        # Ensures formatting alignment
        suite_name = suite.ljust(11)
        print(f"║  {icon} {suite_name}: {p}/{t}  {status}{reason}")
    
    print("╠" + "═"*42 + "╣")
    verdict = "PRODUCTION READY 🚀" if all_pass else "NEEDS ATTENTION ⚠️"
    print(f"║  TOTAL: {total_passed}/{total_tests} PASSED  —  {verdict}")
    print(f"║  Time: {duration:.1f}s  |  Report: {report_path}")
    print("╚" + "═"*42 + "╝")

    # Save to file
    with open(report_path, "w", encoding="utf-8") as f:
        f.write("AgriScan AI — Full Test Report\n")
        f.write(f"Generated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n")
        f.write(f"Duration:  {duration:.1f}s\n\n")
        for suite, r in results.items():
            p, t = r.get('passed', 0), r.get('total', 0)
            status = "PASSED" if p == t and t > 0 else "SKIPPED" if t == 0 else "FAILED"
            f.write(f"  {suite:<15}: {p}/{t}  {status}\n")
        f.write(f"\nTOTAL: {total_passed}/{total_tests} PASSED\n")
        f.write(f"System: {verdict}\n")

    if not all_pass:
        print("\n💡 Quick Fixes:")
        for suite, r in results.items():
            if r.get('passed', 0) != r.get('total', 0):
                print(f"   {suite}: {r.get('reason', 'Check test output above')}")
        print("   Then run: python run_all_tests.py\n")

# ── Results storage ──────────────────────────────────────
results = {}
start_time = time.time()
server_proc = None

print()
print("╔" + "═" * 54 + "╗")
print("║   AgriScan AI — Master Test Runner                 ║")
print("║   HYPERSPACE INNOVATION HACKATHON 2026             ║")
print("╠" + "═" * 54 + "╣")
print(f"║   Started: {datetime.now().strftime('%Y-%m-%d %H:%M:%S'):42s} ║")
print(f"║   Mode:    {'DEBUG' if DEBUG else ('QUICK' if QUICK_MODE else 'FULL'):42s}   ║")
print("╚" + "═" * 54 + "╝")
print()

# STEP 1: Database Tests
if RUN_ALL or DB_ONLY:
    print("─" * 50)
    print("🗄️  Step 1: Database Tests")
    print("─" * 50)
    try:
        from test_db import run_db_tests
        results["database"] = run_db_tests()
    except Exception as e:
        print(f"  ❌ Database test crashed: {e}")
        results["database"] = {"passed": 0, "failed": 1, "total": 1, "reason": str(e)}

# STEP 2: Master Model Test
if RUN_ALL:
    print("─" * 50)
    print("🤖  Step 2: Master Model Integration")
    print("─" * 50)
    try:
        from master_model import warmup, predict_master, get_loaded_models_info
        warmup()
        info = get_loaded_models_info()

        model_passed = 0
        model_total = 3
        model_passed += 1
        print(f"  ✅ Model warmup completed")

        if info["status"] in ["ready", "fallback_mode"]:
            model_passed += 1
            print(f"  ✅ Status: {info['status']} ({info['total_models']}/{info['max_models']} models)")
        else:
            print(f"  ❌ Status: {info['status']}")

        try:
            import cv2
            import numpy as np
            test_img = np.zeros((224, 224, 3), dtype=np.uint8)
            test_img[:, :, 1] = 140
            temp_dir = os.path.join(os.path.dirname(__file__), "temp")
            os.makedirs(temp_dir, exist_ok=True)
            test_path = os.path.join(temp_dir, "model_test.jpg")
            cv2.imwrite(test_path, test_img)
            result = predict_master(test_path)
            if result.get("disease"):
                model_passed += 1
                print(f"  ✅ Prediction works: {result['disease']} via {result['model_used']}")
            else:
                print(f"  ❌ Prediction returned empty result")
            os.remove(test_path)
        except Exception as e:
            print(f"  ⚠️  Prediction test: {e}")

        results["models"] = {"passed": model_passed, "failed": model_total - model_passed, "total": model_total}
        if model_passed != model_total:
            results["models"]["reason"] = "Model loading or prediction failed"
    except Exception as e:
        print(f"  ❌ Master model crashed: {e}")
        results["models"] = {"passed": 0, "failed": 3, "total": 3, "reason": str(e)}

# STEP 3: Backend API Tests
if RUN_ALL or BACKEND_ONLY:
    print("─" * 50)
    print("🌐  Step 3: Backend API Tests")
    print("─" * 50)

    if not is_server_running():
        server_proc = start_server()

    if is_server_running():
        try:
            from test_backend import run_backend_tests
            results["backend"] = run_backend_tests()
        except Exception as e:
            print(f"  ❌ Backend test crashed: {e}")
            results["backend"] = {"passed": 0, "failed": 7, "total": 7, "status": "FAILED", "reason": str(e)}
    else:
        results["backend"] = {'passed': 0, 'failed': 7, 'total': 7, 'status': 'FAILED',
                              'reason': 'Server could not start - check app.py'}

# STEP 4: Real-World Accuracy
if RUN_ALL and not QUICK_MODE:
    print("─" * 50)
    print("🔬  Step 4: Real-World Accuracy Tests")
    print("─" * 50)
    try:
        from test_realworld import run_realworld_tests
        results["realworld"] = run_realworld_tests(debug=DEBUG)
    except Exception as e:
        print(f"  ❌ Real-world test crashed: {e}")
        results["realworld"] = {"passed": 0, "failed": 8, "total": 8, "reason": str(e)}
elif QUICK_MODE:
    print("\n  ⏭️  Real-world tests skipped (--quick mode)\n")
    results["realworld"] = {"passed": 0, "failed": 0, "total": 0, "skipped": True}

# TEARDOWN
if server_proc:
    server_proc.terminate()
    print("  🛑 Test server stopped")

# FINAL REPORT
total_time = time.time() - start_time
report_path = os.path.join(os.path.dirname(__file__), "test_report.txt")
print_final_report(results, total_time, report_path)
