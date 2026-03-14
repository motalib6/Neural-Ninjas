"""
database_v2.py — AgriScan AI Enhanced Database (SQLite)
HYPERSPACE INNOVATION HACKATHON 2026
═══════════════════════════════════════
Full CRUD with farmers, scans, model_logs tables.
Works without any external DB setup — pure SQLite.
"""

import sqlite3
import json
import os
import logging
from datetime import datetime
from pathlib import Path

logger = logging.getLogger(__name__)

DB_PATH = str(Path(__file__).parent / "agriscan_v2.db")


def _get_conn():
    """Get a new SQLite connection with row factory."""
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA foreign_keys=ON")
    return conn


def create_tables():
    """Create all required tables if they don't exist."""
    conn = _get_conn()
    cursor = conn.cursor()
    cursor.executescript("""
        CREATE TABLE IF NOT EXISTS farmers (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            name        TEXT NOT NULL,
            crop_type   TEXT DEFAULT 'Wheat',
            lat         REAL DEFAULT 20.5937,
            lon         REAL DEFAULT 78.9629,
            created_at  TEXT DEFAULT (datetime('now'))
        );

        CREATE TABLE IF NOT EXISTS scans (
            id                  INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id           INTEGER NOT NULL,
            image_path          TEXT,
            health_score        REAL DEFAULT 0,
            disease             TEXT DEFAULT 'None',
            disease_confidence  REAL DEFAULT 0,
            disease_severity    TEXT DEFAULT 'NONE',
            yield_prediction    REAL DEFAULT 0,
            yield_unit          TEXT DEFAULT 'Tons/Ha',
            economic_loss_inr   REAL DEFAULT 0,
            n_status            TEXT DEFAULT 'Optimal',
            p_status            TEXT DEFAULT 'Optimal',
            k_status            TEXT DEFAULT 'Optimal',
            weather_json        TEXT DEFAULT '{}',
            recommendations_json TEXT DEFAULT '[]',
            pipeline_time_s     REAL DEFAULT 0,
            created_at          TEXT DEFAULT (datetime('now')),
            FOREIGN KEY (farmer_id) REFERENCES farmers(id)
        );

        CREATE TABLE IF NOT EXISTS model_logs (
            id              INTEGER PRIMARY KEY AUTOINCREMENT,
            scan_id         INTEGER NOT NULL,
            model_name      TEXT NOT NULL,
            predicted_class TEXT,
            confidence      REAL DEFAULT 0,
            inference_time_ms REAL DEFAULT 0,
            created_at      TEXT DEFAULT (datetime('now')),
            FOREIGN KEY (scan_id) REFERENCES scans(id)
        );

        CREATE INDEX IF NOT EXISTS idx_scans_farmer ON scans(farmer_id);
        CREATE INDEX IF NOT EXISTS idx_model_logs_scan ON model_logs(scan_id);

        -- ── Notifications table (Smart Weather Alerts) ──────────────────
        CREATE TABLE IF NOT EXISTS notifications (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id   INTEGER DEFAULT 1,
            notif_type  TEXT    NOT NULL,
            priority    TEXT    DEFAULT 'medium',
            title       TEXT    NOT NULL,
            message     TEXT    NOT NULL,
            action      TEXT    DEFAULT '',
            is_read     INTEGER DEFAULT 0,
            created_at  TEXT    DEFAULT (datetime('now')),
            FOREIGN KEY (farmer_id) REFERENCES farmers(id)
        );

        -- ── Mandi prices cache table ────────────────────────────────────
        CREATE TABLE IF NOT EXISTS mandi_prices (
            id            INTEGER PRIMARY KEY AUTOINCREMENT,
            commodity     TEXT NOT NULL,
            market        TEXT NOT NULL,
            state         TEXT DEFAULT 'Maharashtra',
            min_price     REAL DEFAULT 0,
            max_price     REAL DEFAULT 0,
            modal_price   REAL DEFAULT 0,
            arrival_date  TEXT DEFAULT '',
            fetched_at    TEXT DEFAULT (datetime('now'))
        );

        CREATE INDEX IF NOT EXISTS idx_notif_farmer ON notifications(farmer_id);
        CREATE INDEX IF NOT EXISTS idx_notif_read ON notifications(is_read);
        CREATE INDEX IF NOT EXISTS idx_mandi_commodity ON mandi_prices(commodity);

        -- ── Officer App tables ──────────────────────────────────
        CREATE TABLE IF NOT EXISTS officers (
            id            INTEGER PRIMARY KEY AUTOINCREMENT,
            name          TEXT NOT NULL,
            employee_id   TEXT UNIQUE,
            area_state    TEXT,
            area_district TEXT,
            phone         TEXT,
            created_at    TEXT DEFAULT (datetime('now'))
        );

        CREATE TABLE IF NOT EXISTS farm_scans (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id    INTEGER,
            lat          REAL,
            lon          REAL,
            disease      TEXT,
            severity     TEXT,
            health_score REAL,
            crop         TEXT,
            scan_date    TEXT
        );

        CREATE TABLE IF NOT EXISTS outbreak_alerts (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            disease     TEXT,
            center_lat  REAL,
            center_lon  REAL,
            radius_km   REAL,
            farm_count  INTEGER,
            severity    TEXT,
            is_active   INTEGER DEFAULT 1,
            created_at  TEXT,
            resolved_at TEXT,
            UNIQUE(disease, center_lat, center_lon)
        );

        CREATE TABLE IF NOT EXISTS field_visits (
            id               INTEGER PRIMARY KEY AUTOINCREMENT,
            officer_id       INTEGER,
            farmer_id        INTEGER,
            visit_date       TEXT,
            voice_transcript TEXT,
            recommendations  TEXT,
            status           TEXT DEFAULT 'pending',
            farmer_confirmed INTEGER DEFAULT 0
        );

        CREATE TABLE IF NOT EXISTS officer_notifications (
            id         INTEGER PRIMARY KEY AUTOINCREMENT,
            disease    TEXT,
            severity   TEXT,
            lat        REAL,
            lon        REAL,
            farm_count INTEGER,
            message    TEXT,
            created_at TEXT,
            is_read    INTEGER DEFAULT 0
        );

        CREATE TABLE IF NOT EXISTS drone_zones (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id   INTEGER,
            coordinates TEXT,
            area_ha     REAL,
            created_at  TEXT DEFAULT (datetime('now'))
        );

        CREATE TABLE IF NOT EXISTS ndvi_results (
            id             INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id      INTEGER,
            heatmap_path   TEXT,
            health_score   REAL,
            healthy_pct    REAL,
            stressed_pct   REAL,
            created_at     TEXT DEFAULT (datetime('now'))
        );

        CREATE TABLE IF NOT EXISTS flight_logs (
            id              INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id        INTEGER,
            zone_id          INTEGER,
            total_waypoints  INTEGER DEFAULT 0,
            est_flight_min   REAL DEFAULT 0,
            total_dist_m     REAL DEFAULT 0,
            altitude_m       REAL DEFAULT 30,
            overlap_pct      REAL DEFAULT 70,
            speed_ms         REAL DEFAULT 5,
            dji_export_json  TEXT DEFAULT '{}',
            created_at       TEXT DEFAULT (datetime('now'))
        );

        CREATE TABLE IF NOT EXISTS spray_zones (
            id               INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id         INTEGER,
            scan_ref          TEXT,
            zone_label        TEXT,
            spray_priority    TEXT DEFAULT 'LOW',
            area_pct          REAL DEFAULT 0,
            recommendation    TEXT,
            created_at        TEXT DEFAULT (datetime('now'))
        );

        CREATE TABLE IF NOT EXISTS field_maps (
            id                INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id          INTEGER,
            avg_health         REAL,
            spray_zone_count   INTEGER DEFAULT 0,
            spray_saving_pct   REAL DEFAULT 0,
            yield_prediction   REAL DEFAULT 0,
            map_base64         TEXT,
            metadata_json      TEXT DEFAULT '{}',
            created_at         TEXT DEFAULT (datetime('now'))
        );

        CREATE TABLE IF NOT EXISTS regional_stats (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            district     TEXT,
            disease      TEXT,
            count        INTEGER DEFAULT 0,
            last_updated TEXT DEFAULT (datetime('now')),
            UNIQUE(district, disease)
        );

        CREATE INDEX IF NOT EXISTS idx_farm_scans_disease ON farm_scans(disease);
        CREATE INDEX IF NOT EXISTS idx_outbreak_active ON outbreak_alerts(is_active);
        CREATE INDEX IF NOT EXISTS idx_field_visits_officer ON field_visits(officer_id);
        CREATE INDEX IF NOT EXISTS idx_regional_stats ON regional_stats(district, disease);
        CREATE INDEX IF NOT EXISTS idx_flight_logs_farmer ON flight_logs(farmer_id);
        CREATE INDEX IF NOT EXISTS idx_spray_zones_farmer ON spray_zones(farmer_id);
        CREATE INDEX IF NOT EXISTS idx_field_maps_farmer ON field_maps(farmer_id);
    """)
    conn.commit()

    # Insert demo officer if not exists
    try:
        cursor.execute("""
            INSERT OR IGNORE INTO officers
            (name, employee_id, area_state, area_district, phone, created_at)
            VALUES ('Dr. Ramesh Patil', 'OFFICER001',
                    'Maharashtra', 'Nagpur', '9876543210', datetime('now'))
        """)
        conn.commit()
    except Exception:
        pass

    conn.close()
    logger.info(f"[Database] All tables created in {DB_PATH}")


