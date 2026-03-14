import warnings
warnings.filterwarnings('ignore')
from app import app
import sys, traceback

app.config['TESTING'] = True
with app.test_client() as c:
    with open('test.jpg', 'wb') as f:
        f.write(b'fake_image_data_but_maybe_needs_to_be_real')
    try:
        resp = c.post('/analyze', data={
            'file': (open('test.jpg', 'rb'), 'test.jpg'),
            'crop': 'Wheat',
            'lat': '20.59',
            'lon': '78.96',
            'farmer_name': 'Test'
        }, content_type='multipart/form-data')
        print(f"Status Code: {resp.status_code}")
        if resp.status_code == 500:
            print("DATA:", resp.data.decode('utf-8'))
        else:
            print("JSON:", resp.json)
    except Exception as e:
        traceback.print_exc()
