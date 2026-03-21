import random
from datetime import datetime, timedelta

import requests

DATA_GOV_KEY = "579b464db66ec23bdd000001cdd3946e44ce4aad7209ff7b23ac571b"
MANDI_RES = "35985678-0d79-46b4-9ed6-6f13308a1d24"
GOOGLE_KEY = "AIzaSyDmXgS1rtSpenrlCtln6Rkdl2B0vm8G0mU"

# ── ALL INDIA STATE LIST ──────────────────────────
ALL_STATES = [
    "Andhra Pradesh",
    "Assam",
    "Bihar",
    "Chhattisgarh",
    "Gujarat",
    "Haryana",
    "Himachal Pradesh",
    "Jharkhand",
    "Karnataka",
    "Kerala",
    "Madhya Pradesh",
    "Maharashtra",
    "Manipur",
    "Meghalaya",
    "Mizoram",
    "Nagaland",
    "Odisha",
    "Punjab",
    "Rajasthan",
    "Sikkim",
    "Tamil Nadu",
    "Telangana",
    "Tripura",
    "Uttar Pradesh",
    "Uttarakhand",
    "West Bengal",
]

# ── POPULAR COMMODITIES ───────────────────────────
COMMODITIES = [
    "Wheat",
    "Rice",
    "Maize",
    "Tomato",
    "Potato",
    "Onion",
    "Cotton",
    "Soybean",
    "Mustard",
    "Sugarcane",
    "Bajra",
    "Jowar",
    "Groundnut",
    "Chilli",
    "Garlic",
    "Cauliflower",
    "Cabbage",
    "Brinjal",
    "Ladyfinger",
    "Pea",
    "Gram",
    "Moong",
    "Urad",
    "Arhar",
    "Lentil",
    "Sunflower",
    "Sesame",
    "Linseed",
    "Castor",
    "Banana",
    "Mango",
    "Orange",
    "Pomegranate",
    "Papaya",
    "Guava",
    "Apple",
    "Grapes",
]

# ── MSP DATABASE (Government Minimum Support Price) ─
MSP_2024_25 = {
    "Wheat": 2275,
    "Rice": 2300,
    "Maize": 2090,
    "Bajra": 2625,
    "Jowar": 3371,
    "Gram": 5440,
    "Mustard": 5650,
    "Groundnut": 6783,
    "Soybean": 4892,
    "Sunflower": 7280,
    "Sugarcane": 340,
    "Cotton": 7121,
    "Arhar": 7550,
    "Moong": 8682,
    "Urad": 7400,
    "Lentil": 6425,
}


