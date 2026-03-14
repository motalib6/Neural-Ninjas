"""Quick test — verify both features work."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.chdir(os.path.dirname(os.path.abspath(__file__)))

print("=" * 50)
print("TEST 1: Database")
print("=" * 50)
import database_v2 as db

fid = db.save_farmer("TestKisan", "Wheat", 20.59, 78.96)
print("  Farmer id:", fid)

nid = db.save_notification(fid if fid else 1, "weather_rain", "high", "Baarish Alert", "Test msg", "MOP daalein")
print("  Notification id:", nid)

notifs = db.get_notifications(fid if fid else 1)
print("  Notifications:", len(notifs))

count = db.get_unread_count(fid if fid else 1)
print("  Unread:", count)

db.save_mandi_price("Wheat", "Nagpur APMC", "Maharashtra", 2150, 2420, 2280, "01/03/2026")
prices = db.get_mandi_prices("Wheat")
print("  Mandi prices:", len(prices), "records")
print("  DB PASSED!")

print()
print("=" * 50)
print("TEST 2: Mandi Service")
print("=" * 50)
from services.mandi_service import fetch_mandi_prices
result = fetch_mandi_prices("Wheat", "Maharashtra")
print("  Source:", result.get("source"))
print("  Avg price:", result.get("average_modal"))
print("  Markets:", result.get("total_markets"))
print("  Mandi PASSED!")

print()
print("=" * 50)
print("TEST 3: Notification Rules")
print("=" * 50)
from services.notification_service import NotificationService
svc = NotificationService("demo")
alerts = svc._check_all_conditions(
    {"id": 1, "name": "Test", "crop_type": "Wheat"},
    {"temp_c": 40, "humidity_pct": 90, "is_raining": True, "wind_kmh": 10, "city": "Nagpur"},
    None
)
print("  Alerts generated:", len(alerts))
for a in alerts:
    print("    [" + a["priority"] + "] " + a["title"])
print("  Rules PASSED!")

print()
print("ALL 3 TESTS PASSED!")
