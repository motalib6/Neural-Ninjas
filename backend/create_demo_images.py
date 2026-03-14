"""
create_demo_images.py — Generate 3 synthetic demo images for AgriScan AI
Uses ONLY cv2 + numpy (already installed)
Each image is 640x640 with realistic textures for predictable demo output
"""
import cv2
import numpy as np
import os

OUTPUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "demo_images")


# ── Utility Functions ─────────────────────────────────────────────────────────

def add_noise_texture(img, intensity=15):
    """Add realistic noise/grain to avoid flat colors."""
    noise = np.random.randint(-intensity, intensity, img.shape, dtype=np.int16)
    noisy = np.clip(img.astype(np.int16) + noise, 0, 255).astype(np.uint8)
    return cv2.GaussianBlur(noisy, (3, 3), 0.5)


def draw_leaf_veins(img, count=12):
    """Draw darker green vein-like lines for realism — branching pattern."""
    h, w = img.shape[:2]
    for _ in range(count):
        # Main vein
        x1, y1 = np.random.randint(0, w), np.random.randint(0, h)
        angle = np.random.uniform(0, 2 * np.pi)
        length = np.random.randint(100, 300)
        x2 = int(x1 + length * np.cos(angle))
        y2 = int(y1 + length * np.sin(angle))
        color = (0, np.random.randint(60, 100), 0)  # dark green
        thickness = np.random.randint(1, 3)
        cv2.line(img, (x1, y1), (x2, y2), color, thickness, cv2.LINE_AA)

        # Side branches
        for j in range(3):
            frac = np.random.uniform(0.2, 0.8)
            bx = int(x1 + frac * (x2 - x1))
            by = int(y1 + frac * (y2 - y1))
            branch_angle = angle + np.random.uniform(-1.0, 1.0)
            bl = np.random.randint(30, 80)
            bx2 = int(bx + bl * np.cos(branch_angle))
            by2 = int(by + bl * np.sin(branch_angle))
            cv2.line(img, (bx, by), (bx2, by2), color, 1, cv2.LINE_AA)
    return img


def add_brightness_variation(img, patches=30):
    """Add organic brightness variation across the image."""
    h, w = img.shape[:2]
    overlay = img.copy().astype(np.float32)
    for _ in range(patches):
        cx = np.random.randint(0, w)
        cy = np.random.randint(0, h)
        radius = np.random.randint(40, 150)
        brightness = np.random.uniform(0.85, 1.15)
        mask = np.zeros((h, w), dtype=np.float32)
        cv2.circle(mask, (cx, cy), radius, 1.0, -1)
        mask = cv2.GaussianBlur(mask, (51, 51), 25)
        for c in range(3):
            overlay[:, :, c] = overlay[:, :, c] * (1 + (brightness - 1) * mask)
    return np.clip(overlay, 0, 255).astype(np.uint8)


# ── Image 1: Healthy Wheat ────────────────────────────────────────────────────

def create_healthy_image(path):
    """
    IMAGE 1: Healthy wheat — mostly green
    Color distribution:
      72% bright green (HSV: 40-80 hue, high saturation)
      15% dark green (healthy shadows)
      8% light green (new growth)
      5% brown (stems/soil — normal)
    Expected output: health_score > 75, N=Optimal, disease=Healthy
    """
    img = np.zeros((640, 640, 3), dtype=np.uint8)

    # 72% bright green base
    img[:, :] = (30, 160, 50)  # BGR: green

    # Add large-area brightness variation (patches of darker/lighter green)
    for _ in range(50):
        cx, cy = np.random.randint(50, 590), np.random.randint(50, 590)
        radius = np.random.randint(30, 120)
        green_val = np.random.randint(130, 200)
        blue_val = np.random.randint(15, 40)
        red_val = np.random.randint(25, 55)
        cv2.circle(img, (cx, cy), radius, (blue_val, green_val, red_val), -1)

    # 15% dark green (healthy shadows)
    for _ in range(20):
        cx, cy = np.random.randint(0, 640), np.random.randint(0, 640)
        radius = np.random.randint(25, 70)
        cv2.circle(img, (cx, cy), radius, (15, 100, 20), -1)

    # 8% light green (new growth patches — fresh leaves)
    for _ in range(18):
        cx, cy = np.random.randint(0, 640), np.random.randint(0, 640)
        radius = np.random.randint(20, 55)
        cv2.circle(img, (cx, cy), radius, (50, 220, 80), -1)

    # 5% brown (stems/soil — normal, small patches)
    for _ in range(10):
        cx, cy = np.random.randint(0, 640), np.random.randint(0, 640)
        r = np.random.randint(8, 25)
        cv2.circle(img, (cx, cy), r, (30, 80, 120), -1)

    # Add leaf veins (darker green lines with branches)
    img = draw_leaf_veins(img, 18)

    # Add brightness variation
    img = add_brightness_variation(img, 25)

    # Add texture noise
    img = add_noise_texture(img, 12)

    # Slight blur for realism
    img = cv2.GaussianBlur(img, (5, 5), 1)

    cv2.imwrite(path, img, [cv2.IMWRITE_JPEG_QUALITY, 95])
    size_kb = os.path.getsize(path) // 1024
    print(f"[DEMO] ✅ healthy_wheat.jpg — 640x640 — {size_kb}KB")
    print(f"        Expected: health_score~82, N=Optimal, disease=Healthy")


