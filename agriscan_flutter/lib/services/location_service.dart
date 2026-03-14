import 'package:geolocator/geolocator.dart';

class LocationService {
  Future<Position> getLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return _fallbackPosition();
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return _fallbackPosition();
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return _fallbackPosition();
    }

    try {
      return await Geolocator.getCurrentPosition();
    } catch (e) {
      return _fallbackPosition();
    }
  }

  Position _fallbackPosition() {
    // Fallback to Nagpur (20.5937, 78.9629)
    return Position(
      longitude: 78.9629,
      latitude: 20.5937,
      timestamp: DateTime.now(),
      accuracy: 0.0,
      altitude: 0.0,
      heading: 0.0,
      speed: 0.0,
      speedAccuracy: 0.0,
      altitudeAccuracy: 0.0,
      headingAccuracy: 0.0,
    );
  }
}