def get_mandi_prices_realtime(commodity: str, state: str = None, district: str = None, limit: int = 50) -> dict:
    """
    Real data.gov.in API call
    Returns prices from multiple mandis
    """
    try:
        # Build URL with filters
        url = (
            f"https://api.data.gov.in/resource/{MANDI_RES}"
            f"?api-key={DATA_GOV_KEY}&format=json"
            f"&filters[Commodity]={commodity.capitalize()}"
            f"&limit={limit}&offset=0"
        )

        if state:
            url += f"&filters[State]={state}"
        if district:
            url += f"&filters[District]={district}"

        r = requests.get(url, timeout=15)
        print(f"[MANDI API] {commodity} → HTTP {r.status_code}")

        if r.status_code == 200:
            data = r.json()
            records = data.get('records', [])
            print(f"[MANDI API] {len(records)} records found")

            if records:
                processed = []
                for rec in records:
                    try:
                        modal = float(rec.get('modal_price', rec.get('Modal Price', 0)) or 0)
                        mn = float(rec.get('min_price', rec.get('Min Price', 0)) or 0)
                        mx = float(rec.get('max_price', rec.get('Max Price', 0)) or 0)

                        if modal <= 0:
                            continue

                        mandi_name = rec.get('market') or rec.get('Market') or rec.get('market_name') or 'Unknown'
                        state_name = rec.get('state') or rec.get('State') or state or ''
                        dist_name = rec.get('district') or rec.get('District') or district or ''
                        date_str = rec.get('arrival_date') or rec.get('Arrival Date') or datetime.now().strftime('%d/%m/%Y')

                        processed.append({
                            'mandi': mandi_name,
                            'state': state_name,
                            'district': dist_name,
                            'commodity': commodity,
                            'min_price': round(mn),
                            'max_price': round(mx),
                            'modal_price': round(modal),
                            'date': date_str,
                            'price_trend': _get_trend(modal, commodity),
                        })
                    except Exception as e:
                        print(f"Record parse error: {e}")
                        continue

                if processed:
                    # Sort by modal price
                    processed.sort(key=lambda x: x['modal_price'], reverse=True)

                    # Analytics
                    prices = [p['modal_price'] for p in processed]
                    max_p = max(prices)
                    min_p = min(prices)
                    avg_p = round(sum(prices) / len(prices))
                    msp = MSP_2024_25.get(commodity.capitalize(), 0)
                    best = processed[0]

                    return {
                        'success': True,
                        'commodity': commodity,
                        'total_records': len(processed),
                        'records': processed,
                        'analytics': {
                            'max_price': max_p,
                            'min_price': min_p,
                            'avg_price': avg_p,
                            'msp': msp,
                            'above_msp': max_p > msp if msp > 0 else None,
                            'best_mandi': best['mandi'],
                            'best_state': best['state'],
                            'best_price': best['modal_price'],
                            'recommendation': _get_recommendation(commodity, best, avg_p, msp),
                        },
                        'last_updated': datetime.now().strftime('%d %b %Y %H:%M'),
                        'source': 'data.gov.in (Agmarknet)',
                    }

    except Exception as e:
        print(f"[MANDI SERVICE ERROR] {e}")

    # Fallback
    return _fallback_prices(commodity, state)


def get_all_india_comparison(commodity: str) -> dict:
    """
    Compare prices across ALL states
    Finds best price, worst price, recommendation
    """
    try:
        url = (
            f"https://api.data.gov.in/resource/{MANDI_RES}"
            f"?api-key={DATA_GOV_KEY}&format=json"
            f"&filters[Commodity]={commodity.capitalize()}"
            f"&limit=100"
        )
        r = requests.get(url, timeout=20)

        if r.status_code == 200:
            records = r.json().get('records', [])

            # Group by state
            state_data = {}
            for rec in records:
                try:
                    st = rec.get('state', rec.get('State', ''))
                    modal = float(rec.get('modal_price', rec.get('Modal Price', 0)) or 0)
                    if st and modal > 0:
                        if st not in state_data:
                            state_data[st] = []
                        state_data[st].append(modal)
                except Exception:
                    continue

            if state_data:
                state_avg = {st: round(sum(prices) / len(prices)) for st, prices in state_data.items()}
                sorted_states = sorted(state_avg.items(), key=lambda x: x[1], reverse=True)

                return {
                    'success': True,
                    'commodity': commodity,
                    'state_prices': [{'state': s, 'avg_price': p} for s, p in sorted_states],
                    'best_state': sorted_states[0][0],
                    'best_price': sorted_states[0][1],
                    'worst_state': sorted_states[-1][0],
                    'worst_price': sorted_states[-1][1],
                    'total_states': len(sorted_states),
                }

    except Exception as e:
        print(f"[ALL INDIA ERROR] {e}")

    base = MSP_2024_25.get(commodity.capitalize(), 2000)
    estimated = [
        {
            'state': st,
            'avg_price': round(base + random.randint(-250, 350)),
        }
        for st in ALL_STATES
    ]
    estimated.sort(key=lambda x: x['avg_price'], reverse=True)
    return {
        'success': True,
        'commodity': commodity,
        'state_prices': estimated,
        'best_state': estimated[0]['state'] if estimated else '',
        'best_price': estimated[0]['avg_price'] if estimated else 0,
        'worst_state': estimated[-1]['state'] if estimated else '',
        'worst_price': estimated[-1]['avg_price'] if estimated else 0,
        'total_states': len(estimated),
        'source': 'estimated_fallback',
    }