# ── Image 2: Yellowing/Sick Plant ─────────────────────────────────────────────

def create_yellowing_image(path):
    """
    IMAGE 2: Yellowing/sick plant — nitrogen deficiency
    Color distribution:
      38% green (some health remaining)
      34% yellow (HSV: 20-35 hue) — nitrogen deficiency chlorosis
      18% light brown (stress damage)
      10% dark patches
    Expected output: health_score 40-55, N=Low or Critical, 
      disease=possible fungal or nutrient deficiency
    Realistic: yellow patches spread from leaf edges inward
    """
    img = np.zeros((640, 640, 3), dtype=np.uint8)

    # ~45% green base
    img[:, :] = (28, 138, 38)

    # Add green variation (smaller patches)
    for _ in range(20):
        cx, cy = np.random.randint(0, 640), np.random.randint(0, 640)
        r = np.random.randint(25, 70)
        cv2.circle(img, (cx, cy), r, (22, np.random.randint(110, 160), 32), -1)

    # ~30-35% yellow patches — enough to drop health score to 40-55
    for _ in range(28):
        cx, cy = np.random.randint(0, 640), np.random.randint(0, 640)
        axes = (np.random.randint(28, 70), np.random.randint(18, 52))
        angle = np.random.randint(0, 360)
        yellow_g = np.random.randint(190, 230)
        yellow_r = np.random.randint(200, 240)
        cv2.ellipse(img, (cx, cy), axes, angle, 0, 360, (0, yellow_g, yellow_r), -1)

    # Edge-based chlorosis
    for _ in range(8):
        edge = np.random.choice(['top', 'bottom', 'left', 'right'])
        if edge == 'top':
            cx, cy = np.random.randint(0, 640), np.random.randint(0, 80)
        elif edge == 'bottom':
            cx, cy = np.random.randint(0, 640), np.random.randint(560, 640)
        elif edge == 'left':
            cx, cy = np.random.randint(0, 80), np.random.randint(0, 640)
        else:
            cx, cy = np.random.randint(560, 640), np.random.randint(0, 640)
        r = np.random.randint(35, 80)
        cv2.circle(img, (cx, cy), r, (0, 210, 230), -1)

    # Blend yellow with surroundings (smooth transition)
    img = cv2.GaussianBlur(img, (11, 11), 3)

    # ~15% light brown stress damage
    for _ in range(22):
        cx, cy = np.random.randint(0, 640), np.random.randint(0, 640)
        r = np.random.randint(10, 30)
        brown_b = np.random.randint(20, 50)
        brown_g = np.random.randint(80, 120)
        brown_r = np.random.randint(140, 180)
        cv2.circle(img, (cx, cy), r, (brown_b, brown_g, brown_r), -1)

    # ~8% dark patches (dead tissue)
    for _ in range(10):
        cx, cy = np.random.randint(0, 640), np.random.randint(0, 640)
        r = np.random.randint(6, 18)
        cv2.circle(img, (cx, cy), r, (15, 40, 50), -1)

    # Add subtle texture
    img = add_noise_texture(img, 15)
    img = cv2.GaussianBlur(img, (5, 5), 1)

    cv2.imwrite(path, img, [cv2.IMWRITE_JPEG_QUALITY, 95])
    size_kb = os.path.getsize(path) // 1024
    print(f"[DEMO] ✅ yellowing_sick.jpg — 640x640 — {size_kb}KB")
    print(f"        Expected: health_score~47, N=Low, disease=Nutrient Deficiency")


