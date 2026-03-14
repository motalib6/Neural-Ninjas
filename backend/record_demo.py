"""
record_demo.py — Create a backup demo video using cv2
Generates an MP4 video from slides + captions
Run: python record_demo.py
"""
import cv2
import numpy as np
import os

OUTPUT_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'agriscan_backup_demo.mp4')
DEMO_IMG_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'assets', 'demo_images')
FPS = 30
W, H = 1280, 720


def create_slide(text_lines, caption="", bg_color=(10, 26, 10), duration_sec=8):
    """Create frames for one slide."""
    frames = []
    frame = np.full((H, W, 3), bg_color, dtype=np.uint8)

    # Title area
    y_start = 200
    for i, line in enumerate(text_lines):
        if not line:
            continue
        font_scale = 1.8 if i == 0 else 1.0
        thickness = 3 if i == 0 else 2
        color = (76, 175, 80) if i == 0 else (200, 200, 200)
        text_size = cv2.getTextSize(line, cv2.FONT_HERSHEY_SIMPLEX, font_scale, thickness)[0]
        x = (W - text_size[0]) // 2
        y = y_start + i * 60
        cv2.putText(frame, line, (x, y), cv2.FONT_HERSHEY_SIMPLEX, font_scale, color, thickness, cv2.LINE_AA)

    # Caption bar at bottom
    if caption:
        cv2.rectangle(frame, (0, H - 80), (W, H), (0, 0, 0), -1)
        cv2.putText(frame, caption, (30, H - 25), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (180, 180, 180), 1, cv2.LINE_AA)

    # Green accent line at top
    cv2.rectangle(frame, (0, 0), (W, 4), (76, 175, 80), -1)

    for _ in range(FPS * duration_sec):
        frames.append(frame)
    return frames


def main():
    print("[VIDEO] Creating AgriScan AI demo video...")
    all_frames = []

    slides = [
        (["AgriScan AI", "", "Drone-to-Decision Intelligence", "Precision Agriculture"], "HYPERSPACE INNOVATION HACKATHON 2026", 6),
        (["The Problem", "", "Rs 50,000 Crore", "Lost in crop yield every year in India"], "Farmers can't see leaf-level problems until it's too late", 6),
        (["5-Step AI Pipeline", "", "1. YOLOv8 Disease Detection (38 classes)", "2. OpenCV NPK Health Analysis", "3. OpenWeatherMap Live Weather", "4. Decision Engine (Actions)", "5. Random Forest Yield Prediction"], "All models run locally — zero cloud cost", 8),
        (["Disease Detection", "", "Early Blight Detected", "Confidence: 74.5%  |  Severity: HIGH"], "YOLOv8 trained on PlantVillage — 54,306 images", 8),
        (["Health Analysis", "", "Health Score: 52%", "Nitrogen: LOW (34%) — Chlorosis detected", "Phosphorus: OPTIMAL (68%)", "Potassium: LOW (41%)"], "OpenCV HSV analysis — real-time color measurement", 10),
        (["Live Weather — Nagpur", "", "Temperature: 34.2 C", "Humidity: 84%  |  Light Rain", "Heat stress + high humidity = fungal risk"], "OpenWeatherMap API — real-time data", 8),
        (["Yield Prediction", "", "Predicted: 3.18 Tons/Ha", "Base: 4.50 T/Ha  |  Loss: 29.3%", "Economic Loss: Rs 61,530", "", "4.5 x 0.58 x 0.90 x 0.93 = 3.18"], "Random Forest trained on Indian yield data 1997-2020", 10),
        (["Action Plan", "", "1. URGENT: Apply Urea 30 kg/acre (3 days)", "2. Fungicide for Early Blight", "3. Irrigate before 8 AM tomorrow", "4. Apply MOP 10 kg/acre"], "AI-generated actionable recommendations", 8),
        (["Mandi Price Tracker", "", "Wheat: Rs 2,280/quintal", "MSP: Rs 2,275 — Rate MSP se upar hai", "Source: Government AGMARKNET API"], "Live market prices from data.gov.in", 8),
        (["Smart Notifications", "", "Baarish Alert — Potassium leaching risk", "Garmi Alert — 40C, sinchai zaroori", "NPK Alert — Nitrogen kam hai", "APScheduler: Auto-check every 30 min"], "Background weather monitoring for all farmers", 8),
        (["Testing and Quality", "", "25/25 Automated Tests PASSED", "Zero cloud cost  |  SQLite database", "Works offline with Demo Mode"], "Production-ready quality assurance", 6),
        (["Revenue Model", "", "Rs 499/month/farmer", "140M Indian farmers", "0.1% adoption = Rs 7 Cr ARR"], "PMFBY integration | Seed company data licensing", 8),
        (["AgriScan AI", "", "The Bloomberg Terminal", "for Indian Farming", "", "Thank You"], "Every day this doesn't exist, farmers lose money. We are changing that.", 6),
    ]

    for text, caption, dur in slides:
        all_frames.extend(create_slide(text, caption, duration_sec=dur))
        print(f"  + Slide: {text[0]} ({dur}s)")

    # Write video
    print(f"\n[VIDEO] Encoding {len(all_frames)} frames...")
    fourcc = cv2.VideoWriter_fourcc(*'mp4v')
    out = cv2.VideoWriter(OUTPUT_PATH, fourcc, FPS, (W, H))
    for f in all_frames:
        out.write(f)
    out.release()

    total_sec = len(all_frames) // FPS
    size_mb = os.path.getsize(OUTPUT_PATH) / (1024 * 1024)
    print(f"\n[VIDEO] Done!")
    print(f"  File: {OUTPUT_PATH}")
    print(f"  Duration: {total_sec // 60}:{total_sec % 60:02d}")
    print(f"  Size: {size_mb:.1f} MB")
    print(f"\n[VIDEO] This is your BACKUP!")
    print(f"  If anything fails during demo, play this video.")


if __name__ == "__main__":
    main()
