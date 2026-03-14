import json
from app import app
import sys, traceback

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
        
        data = resp.json
        print("====== TYPE CHECKING ======")
        for act in data.get('recommendations', {}).get('actions', []):
            for k, v in act.items():
                if type(v) == list:
                    print(f"List found in recommendations.actions entry: Action key: {k}")
        
        for act in data.get('recommendations', {}).get('recommendations', []):
             for k, v in act.items():
                if type(v) == list:
                    print(f"List found in recommendations.recommendations entry: Action key: {k}")
        
        # Check yield
        for k, v in data.get('yield_result', {}).items():
            if type(v) == list:
                print(f"List found in yield_result key: {k}")
                
        # Check pest
        for k, v in data.get('pest_result', {}).items():
             if type(v) == list:
                print(f"List found in pest_result key: {k}")
                
        # check weather
        for r in data.get('weather_result', {}).get('risks', []):
             for k, v in r.items():
                 if type(v) == list:
                    print(f"List found in weather_result.risks key: {k}")
        print("====== FINISHED TYPE CHECKING ======")
        import pprint
        pprint.pprint(data.get('recommendations', {}).get('recommendations'))
        
    except Exception as e:
        traceback.print_exc()
