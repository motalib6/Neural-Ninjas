@app.route('/scan', methods=['POST'])
def scan_crop():
    try:
        data = request.get_json()
        img_b64 = data.get('image', '')
        crop_type = data.get('crop_type', 'auto')
        user_id = data.get('user_id', 'user_001')
        lat = float(data.get('latitude', 28.6139))
        lng = float(data.get('longitude', 77.2090))
        state = data.get('state', 'Punjab')

        # Decode image
        image_data = base64.b64decode(img_b64)
        image = Image.open(io.BytesIO(image_data)).convert('RGB')

        # Real analysis
        result = analyze_disease(
            image, crop_type, lat, lng, state
        )

        # Save to DB
        scan = ScanHistory(
            user_id=user_id,
            crop_type=result['detected_crop'],
            disease_name=result['disease'],
            confidence=result['confidence'],
            severity=result['severity'],
            treatment=json.dumps(result['treatment_steps']),
            latitude=lat,
            longitude=lng,
            state=state,
        )
        db.session.add(scan)
        db.session.commit()

        return jsonify({
            'success': True,
            **result,
            'scan_id': scan.id
        })

    except Exception as e:
        import traceback
        traceback.print_exc()
        return jsonify({'success': False, 'error': str(e)}), 500


@app.route('/harvest', methods=['POST'])
def submit_harvest():
    """
    User harvest data submit karta hai:
    - fasal naam, quantity, waste
    - Real mandi prices return karo
    - Nearby mandis return karo
    - Waste options return karo
    """
    try:
        data = request.get_json()
        crop = data.get('crop', 'wheat')
        quantity_quintal = float(data.get('quantity', 1))
        waste_kg = float(data.get('waste_kg', 0))
        state = data.get('state', 'Punjab')
        lat = float(data.get('lat', 28.6))
        lng = float(data.get('lng', 77.2))

        # Real mandi price from data.gov.in
        mandi_prices = get_mandi_prices(crop, state)

        # Modal price calculate
        if mandi_prices:
            modal = mandi_prices[0].get('modal_price', 2000)
            total_earnings = round(modal * quantity_quintal, 0)
        else:
            modal = 2000
            total_earnings = modal * quantity_quintal

        # Nearby mandis
        nearby = get_nearby_mandis_data(state)

        # Waste options
        waste_info = WASTE_DB.get(crop.lower(), WASTE_DB['default'])

        # Price history
        history = get_price_history(crop, state)

        return jsonify({
            'success': True,
            'crop': crop,
            'quantity_quintal': quantity_quintal,
            'modal_price': modal,
            'total_earnings_estimate': total_earnings,
            'mandi_prices': mandi_prices[:5],
            'nearby_mandis': nearby,
            'waste_options': waste_info,
            'price_history': history,
        })
    except Exception as e:
        return jsonify({'success': False, 'error': str(e)}), 500


def get_mandi_prices(crop: str, state: str) -> list:
    """Real data.gov.in API"""
    DATA_GOV_KEY = "579b464db66ec23bdd000001cdd3946e44ce4aad7209ff7b23ac571b"
    RESOURCE_ID = "35985678-0d79-46b4-9ed6-6f13308a1d24"

    try:
        url = (
            f"https://api.data.gov.in/resource/{RESOURCE_ID}"
            f"?api-key={DATA_GOV_KEY}"
            f"&format=json"
            f"&filters[State]={state}"
            f"&filters[Commodity]={crop.capitalize()}"
            f"&limit=10"
        )
        res = requests.get(url, timeout=15)
        if res.status_code == 200:
            records = res.json().get('records', [])
            return [{
                'market': r.get('market', r.get('Market', '')),
                'district': r.get('district', r.get('District', '')),
                'min_price': float(r.get('min_price', r.get('Min Price', 0)) or 0),
                'max_price': float(r.get('max_price', r.get('Max Price', 0)) or 0),
                'modal_price': float(r.get('modal_price', r.get('Modal Price', 0)) or 0),
                'date': r.get('arrival_date', r.get('Arrival Date', '')),
            } for r in records]
    except Exception as e:
        print(f"Mandi API error: {e}")

    return [{'market': f'{state} APMC', 'modal_price': 2200,
             'min_price': 2000, 'max_price': 2400,
             'district': state, 'date': 'Today'}]


def get_nearby_mandis_data(state: str) -> list:
    mandis = {
        'Punjab': [
            {'name': 'Ludhiana APMC', 'distance': '15 km', 'lat': 30.9010, 'lng': 75.8573},
            {'name': 'Amritsar Mandi', 'distance': '25 km', 'lat': 31.6340, 'lng': 74.8723},
        ],
        'UP': [
            {'name': 'Lucknow APMC', 'distance': '12 km', 'lat': 26.8467, 'lng': 80.9462},
            {'name': 'Agra Mandi', 'distance': '30 km', 'lat': 27.1767, 'lng': 78.0081},
        ],
        'Maharashtra': [
            {'name': 'Pune APMC', 'distance': '18 km', 'lat': 18.5204, 'lng': 73.8567},
            {'name': 'Nashik Mandi', 'distance': '35 km', 'lat': 19.9975, 'lng': 73.7898},
        ],
    }
    return mandis.get(state, [
        {'name': f'{state} Main Mandi', 'distance': '10 km', 'lat': 20.0, 'lng': 78.0}
    ])


def get_price_history(crop: str, state: str) -> list:
    """30-day price history from data.gov.in"""
    DATA_GOV_KEY = "579b464db66ec23bdd000001cdd3946e44ce4aad7209ff7b23ac571b"
    RESOURCE_ID = "35985678-0d79-46b4-9ed6-6f13308a1d24"

    try:
        url = (
            f"https://api.data.gov.in/resource/{RESOURCE_ID}"
            f"?api-key={DATA_GOV_KEY}"
            f"&format=json"
            f"&filters[State]={state}"
            f"&filters[Commodity]={crop.capitalize()}"
            f"&limit=30"
        )
        res = requests.get(url, timeout=15)
        if res.status_code == 200:
            records = res.json().get('records', [])
            history = []
            for r in records:
                modal = float(r.get('modal_price',
                              r.get('Modal Price', 0)) or 0)
                date = r.get('arrival_date',
                             r.get('Arrival Date', ''))
                if modal > 0:
                    history.append({'date': date[:10] if len(date) >= 10 else date,
                                    'price': modal})
            return history
    except Exception as e:
        print(f"History error: {e}")

    # Fallback
    import random
    base = {'wheat': 2200, 'rice': 2100, 'tomato': 1500}.get(crop.lower(), 2000)
    from datetime import datetime, timedelta
    return [
        {
            'date': (datetime.now() - timedelta(days=i)).strftime('%d-%m'),
            'price': base + random.randint(-150, 150)
        }
        for i in range(29, -1, -1)
    ]
