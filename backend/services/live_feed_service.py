import base64
from datetime import datetime

try:
    import cv2
    import numpy as np
except ImportError:
    cv2 = None
    np = None

DEMO_FRAME_COLORS = [
    (1, 85, "Flying North — field looks healthy"),
    (2, 82, "North zone — good vegetation"),
    (3, 78, "Center zone — normal growth"),
    (4, 61, "West zone — some yellowing detected"),
    (5, 45, "South-West — stress area found!"),
    (6, 38, "ALERT: Disease pattern detected"),
    (7, 42, "Zooming in on affected area"),
    (8, 65, "Moving to next zone — East"),
    (9, 80, "East zone — healthy crop"),
    (10, 72, "Flight complete — returning home"),
]


def get_demo_frame(frame_num: int) -> dict:
    if cv2 is None or np is None:
        frame_num = 1 if frame_num < 1 or frame_num > 10 else frame_num
        _, score, msg = DEMO_FRAME_COLORS[frame_num - 1]
        return {
            "frame": frame_num,
            "frame_b64": "",
            "health_score": score,
            "message": msg,
            "disease_detected": score < 55,
            "alert_level": "CRITICAL" if score < 40 else "WARNING" if score < 60 else "NORMAL",
            "timestamp": datetime.now().isoformat(),
            "source": "demo_no_cv2",
        }

    try:
        if frame_num < 1:
            frame_num = 1
        if frame_num > 10:
            frame_num = 1

        _, score, msg = DEMO_FRAME_COLORS[frame_num - 1]

        h, w = 360, 640
        img = np.zeros((h, w, 3), dtype=np.uint8)
        img[:, :] = (34, 139, 34)

        noise = np.random.randint(-20, 20, (h, w, 3), dtype=np.int16)
        img = np.clip(img.astype(np.int16) + noise, 0, 255).astype(np.uint8)

        if score < 70:
            stressed_area = int((100 - score) / 100 * (h // 2))
            stress_y = h - stressed_area
            img[stress_y:, w // 3: 2 * w // 3] = (100, 160, 50)

        if score < 50:
            for _ in range(5):
                x = np.random.randint(w // 3, 2 * w // 3)
                y = np.random.randint(h // 2, h)
                cv2.circle(img, (x, y), np.random.randint(15, 35), (60, 80, 180), -1)

        cv2.line(img, (w // 3, 0), (w // 3, h), (255, 255, 255), 1)
        cv2.line(img, (2 * w // 3, 0), (2 * w // 3, h), (255, 255, 255), 1)
        cv2.line(img, (0, h // 3), (w, h // 3), (255, 255, 255), 1)
        cv2.line(img, (0, 2 * h // 3), (w, 2 * h // 3), (255, 255, 255), 1)

        if score < 55:
            x1, y1 = w // 3, h // 2
            x2, y2 = 2 * w // 3, h - 20
            cv2.rectangle(img, (x1, y1), (x2, y2), (0, 0, 255), 3)
            cv2.putText(img, "DISEASE DETECTED", (x1 + 5, y1 + 25), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 0, 255), 2)

        cv2.rectangle(img, (0, 0), (w, 45), (0, 0, 0), -1)
        cv2.putText(img, f"Health: {score}%", (10, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (255, 255, 255), 2)
        cv2.putText(img, f"Frame {frame_num}/10", (w - 140, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (200, 200, 200), 1)

        _, buf = cv2.imencode('.jpg', img, [cv2.IMWRITE_JPEG_QUALITY, 75])
        frame_b64 = base64.b64encode(buf).decode()

        return {
            "frame": frame_num,
            "frame_b64": frame_b64,
            "health_score": score,
            "message": msg,
            "disease_detected": score < 55,
            "alert_level": "CRITICAL" if score < 40 else "WARNING" if score < 60 else "NORMAL",
            "timestamp": datetime.now().isoformat(),
            "source": "simulated_live_feed",
        }
    except Exception:
        return {
            "frame": 1,
            "frame_b64": "",
            "health_score": 72,
            "message": "Demo fallback frame",
            "disease_detected": False,
            "alert_level": "NORMAL",
            "timestamp": datetime.now().isoformat(),
            "source": "demo_fallback",
        }


def analyze_live_frame(image_bytes: bytes) -> dict:
    if cv2 is None or np is None:
        return get_demo_frame(1)

    try:
        img_arr = np.frombuffer(image_bytes, np.uint8)
        img = cv2.imdecode(img_arr, cv2.IMREAD_COLOR)
        if img is None:
            return get_demo_frame(1)

        rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
        r = rgb[:, :, 0].astype(float)
        g = rgb[:, :, 1].astype(float)
        b = rgb[:, :, 2].astype(float)

        exg = 2 * g - r - b
        health = min(int(np.clip((np.mean(exg) + 100) / 200 * 100, 0, 100)), 100)

        _, buf = cv2.imencode('.jpg', img, [cv2.IMWRITE_JPEG_QUALITY, 60])
        frame_b64 = base64.b64encode(buf).decode()

        return {
            "frame_b64": frame_b64,
            "health_score": health,
            "disease_detected": health < 55,
            "alert_level": "CRITICAL" if health < 40 else "WARNING" if health < 60 else "NORMAL",
            "timestamp": datetime.now().isoformat(),
            "source": "live_frame_analysis",
        }
    except Exception:
        return get_demo_frame(1)