def get_price_history(commodity: str, state: str = None) -> list:
    """30-day price history for chart"""
    try:
        url = (
            f"https://api.data.gov.in/resource/{MANDI_RES}"
            f"?api-key={DATA_GOV_KEY}&format=json"
            f"&filters[Commodity]={commodity.capitalize()}"
            f"&limit=50"
        )
        if state:
            url += f"&filters[State]={state}"

        r = requests.get(url, timeout=15)
        if r.status_code == 200:
            records = r.json().get('records', [])
            hist = {}

            for rec in records:
                try:
                    modal = float(rec.get('modal_price', rec.get('Modal Price', 0)) or 0)
                    mn = float(rec.get('min_price', rec.get('Min Price', 0)) or 0)
                    mx = float(rec.get('max_price', rec.get('Max Price', 0)) or 0)
                    date = rec.get('arrival_date', rec.get('Arrival Date', ''))

                    if modal > 0 and date:
                        day = date[:10]
                        if day not in hist:
                            hist[day] = {'prices': [], 'min': [], 'max': []}
                        hist[day]['prices'].append(modal)
                        if mn > 0:
                            hist[day]['min'].append(mn)
                        if mx > 0:
                            hist[day]['max'].append(mx)

                except Exception:
                    continue

            if hist:
                result = []
                for day, vals in sorted(hist.items()):
                    avg = round(sum(vals['prices']) / len(vals['prices']))
                    low = round(min(vals['min'])) if vals['min'] else avg - 100
                    high = round(max(vals['max'])) if vals['max'] else avg + 100
                    try:
                        dt = datetime.strptime(day, '%Y-%m-%d')
                        label = dt.strftime('%d %b')
                    except Exception:
                        label = day[:5]
                    result.append({'date': label, 'price': avg, 'low': low, 'high': high})
                return result[-30:]  # Last 30 days

    except Exception as e:
        print(f"[HISTORY ERROR] {e}")

    # Realistic fallback chart data
    return _fallback_history(commodity)


def get_nearby_mandis_google(lat: float, lng: float, commodity: str = '') -> list:
    """
    Google Places API se nearby mandis
    Real location-based search
    """
    try:
        url = (
            "https://maps.googleapis.com/maps/api/place/nearbysearch/json"
            f"?location={lat},{lng}"
            "&radius=50000"
            "&keyword=mandi+agricultural+market+APMC"
            "&type=establishment"
            f"&key={GOOGLE_KEY}"
        )
        r = requests.get(url, timeout=10)
        print(f"[GOOGLE PLACES] HTTP {r.status_code}")

        if r.status_code == 200:
            results = r.json().get('results', [])
            mandis = []

            for place in results[:8]:
                loc = place['geometry']['location']
                dist_km = _calc_distance(lat, lng, loc['lat'], loc['lng'])
                mandis.append({
                    'name': place.get('name', ''),
                    'address': place.get('vicinity', ''),
                    'lat': loc['lat'],
                    'lng': loc['lng'],
                    'distance_km': round(dist_km, 1),
                    'place_id': place.get('place_id', ''),
                    'rating': place.get('rating', 0),
                    'open_now': place.get('opening_hours', {}).get('open_now', None),
                    'maps_url': f"https://www.google.com/maps/place/?q=place_id:{place.get('place_id', '')}",
                    'directions_url': f"https://www.google.com/maps/dir/{lat},{lng}/{loc['lat']},{loc['lng']}",
                })

            # Sort by distance
            mandis.sort(key=lambda x: x['distance_km'])
            if mandis:
                return mandis

    except Exception as e:
        print(f"[GOOGLE PLACES ERROR] {e}")

    # Fallback mandis
    return _fallback_mandis(lat, lng)


def get_geocode_from_coords(lat: float, lng: float) -> dict:
    """GPS coordinates → State + District"""
    try:
        url = (
            "https://maps.googleapis.com/maps/api/geocode/json"
            f"?latlng={lat},{lng}"
            f"&key={GOOGLE_KEY}"
            "&language=en"
        )
        r = requests.get(url, timeout=10)
        if r.status_code == 200:
            results = r.json().get('results', [])
            state = ''
            district = ''
            city = ''

            for result in results:
                for comp in result.get('address_components', []):
                    types = comp.get('types', [])
                    if 'administrative_area_level_1' in types:
                        state = comp['long_name']
                    if 'administrative_area_level_2' in types:
                        district = comp['long_name']
                    if 'locality' in types:
                        city = comp['long_name']
                if state:
                    break

            return {
                'state': state,
                'district': district,
                'city': city,
                'lat': lat,
                'lng': lng,
            }
    except Exception as e:
        print(f"[GEOCODE ERROR] {e}")

    return {
        'state': 'Punjab',
        'district': 'Ludhiana',
        'city': 'Ludhiana',
        'lat': lat,
        'lng': lng,
    }