# ── Farmer CRUD ──────────────────────────────────────────

def save_farmer(name: str, crop: str = "Wheat", lat: float = 20.5937, lon: float = 78.9629) -> int:
    """Insert or lookup farmer. Returns farmer_id."""
    conn = _get_conn()
    # Check if farmer exists
    row = conn.execute("SELECT id FROM farmers WHERE name = ?", (name,)).fetchone()
    if row:
        farmer_id = row["id"]
        conn.execute("UPDATE farmers SET crop_type=?, lat=?, lon=? WHERE id=?",
                     (crop, lat, lon, farmer_id))
    else:
        cursor = conn.execute(
            "INSERT INTO farmers (name, crop_type, lat, lon) VALUES (?, ?, ?, ?)",
            (name, crop, lat, lon)
        )
        farmer_id = cursor.lastrowid
    conn.commit()
    conn.close()
    return farmer_id


def get_farmer(farmer_id: int) -> dict:
    """Get farmer by ID."""
    conn = _get_conn()
    row = conn.execute("SELECT * FROM farmers WHERE id = ?", (farmer_id,)).fetchone()
    conn.close()
    if row:
        return dict(row)
    return None


def get_farmer_by_name(name: str) -> dict:
    """Get farmer by name."""
    conn = _get_conn()
    row = conn.execute("SELECT * FROM farmers WHERE name = ?", (name,)).fetchone()
    conn.close()
    if row:
        return dict(row)
    return None


