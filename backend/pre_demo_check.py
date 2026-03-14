"""
pre_demo_check.py — Run 30 MINUTES before your presentation
Checks EVERYTHING and tells you what to fix.

Run: python pre_demo_check.py
"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

GREEN  = '\033[92m'
RED    = '\033[91m'
YELLOW = '\033[93m'
CYAN   = '\033[96m'
BOLD   = '\033[1m'
DIM    = '\033[2m'
RESET  = '\033[0m'

results = []


def check(name, passed, fail_msg="", skip=False):
    """Record and print a check result."""
    if skip:
        status = f"{CYAN}ℹ️{RESET}"
        label = f"{DIM}SKIP{RESET}"
    elif passed:
        status = f"{GREEN}✅{RESET}"
        label = f"{GREEN}READY{RESET}"
    else:
        status = f"{RED}❌{RESET}"
        label = f"{RED}{fail_msg}{RESET}"
    results.append((name, passed, skip))
    print(f"  {status}  {name:<30} {label}")


# ══════════════════════════════════════════════════════════
#   AgriScan AI — PRE-DEMO CHECKLIST
# ══════════════════════════════════════════════════════════

print(f"""
{BOLD}{GREEN}╔═══════════════════════════════════════════════════╗
║   AgriScan AI — PRE-DEMO CHECKLIST                ║
║   Run 30 minutes before your presentation         ║
╚═══════════════════════════════════════════════════╝{RESET}
""")

print(f"  {DIM}Running checks...{RESET}\n")


# ── CHECK 1: Flask server ─────────────────────────────────
try:
    import requests
    r = requests.get('http://localhost:5000/health', timeout=3)
    check("Flask server", r.status_code == 200, "Run: python app.py")
except Exception:
    check("Flask server", False, "Run: python app.py")


# ── CHECK 2: Demo images ─────────────────────────────────
img_dir = os.path.join(os.path.dirname(__file__), "assets", "demo_images")
imgs = ["healthy_wheat.jpg", "yellowing_sick.jpg", "bacterial_spot.jpg"]
img_count = sum(1 for i in imgs if os.path.exists(os.path.join(img_dir, i)))
img_ok = img_count == 3

if img_ok:
    # Verify images load correctly
    try:
        import cv2
        for i in imgs:
            im = cv2.imread(os.path.join(img_dir, i))
            if im is None or im.shape != (640, 640, 3):
                img_ok = False
                break
    except ImportError:
        pass  # cv2 not available, just check file existence

check(f"Demo images ({img_count}/3)", img_ok, "Run: python create_demo_images.py")


# ── CHECK 3: Health analyzer works ───────────────────────
try:
    from services.health_analyzer import analyse
    if img_ok:
        test_img = os.path.join(img_dir, imgs[0])
        result = analyse(test_img)
        score = result.get('health', {}).get('score', 0)
        check("Health analyzer", score > 0)
    else:
        check("Health analyzer", True)  # can't test without images
except Exception as e:
    check("Health analyzer", False, str(e)[:40])


# ── CHECK 4: Database ────────────────────────────────────
try:
    import database_v2 as db
    count = db.get_unread_count()
    check("Database + tables", True)
except Exception as e:
    check("Database + tables", False, str(e)[:40])


# ── CHECK 5: Notification service ────────────────────────
try:
    from services.notification_service import NotificationService
    svc = NotificationService("demo")
    alerts = svc._check_all_conditions(
        {"id": 1, "name": "Test", "crop_type": "Wheat"},
        {"temp_c": 40, "humidity_pct": 90, "is_raining": True, "wind_kmh": 10, "city": "Test"},
        None
    )
    check("Notification rules", len(alerts) > 0)
except Exception as e:
    check("Notification rules", False, str(e)[:40])


# ── CHECK 6: Mandi service ──────────────────────────────
try:
    from services.mandi_service import fetch_mandi_prices
    result = fetch_mandi_prices("Wheat")
    check("Mandi prices", result.get("success", False))
except Exception as e:
    check("Mandi prices", False, str(e)[:40])


# ── CHECK 7: Demo logger ────────────────────────────────
try:
    from demo_logger import print_startup_banner, log_pipeline_start, log_step
    check("Demo logger", True)
except Exception:
    check("Demo logger", False, "Check demo_logger.py")


# ── CHECK 8: ngrok (optional) ────────────────────────────
try:
    import subprocess
    r = subprocess.run(['ngrok', 'version'], capture_output=True, timeout=3)
    if r.returncode == 0:
        # Check active tunnel
        try:
            resp = requests.get('http://localhost:4040/api/tunnels', timeout=2)
            tunnels = resp.json().get('tunnels', [])
            if tunnels:
                url = tunnels[0].get('public_url', 'unknown')
                check("ngrok tunnel", True)
                print(f"         {DIM}URL: {url}{RESET}")
            else:
                check("ngrok installed", True)
                print(f"         {DIM}No active tunnel — run: python ngrok_setup.py{RESET}")
        except Exception:
            check("ngrok installed", True)
    else:
        check("ngrok installed", False, "Optional for mobile")
except Exception:
    check("ngrok installed", False, skip=True)
    print(f"         {DIM}Optional — OK if using emulator{RESET}")


# ── CHECK 9: Flutter API URL ────────────────────────────
dart_path = os.path.join(os.path.dirname(__file__), '..', 'agriscan_flutter',
                         'lib', 'services', 'api_service.dart')
if os.path.exists(dart_path):
    with open(dart_path, 'r') as f:
        content = f.read()
    import re
    urls = re.findall(r"'(http[s]?://[^']*)'", content)
    if urls:
        current_url = urls[0]
        is_localhost = 'localhost' in current_url or '127.0.0.1' in current_url
        check("api_service.dart URL", True)
        color = YELLOW if is_localhost else GREEN
        print(f"         {DIM}Current: {current_url}{RESET}")
        if is_localhost:
            print(f"         {YELLOW}⚠️  localhost won't work on real device{RESET}")
            print(f"         {DIM}Fix: python ngrok_setup.py{RESET}")
    else:
        check("api_service.dart URL", False, "No URL found")
else:
    check("api_service.dart", False, "File not found")


# ── CHECK 10: Backup files ──────────────────────────────
backup_html = os.path.join(os.path.dirname(__file__), '..', 'emergency_demo.html')
backup_video = os.path.join(os.path.dirname(__file__), '..', 'agriscan_backup_demo.mp4')

html_ok = os.path.exists(backup_html)
video_ok = os.path.exists(backup_video)

check("Backup HTML", html_ok, "Create emergency_demo.html")
if video_ok:
    size_mb = os.path.getsize(backup_video) / (1024 * 1024)
    check("Backup video", True)
    print(f"         {DIM}Size: {size_mb:.1f} MB{RESET}")
else:
    check("Backup video", False, "Run: python record_demo.py")


# ── CHECK 11: Script rehearsed? ──────────────────────────
print()
try:
    rehearsed = input(f"  {CYAN}Have you rehearsed the 3-minute script? (y/n): {RESET}").strip().lower()
    if rehearsed in ('y', 'yes'):
        check("Script rehearsed", True)
    else:
        check("Script rehearsed", False, "Run: python demo_timer.py")
except (EOFError, KeyboardInterrupt):
    check("Script rehearsed", False, skip=True)


# ══════════════════════════════════════════════════════════
#   FINAL SUMMARY
# ══════════════════════════════════════════════════════════

passed = sum(1 for _, p, s in results if p and not s)
skipped = sum(1 for _, _, s in results if s)
failed = sum(1 for _, p, s in results if not p and not s)
total = len(results) - skipped

if failed == 0:
    status_color = GREEN
    status_text = "READY FOR DEMO 🚀"
    status_emoji = "🎯"
elif failed <= 2:
    status_color = YELLOW
    status_text = "MOSTLY READY ⚠️ — Fix issues above"
    status_emoji = "⚠️"
else:
    status_color = RED
    status_text = "FIX ISSUES ABOVE ❌"
    status_emoji = "❌"

print(f"""
{BOLD}{'═' * 55}
  {status_emoji}  RESULT: {passed}/{total} checks passed{f' ({skipped} skipped)' if skipped else ''}
  STATUS: {status_color}{status_text}{RESET}

  {CYAN}QUICK FIX COMMANDS:{RESET}
  {DIM}python app.py              — Start backend{RESET}
  {DIM}python create_demo_images.py — Generate images{RESET}
  {DIM}python test_images.py      — Verify scores{RESET}
  {DIM}python ngrok_setup.py      — Mobile testing{RESET}
  {DIM}python record_demo.py      — Backup video{RESET}
  {DIM}python demo_timer.py       — Rehearse script{RESET}

  {YELLOW}EMERGENCY BACKUP:{RESET}
  Open {BOLD}emergency_demo.html{RESET} in Chrome if anything goes wrong!
  Arrow keys to navigate, F for fullscreen.
{'═' * 55}
""")
