"""
ngrok_setup.py — Auto ngrok tunnel for mobile demo testing
Run: python ngrok_setup.py
Automatically: checks Flask, starts ngrok, updates Flutter URL, prints QR
"""
import subprocess, requests, time, sys, os, re


GREEN  = '\033[92m'
RED    = '\033[91m'
YELLOW = '\033[93m'
CYAN   = '\033[96m'
BOLD   = '\033[1m'
DIM    = '\033[2m'
RESET  = '\033[0m'


def check_flask():
    """Check if Flask backend is running."""
    try:
        r = requests.get('http://localhost:5000/health', timeout=3)
        if r.status_code == 200:
            print(f"[NGROK] {GREEN}✅ Flask server is ONLINE{RESET}")
            return True
    except Exception:
        pass
    print(f"[NGROK] {RED}❌ Flask server not running!{RESET}")
    print(f"[NGROK]    Fix: python app.py")
    return False


def check_ngrok():
    """Check if ngrok is installed."""
    try:
        result = subprocess.run(['ngrok', 'version'], capture_output=True, text=True, timeout=5)
        if result.returncode == 0:
            print(f"[NGROK] {GREEN}✅ ngrok installed: {result.stdout.strip()}{RESET}")
            return True
    except FileNotFoundError:
        pass
    print(f"[NGROK] {RED}❌ ngrok not found!{RESET}")
    print(f"[NGROK]    Download: https://ngrok.com/download")
    print(f"[NGROK]    Windows:  choco install ngrok")
    print(f"[NGROK]    Mac:      brew install ngrok")
    print(f"[NGROK]    Linux:    snap install ngrok")
    print(f"[NGROK]    After install: ngrok config add-authtoken YOUR_TOKEN")
    return False


def check_ngrok_auth():
    """Check if ngrok authtoken is configured."""
    # Try default config locations
    home = os.path.expanduser("~")
    config_paths = [
        os.path.join(home, '.ngrok2', 'ngrok.yml'),
        os.path.join(home, '.config', 'ngrok', 'ngrok.yml'),
        os.path.join(home, 'AppData', 'Local', 'ngrok', 'ngrok.yml'),
    ]
    for p in config_paths:
        if os.path.exists(p):
            with open(p, 'r') as f:
                content = f.read()
            if 'authtoken' in content:
                print(f"[NGROK] {GREEN}✅ Auth token configured{RESET}")
                return True
    print(f"[NGROK] {YELLOW}⚠️  Auth token not found{RESET}")
    print(f"[NGROK]    1. Sign up free: https://dashboard.ngrok.com/signup")
    print(f"[NGROK]    2. Copy your token from: https://dashboard.ngrok.com/get-started/your-authtoken")
    print(f"[NGROK]    3. Run: ngrok config add-authtoken YOUR_TOKEN")
    return False


def start_ngrok(port=5000):
    """Start ngrok tunnel and return public URL."""
    # Kill existing ngrok
    if os.name == 'nt':
        subprocess.run(['taskkill', '/f', '/im', 'ngrok.exe'], capture_output=True)
    else:
        subprocess.run(['pkill', '-f', 'ngrok'], capture_output=True)
    time.sleep(1)

    # Start ngrok in background
    proc = subprocess.Popen(
        ['ngrok', 'http', str(port)],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
    )
    print(f"[NGROK] Starting tunnel...")
    time.sleep(4)

    # Get URL from ngrok local API
    try:
        resp = requests.get('http://localhost:4040/api/tunnels', timeout=5)
        tunnels = resp.json().get('tunnels', [])
        for t in tunnels:
            if t.get('proto') == 'https':
                url = t['public_url']
                print(f"[NGROK] {GREEN}✅ Tunnel active!{RESET}")
                print(f"[NGROK] {BOLD}Public URL: {url}{RESET}")
                print(f"[NGROK] Mobile test: {url}/health")
                return url, proc
    except Exception as e:
        print(f"[NGROK] {RED}❌ Could not get tunnel URL: {e}{RESET}")
    return None, proc


def update_flutter_url(new_url):
    """Update api_service.dart with ngrok URL."""
    dart_path = os.path.join(os.path.dirname(__file__), '..', 'agriscan_flutter',
                             'lib', 'services', 'api_service.dart')
    if not os.path.exists(dart_path):
        print(f"[NGROK] {YELLOW}⚠️  api_service.dart not found at {dart_path}{RESET}")
        return False
    with open(dart_path, 'r') as f:
        content = f.read()
    updated = re.sub(r"'http[s]?://[^']*'", f"'{new_url}'", content, count=1)
    with open(dart_path, 'w') as f:
        f.write(updated)
    print(f"[NGROK] {GREEN}✅ api_service.dart updated with: {new_url}{RESET}")
    print(f"[NGROK]    Run 'flutter run' to use new URL")
    return True


def print_qr_url(url):
    """Print URL as QR code in terminal — scan with phone camera."""
    try:
        import qrcode
        qr = qrcode.QRCode(
            version=1,
            error_correction=qrcode.constants.ERROR_CORRECT_L,
            box_size=1,
            border=1,
        )
        qr.add_data(url + '/health')
        qr.make(fit=True)
        qr.print_ascii(invert=True)
        print(f"\n{CYAN}  Scan QR with phone camera to test: {url}/health{RESET}")
    except ImportError:
        print(f"\n[NGROK] {DIM}To install QR support: pip install qrcode{RESET}")
        print(f"[NGROK] Test on phone browser: {url}/health")
        print(f"[NGROK] If it returns JSON, phone can reach backend ✅")


if __name__ == "__main__":
    print(f"""
{BOLD}{GREEN}╔═══════════════════════════════════════════╗
║   AgriScan AI — Mobile Demo Setup (ngrok) ║
╚═══════════════════════════════════════════╝{RESET}
""")

    if not check_flask():
        print(f"\n{RED}Start Flask first: python app.py{RESET}")
        sys.exit(1)

    if not check_ngrok():
        sys.exit(1)

    check_ngrok_auth()

    url, proc = start_ngrok(5000)
    if url:
        update_flutter_url(url)
        print_qr_url(url)

        print(f"""
{BOLD}[NGROK] DEMO DAY COMMANDS:{RESET}
{'─' * 45}
{CYAN}Terminal 1 (keep open all day):{RESET}
  python app.py

{CYAN}Terminal 2 (run once):{RESET}
  python ngrok_setup.py

{CYAN}Terminal 3 (Flutter):{RESET}
  flutter run --release
{'─' * 45}
{GREEN}[NGROK] Monitor: http://localhost:4040{RESET}
{DIM}[NGROK] This shows all requests in real-time!{RESET}
{YELLOW}[NGROK] Press Ctrl+C to stop ngrok{RESET}
""")
        try:
            while True:
                time.sleep(1)
        except KeyboardInterrupt:
            print(f"\n[NGROK] Stopping tunnel...")
            proc.terminate()
            print(f"[NGROK] Done. Tunnel closed.")
    else:
        print(f"[NGROK] {RED}❌ Failed to create tunnel{RESET}")
        if proc:
            proc.terminate()
