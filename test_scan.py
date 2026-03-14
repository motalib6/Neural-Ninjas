import urllib.request
import json
import base64

# Send a valid base64 image (1x1 transparent png)
img_b64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII="

req = urllib.request.Request(
    'http://127.0.0.1:5000/scan',
    data=json.dumps({
        'image': img_b64,
        'crop_type': 'Wheat',
        'user_id': 'test',
        'latitude': 28.0,
        'longitude': 77.0,
        'state': 'Punjab'
    }).encode('utf-8'),
    headers={'Content-Type': 'application/json'},
    method='POST'
)

try:
    res = urllib.request.urlopen(req)
    print("SUCCESS:\n", res.read().decode('utf-8'))
except Exception as e:
    print("ERROR:", str(e))
    if hasattr(e, 'read'):
        print(e.read().decode('utf-8'))