# ── Image 3: Bacterial/Fungal Spots ───────────────────────────────────────────

def create_bacterial_image(path):
    """
    IMAGE 3: Bacterial/fungal spots — disease infected
    Color distribution:
      45% green
      25% brown-orange circular spots (HSV: 10-20)
      20% dark brown lesions
      10% yellow halo around spots
    Expected output: health_score 30-50, disease=Bacterial/Fungal,
      severity=High, P=Low or K=Low
    Realistic: spots have irregular edges, not perfect circles
    """
    img = np.zeros((640, 640, 3), dtype=np.uint8)

    # ~50% green base
    img[:, :] = (35, 148, 45)

    # Add green variation for base
    for _ in range(20):
        cx, cy = np.random.randint(0, 640), np.random.randint(0, 640)
        r = np.random.randint(35, 90)
        cv2.circle(img, (cx, cy), r, (25, np.random.randint(120, 175), 35), -1)

    # ~25% brown-orange circular spots with irregular edges
    spot_count = np.random.randint(35, 45)
    for _ in range(spot_count):
        cx, cy = np.random.randint(30, 610), np.random.randint(30, 610)
        r = np.random.randint(18, 42)

        # Yellow halo ring around each spot
        halo_r = r + np.random.randint(5, 10)
        cv2.circle(img, (cx, cy), halo_r, (0, 170, 195), -1)

        # Brown-orange spot body — irregular edges
        for _ in range(np.random.randint(3, 6)):
            ox = cx + np.random.randint(-7, 7)
            oy = cy + np.random.randint(-7, 7)
            or_ = r + np.random.randint(-8, 4)
            or_ = max(or_, 5)
            axes = (or_, max(or_ + np.random.randint(-6, 6), 4))
            angle = np.random.randint(0, 360)
            b = np.random.randint(8, 25)
            g = np.random.randint(45, 80)
            rv = np.random.randint(115, 160)
            cv2.ellipse(img, (ox, oy), axes, angle, 0, 360, (b, g, rv), -1)

        # Dark center lesion
        center_r = max(r // 3, 4)
        cv2.circle(img, (cx, cy), center_r, (8, 22, 38), -1)

    # Additional scattered dark brown lesions
    for _ in range(18):
        cx, cy = np.random.randint(10, 630), np.random.randint(10, 630)
        r = np.random.randint(6, 16)
        cv2.circle(img, (cx, cy), r, (12, 32, 52), -1)

    # Texture + slight blur
    img = add_noise_texture(img, 16)
    img = cv2.GaussianBlur(img, (3, 3), 0.8)

    cv2.imwrite(path, img, [cv2.IMWRITE_JPEG_QUALITY, 95])
    size_kb = os.path.getsize(path) // 1024
    print(f"[DEMO] ✅ bacterial_spot.jpg — 640x640 — {size_kb}KB")
    print(f"        Expected: health_score~38, N=Optimal, P=Low, disease=Fungal risk")


# ── Main ──────────────────────────────────────────────────────────────────────

if __name__ == "__main__":
    print("[DEMO] Creating demo images for AgriScan AI...")
    os.makedirs(OUTPUT_DIR, exist_ok=True)

    create_healthy_image(os.path.join(OUTPUT_DIR, "healthy_wheat.jpg"))
    create_yellowing_image(os.path.join(OUTPUT_DIR, "yellowing_sick.jpg"))
    create_bacterial_image(os.path.join(OUTPUT_DIR, "bacterial_spot.jpg"))

    # Verify all images open correctly
    print()
    all_ok = True
    for fname in ["healthy_wheat.jpg", "yellowing_sick.jpg", "bacterial_spot.jpg"]:
        fpath = os.path.join(OUTPUT_DIR, fname)
        img = cv2.imread(fpath)
        if img is None or img.shape != (640, 640, 3):
            print(f"[DEMO] ❌ {fname} — FAILED TO LOAD!")
            all_ok = False

    if all_ok:
        print(f"[DEMO] 🎯 All 3 demo images ready!")
        print(f"[DEMO] Location: {OUTPUT_DIR}")
        print(f"[DEMO] Test command: python test_images.py")
    else:
        print("[DEMO] ❌ Some images failed!")