# ── Scan CRUD ────────────────────────────────────────────

def save_scan(farmer_id: int, health_score: float, disease: str,
              disease_confidence: float = 0, disease_severity: str = "NONE",
              yield_prediction: float = 0, economic_loss: float = 0,
              n_status: str = "Optimal", p_status: str = "Optimal", k_status: str = "Optimal",
              weather: dict = None, recommendations: list = None,
              pipeline_time: float = 0, image_path: str = "") -> int:
    """Save a scan result. Returns scan_id."""
    conn = _get_conn()
    cursor = conn.execute("""
        INSERT INTO scans (
            farmer_id, image_path, health_score, disease, disease_confidence,
            disease_severity, yield_prediction, economic_loss_inr,
            n_status, p_status, k_status,
            weather_json, recommendations_json, pipeline_time_s
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, (
        farmer_id, image_path, health_score, disease, disease_confidence,
        disease_severity, yield_prediction, economic_loss,
        n_status, p_status, k_status,
        json.dumps(weather or {}), json.dumps(recommendations or []),
        pipeline_time
    ))
    scan_id = cursor.lastrowid
    conn.commit()
    conn.close()
    return scan_id


def get_farmer_history(farmer_id: int, limit: int = 10) -> list:
    """Get scan history for a farmer, newest first."""
    conn = _get_conn()
    rows = conn.execute("""
        SELECT s.*, f.name as farmer_name, f.crop_type
        FROM scans s
        JOIN farmers f ON s.farmer_id = f.id
        WHERE s.farmer_id = ?
        ORDER BY s.created_at DESC
        LIMIT ?
    """, (farmer_id, limit)).fetchall()
    conn.close()
    return [dict(r) for r in rows]


def get_farmer_history_by_name(name: str, limit: int = 10) -> list:
    """Get scan history by farmer name."""
    farmer = get_farmer_by_name(name)
    if not farmer:
        return []
    return get_farmer_history(farmer["id"], limit)


def delete_farmer_history(name: str) -> int:
    """Delete all scan history for a farmer. Returns deleted count."""
    farmer = get_farmer_by_name(name)
    if not farmer:
        return 0
    conn = _get_conn()
    # Delete model logs first (foreign key)
    conn.execute("""
        DELETE FROM model_logs WHERE scan_id IN
        (SELECT id FROM scans WHERE farmer_id = ?)
    """, (farmer["id"],))
    cursor = conn.execute("DELETE FROM scans WHERE farmer_id = ?", (farmer["id"],))
    deleted = cursor.rowcount
    conn.commit()
    conn.close()
    return deleted


# ── Model Logs ───────────────────────────────────────────

def log_model_inference(scan_id: int, model_name: str, predicted_class: str = "",
                        confidence: float = 0, time_ms: float = 0) -> int:
    """Log individual model inference for analytics."""
    conn = _get_conn()
    cursor = conn.execute("""
        INSERT INTO model_logs (scan_id, model_name, predicted_class, confidence, inference_time_ms)
        VALUES (?, ?, ?, ?, ?)
    """, (scan_id, model_name, predicted_class, confidence, time_ms))
    log_id = cursor.lastrowid
    conn.commit()
    conn.close()
    return log_id


# ── Analytics ────────────────────────────────────────────

def get_all_stats() -> dict:
    """Aggregate statistics across all scans."""
    conn = _get_conn()

    total = conn.execute("SELECT COUNT(*) as cnt FROM scans").fetchone()["cnt"]

    if total == 0:
        conn.close()
        return {
            "total_scans": 0,
            "avg_health": 0,
            "most_common_disease": "None",
            "total_farmers": 0,
            "avg_yield": 0,
            "avg_pipeline_time": 0,
        }

    avg_health = conn.execute("SELECT AVG(health_score) as avg FROM scans").fetchone()["avg"]
    avg_yield = conn.execute("SELECT AVG(yield_prediction) as avg FROM scans").fetchone()["avg"]
    avg_time = conn.execute("SELECT AVG(pipeline_time_s) as avg FROM scans").fetchone()["avg"]

    disease_row = conn.execute("""
        SELECT disease, COUNT(*) as cnt FROM scans
        WHERE disease != 'None' AND disease != 'Healthy_Plant'
        GROUP BY disease ORDER BY cnt DESC LIMIT 1
    """).fetchone()

    total_farmers = conn.execute("SELECT COUNT(DISTINCT farmer_id) as cnt FROM scans").fetchone()["cnt"]

    # NPK distribution
    n_counts = {}
    for status in ["Optimal", "Low", "DEFICIENT", "EXCESS"]:
        cnt = conn.execute("SELECT COUNT(*) as c FROM scans WHERE n_status = ?", (status,)).fetchone()["c"]
        if cnt > 0:
            n_counts[status] = cnt

    conn.close()

    return {
        "total_scans":          total,
        "avg_health":           round(avg_health or 0, 1),
        "most_common_disease":  disease_row["disease"] if disease_row else "None",
        "total_farmers":        total_farmers,
        "avg_yield":            round(avg_yield or 0, 2),
        "avg_pipeline_time":    round(avg_time or 0, 2),
        "n_status_distribution": n_counts,
    }



# ── Notification CRUD ────────────────────────────────────

def save_notification(farmer_id: int, notif_type: str, priority: str,
                      title: str, message: str, action: str = "") -> int:
    """Save one notification alert. Returns new notification id."""
    try:
        conn = _get_conn()
        cursor = conn.execute("""
            INSERT INTO notifications (farmer_id, notif_type, priority, title, message, action)
            VALUES (?, ?, ?, ?, ?, ?)
        """, (farmer_id, notif_type, priority, title, message, action))
        nid = cursor.lastrowid
        conn.commit()
        conn.close()
        return nid
    except Exception as e:
        logger.error(f"[DB] save_notification error: {e}")
        return -1


def get_notifications(farmer_id: int = None, limit: int = 20) -> list:
    """Get latest notifications. farmer_id=None gets all."""
    try:
        conn = _get_conn()
        if farmer_id:
            rows = conn.execute(
                "SELECT * FROM notifications WHERE farmer_id = ? ORDER BY created_at DESC LIMIT ?",
                (farmer_id, limit)
            ).fetchall()
        else:
            rows = conn.execute(
                "SELECT * FROM notifications ORDER BY created_at DESC LIMIT ?",
                (limit,)
            ).fetchall()
        conn.close()
        return [dict(r) for r in rows]
    except Exception as e:
        logger.error(f"[DB] get_notifications error: {e}")
        return []


def mark_notification_read(notification_id: int):
    """Mark single notification as read."""
    try:
        conn = _get_conn()
        conn.execute("UPDATE notifications SET is_read = 1 WHERE id = ?", (notification_id,))
        conn.commit()
        conn.close()
    except Exception as e:
        logger.error(f"[DB] mark_notification_read error: {e}")


def mark_all_notifications_read(farmer_id: int):
    """Mark ALL notifications for a farmer as read."""
    try:
        conn = _get_conn()
        conn.execute("UPDATE notifications SET is_read = 1 WHERE farmer_id = ?", (farmer_id,))
        conn.commit()
        conn.close()
    except Exception as e:
        logger.error(f"[DB] mark_all_read error: {e}")


def get_unread_count(farmer_id: int = None) -> int:
    """Count unread notifications. Used for badge number."""
    try:
        conn = _get_conn()
        if farmer_id:
            row = conn.execute(
                "SELECT COUNT(*) as cnt FROM notifications WHERE is_read = 0 AND farmer_id = ?",
                (farmer_id,)
            ).fetchone()
        else:
            row = conn.execute("SELECT COUNT(*) as cnt FROM notifications WHERE is_read = 0").fetchone()
        conn.close()
        return row["cnt"] if row else 0
    except Exception as e:
        logger.error(f"[DB] get_unread_count error: {e}")
        return 0


# ── Mandi Price CRUD ─────────────────────────────────────

def save_mandi_price(commodity: str, market: str, state: str,
                     min_p: float, max_p: float, modal_p: float,
                     arrival_date: str = ""):
    """Save one mandi price record to cache."""
    try:
        conn = _get_conn()
        conn.execute("""
            INSERT INTO mandi_prices (commodity, market, state, min_price, max_price,
                                      modal_price, arrival_date)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """, (commodity, market, state, min_p, max_p, modal_p, arrival_date))
        conn.commit()
        conn.close()
    except Exception as e:
        logger.error(f"[DB] save_mandi_price error: {e}")


def get_mandi_prices(commodity: str, state: str = None, limit: int = 10) -> list:
    """Get cached prices for a commodity."""
    try:
        conn = _get_conn()
        if state:
            rows = conn.execute(
                "SELECT * FROM mandi_prices WHERE commodity = ? AND state = ? ORDER BY fetched_at DESC LIMIT ?",
                (commodity, state, limit)
            ).fetchall()
        else:
            rows = conn.execute(
                "SELECT * FROM mandi_prices WHERE commodity = ? ORDER BY fetched_at DESC LIMIT ?",
                (commodity, limit)
            ).fetchall()
        conn.close()
        return [dict(r) for r in rows]
    except Exception as e:
        logger.error(f"[DB] get_mandi_prices error: {e}")
        return []


def is_mandi_cache_valid(commodity: str) -> bool:
    """Check if cache is fresh (less than 6 hours old). True = use cache."""
    try:
        conn = _get_conn()
        row = conn.execute(
            "SELECT MAX(fetched_at) as latest FROM mandi_prices WHERE commodity = ?",
            (commodity,)
        ).fetchone()
        conn.close()
        if not row or not row["latest"]:
            return False
        from datetime import datetime, timedelta
        latest = datetime.fromisoformat(str(row["latest"]))
        return (datetime.now() - latest) < timedelta(hours=6)
    except Exception as e:
        logger.error(f"[DB] is_mandi_cache_valid error: {e}")
        return False


# ── Init ─────────────────────────────────────────────────

# Auto-create tables on import
create_tables()

if __name__ == "__main__":
    print(f"Database ready at: {DB_PATH}")
    print(f"Stats: {get_all_stats()}")