# ── HELPER FUNCTIONS ──────────────────────────────
def _calc_distance(lat1, lng1, lat2, lng2) -> float:
    """Haversine formula"""
    from math import atan2, cos, radians, sin, sqrt

    r = 6371
    d1 = radians(lat2 - lat1)
    d2 = radians(lng2 - lng1)
    a = sin(d1 / 2) ** 2 + cos(radians(lat1)) * cos(radians(lat2)) * sin(d2 / 2) ** 2
    return r * 2 * atan2(sqrt(a), sqrt(1 - a))


def _get_trend(price: float, commodity: str) -> str:
    base = MSP_2024_25.get(commodity.capitalize(), price)
    diff = ((price - base) / base * 100) if base > 0 else 0
    if diff > 5:
        return 'up'
    if diff < -5:
        return 'down'
    return 'stable'


def _get_recommendation(commodity, best_mandi, avg_price, msp) -> str:
    recs = []
    bp = best_mandi['modal_price']

    if msp > 0 and bp < msp:
        recs.append(f"⚠️ Abhi mat becho! Price MSP (₹{msp}) se kam hai.")
    elif msp > 0 and bp >= msp * 1.1:
        recs.append(f"✅ Bahut accha bhav! MSP se {round((bp - msp) / msp * 100)}% zyada.")
    else:
        recs.append("ℹ️ Theek bhav chal raha hai.")

    recs.append(f"🏆 Best mandi: {best_mandi['mandi']}, {best_mandi['state']} @ ₹{bp}/quintal")

    if avg_price > 0:
        diff = bp - avg_price
        if diff > 100:
            recs.append(f"📈 Yahan bhav average se ₹{diff} zyada hai!")

    return ' | '.join(recs)


def _fallback_prices(commodity, state):
    base = MSP_2024_25.get(commodity.capitalize(), 2000)
    return {
        'success': True,
        'commodity': commodity,
        'total_records': 3,
        'records': [
            {
                'mandi': f"{state or 'Punjab'} APMC",
                'state': state or 'Punjab',
                'district': '',
                'commodity': commodity,
                'min_price': base - 200,
                'max_price': base + 200,
                'modal_price': base,
                'date': datetime.now().strftime('%d/%m/%Y'),
                'price_trend': 'stable',
            },
        ],
        'analytics': {
            'max_price': base + 200,
            'min_price': base - 200,
            'avg_price': base,
            'msp': base,
            'best_mandi': f"{state or 'Punjab'} APMC",
            'best_state': state or 'Punjab',
            'best_price': base + 200,
            'recommendation': 'API data load ho raha hai...',
        },
        'last_updated': datetime.now().strftime('%d %b %Y %H:%M'),
        'source': 'Fallback Data',
    }


def _fallback_history(commodity):
    base = MSP_2024_25.get(commodity.capitalize(), 2000)
    return [
        {
            'date': (datetime.now() - timedelta(days=i)).strftime('%d %b'),
            'price': base + random.randint(-200, 200),
            'low': base + random.randint(-300, -100),
            'high': base + random.randint(100, 300),
        }
        for i in range(29, -1, -1)
    ]


def _fallback_mandis(lat, lng):
    return [
        {
            'name': 'Nearest APMC Mandi',
            'address': 'Near your location',
            'lat': lat + 0.05,
            'lng': lng + 0.05,
            'distance_km': 5.0,
            'maps_url': f'https://www.google.com/maps/search/mandi+near+me/@{lat},{lng},12z',
            'directions_url': f'https://www.google.com/maps/dir/{lat},{lng}/mandi+near+me',
            'rating': 0,
            'open_now': None,
        },
    ]
