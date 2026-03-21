#!/usr/bin/env python3
"""Test all mandi backend endpoints"""
import requests
import json

base = "http://localhost:5000"

print("\n" + "="*60)
print("BACKEND ENDPOINT TEST")
print("="*60)

try:
    print("\n[TEST 1] /mandi/prices (POST)")
    r1 = requests.post(
        f"{base}/mandi/prices",
        json={"commodity": "Wheat", "state": "Punjab", "district": "Ludhiana", "limit": 5},
        timeout=5
    )
    data1 = r1.json()
    print(f"  Status Code: {r1.status_code}")
    print(f"  Success: {data1.get('success')}")
    print(f"  Records: {data1.get('total_records', 0)}")
    if data1.get('records'):
        print(f"  Sample: {data1['records'][0].get('mandi_name', 'N/A')}")
except Exception as e:
    print(f"  ERROR: {str(e)}")

try:
    print("\n[TEST 2] /mandi/compare (POST)")
    r2 = requests.post(f"{base}/mandi/compare", json={"commodity": "Wheat"}, timeout=5)
    data2 = r2.json()
    print(f"  Status Code: {r2.status_code}")
    print(f"  Success: {data2.get('success')}")
    print(f"  States: {data2.get('total_states', 0)}")
except Exception as e:
    print(f"  ERROR: {str(e)}")

try:
    print("\n[TEST 3] /mandi/history (POST)")
    r3 = requests.post(
        f"{base}/mandi/history",
        json={"commodity": "Wheat", "state": "Punjab"},
        timeout=5
    )
    data3 = r3.json()
    print(f"  Status Code: {r3.status_code}")
    print(f"  Success: {data3.get('success')}")
    print(f"  History entries: {data3.get('count', 0)}")
except Exception as e:
    print(f"  ERROR: {str(e)}")

try:
    print("\n[TEST 4] /mandi/nearby (POST)")
    r4 = requests.post(
        f"{base}/mandi/nearby",
        json={"lat": 31.9089, "lng": 75.8573, "commodity": "Wheat"},
        timeout=5
    )
    data4 = r4.json()
    print(f"  Status Code: {r4.status_code}")
    print(f"  Success: {data4.get('success')}")
    print(f"  Mandis: {data4.get('count', 0)}")
except Exception as e:
    print(f"  ERROR: {str(e)}")

print("\n" + "="*60)
print("SUMMARY")
print("="*60)
try:
    all_ok = all([data1.get('success'), data2.get('success'), data3.get('success'), data4.get('success')])
    status = "OK" if all_ok else "PARTIAL"
    print(f"Backend Status: {status}")
except:
    print(f"Backend Status: CHECK MANUALLY")
print("="*60 + "\n")
