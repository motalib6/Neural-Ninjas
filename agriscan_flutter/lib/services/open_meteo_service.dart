import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class OpenMeteoService {

  // NO API KEY NEEDED!
  static const String _baseUrl = 'https://api.open-meteo.com/v1/forecast';

  // ── WEATHER CODE TO DESCRIPTION ──────────────────────
  static String getDescription(int code) {
    if (code == 0) return 'Bilkul Saaf Aasman ☀️';
    if (code <= 3) return 'Thode Badal ⛅';
    if (code <= 48) return 'Kohra/Dhund 🌫️';
    if (code <= 55) return 'Halki Phuhaar 🌦️';
    if (code <= 65) return 'Baarish Ho Rahi Hai 🌧️';
    if (code <= 75) return 'Barf Gir Rahi Hai ❄️';
    if (code <= 82) return 'Tez Baarish 🌩️';
    if (code <= 99) return 'Toofan Aa Sakta Hai ⛈️';
    return 'Mausam Saaf Hai';
  }

  // ── WEATHER CODE TO EMOJI ICON ────────────────────────
  static String getIcon(int code) {
    if (code == 0) return '☀️';
    if (code <= 3) return '⛅';
    if (code <= 48) return '🌫️';
    if (code <= 55) return '🌦️';
    if (code <= 65) return '🌧️';
    if (code <= 75) return '❄️';
    if (code <= 82) return '🌩️';
    return '⛈️';
  }

  // ── WEATHER CODE TO FARMING RISK ─────────────────────
  static String getFarmingRisk(int code) {
    if (code == 0 || code <= 3) return 'good';
    if (code <= 48) return 'moderate';
    if (code <= 55) return 'moderate';
    if (code <= 65) return 'bad';
    if (code <= 75) return 'bad';
    return 'bad';
  }

  // ── STEP 1: GET GPS LOCATION ──────────────────────────
  static Future<Map<String, dynamic>> getLocation() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        return _delhiFallback();
      }

      Position pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low,
        timeLimit: const Duration(seconds: 8),
      );

      // City name lo geocoding se
      String cityName = 'Aapka Shehar';
      try {
        List<Placemark> marks = await placemarkFromCoordinates(
          pos.latitude, pos.longitude,
        ).timeout(const Duration(seconds: 5));

        final place = marks.first;
        cityName = place.locality ??
                   place.subAdministrativeArea ??
                   place.administrativeArea ??
                   'Aapka Shehar';
      } catch (_) {}

      return {
        'lat': pos.latitude,
        'lng': pos.longitude,
        'city': cityName,
      };
    } catch (_) {
      return _delhiFallback();
    }
  }

  static Map<String, dynamic> _delhiFallback() => {
    'lat': 28.6139,
    'lng': 77.2090,
    'city': 'Delhi',
  };

  // ── STEP 2: FETCH WEATHER FROM OPEN-METEO ────────────
  static Future<Map<String, dynamic>?> fetchWeather(
      double lat, double lng, String cityName) async {
    try {
      final uri = Uri.parse(_baseUrl).replace(queryParameters: {
        'latitude': lat.toString(),
        'longitude': lng.toString(),
        'current': [
          'temperature_2m',
          'relative_humidity_2m',
          'apparent_temperature',
          'precipitation',
          'wind_speed_10m',
          'weather_code',
          'uv_index',
        ].join(','),
        'daily': [
          'temperature_2m_max',
          'temperature_2m_min',
          'precipitation_sum',
          'precipitation_probability_max',
          'wind_speed_10m_max',
          'uv_index_max',
          'weather_code',
        ].join(','),
        'timezone': 'Asia/Kolkata',
        'forecast_days': '7',
      });

      final res = await http.get(uri)
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200) return null;

      final raw = jsonDecode(res.body);
      return _parseResponse(raw, cityName);
    } catch (_) {
      return null;
    }
  }

  // ── STEP 3: PARSE RESPONSE ────────────────────────────
  static Map<String, dynamic> _parseResponse(
      Map<String, dynamic> raw, String city) {

    final cur = raw['current'] as Map<String, dynamic>;
    final daily = raw['daily'] as Map<String, dynamic>;

    final int weatherCode = (cur['weather_code'] as num).toInt();
    final double temp = (cur['temperature_2m'] as num).toDouble();
    final double feelsLike =
        (cur['apparent_temperature'] as num?)?.toDouble() ?? temp;
    final int humidity = (cur['relative_humidity_2m'] as num).toInt();
    final double wind = (cur['wind_speed_10m'] as num).toDouble();
    final double uv = (cur['uv_index'] as num?)?.toDouble() ?? 0;
    final double rain = (cur['precipitation'] as num?)?.toDouble() ?? 0;

    // 7-day forecast build karo
    final List<String> dates =
        List<String>.from(daily['time'] as List);
    final List tempMax =
        List.from(daily['temperature_2m_max'] as List);
    final List tempMin =
        List.from(daily['temperature_2m_min'] as List);
    final List rainSum =
        List.from(daily['precipitation_sum'] as List);
    final List rainProb =
        List.from(daily['precipitation_probability_max'] as List);
    final List windMax =
        List.from(daily['wind_speed_10m_max'] as List);
    final List uvMax =
        List.from(daily['uv_index_max'] as List);
    final List codes =
        List.from(daily['weather_code'] as List);

    List<Map<String, dynamic>> forecast = [];
    for (int i = 0; i < dates.length; i++) {
      final code = (codes[i] as num).toInt();
      final dateStr = dates[i]; // "2024-01-15"
      final parts = dateStr.split('-');
      final displayDate = '${parts[2]}/${parts[1]}'; // "15/01"

      forecast.add({
        'date': displayDate,
        'temp_max': (tempMax[i] as num).round(),
        'temp_min': (tempMin[i] as num).round(),
        'rain_mm': (rainSum[i] as num?)?.toDouble() ?? 0.0,
        'rain_prob': (rainProb[i] as num?)?.toInt() ?? 0,
        'wind_max': (windMax[i] as num).round(),
        'uv_max': (uvMax[i] as num?)?.toDouble() ?? 0.0,
        'code': code,
        'icon': getIcon(code),
        'description': getDescription(code),
        'farming_risk': getFarmingRisk(code),
      });
    }

    // Farming Advisory generate karo
    final advisory = _generateAdvisory(
      temp: temp,
      humidity: humidity,
      wind: wind,
      uv: uv,
      rain: rain,
      weatherCode: weatherCode,
    );

    // TTS ke liye Hindi text
    final ttsText = _buildTTSText(
      city: city,
      temp: temp.round(),
      humidity: humidity,
      description: getDescription(weatherCode),
      wind: wind.round(),
      rainProb: (rainProb.isNotEmpty
          ? (rainProb[0] as num).toInt()
          : 0),
    );

    return {
      'city': city,
      'current_temp': temp.round(),
      'feels_like': feelsLike.round(),
      'humidity': humidity,
      'wind_speed': wind.round(),
      'uv_index': uv,
      'rain_now': rain,
      'weather_code': weatherCode,
      'description': getDescription(weatherCode),
      'icon': getIcon(weatherCode),
      'farming_risk': getFarmingRisk(weatherCode),
      'forecast_7day': forecast,
      'farming_advisory': advisory,
      'tts_text': ttsText,
    };
  }

  // ── STEP 4: FARMING ADVISORY LOGIC ───────────────────
  static List<Map<String, dynamic>> _generateAdvisory({
    required double temp,
    required int humidity,
    required double wind,
    required double uv,
    required double rain,
    required int weatherCode,
  }) {
    List<Map<String, dynamic>> tips = [];

    // Temperature check
    if (temp > 40) {
      tips.add({
        'icon': '🌡️',
        'tip': 'Bahut zyada garmi — Subah 6-9 baje aur shaam 5-7 baje paani do',
        'type': 'danger',
      });
    } else if (temp > 35) {
      tips.add({
        'icon': '☀️',
        'tip': 'Garmi zyada hai — Plants ko dhoop se bachao, mulching karo',
        'type': 'warning',
      });
    } else if (temp < 5) {
      tips.add({
        'icon': '🥶',
        'tip': 'Bahut thandi — Pala girne ka darr hai, fasal ko dhako',
        'type': 'danger',
      });
    } else if (temp < 10) {
      tips.add({
        'icon': '❄️',
        'tip': 'Thandi zyada — Raat mein irrigation band karo',
        'type': 'warning',
      });
    }

    // Rain check
    if (rain > 5 || weatherCode >= 61) {
      tips.add({
        'icon': '🌧️',
        'tip': 'Baarish ho rahi hai — Aaj pesticide/fertilizer mat do',
        'type': 'danger',
      });
    }

    // Wind check
    if (wind > 30) {
      tips.add({
        'icon': '💨',
        'tip': 'Tez hawa — Drone mat udao, spray bhi mat karo aaj',
        'type': 'danger',
      });
    } else if (wind > 20) {
      tips.add({
        'icon': '🌬️',
        'tip': 'Hawa thodi tez — Spray karte waqt direction dhyan rakho',
        'type': 'warning',
      });
    }

    // Humidity check
    if (humidity > 85) {
      tips.add({
        'icon': '💧',
        'tip': 'Bahut zyada nami — Fungal bimari ka darr, fungicide spray karo',
        'type': 'warning',
      });
    } else if (humidity < 25) {
      tips.add({
        'icon': '🏜️',
        'tip': 'Hawa bahut sukhi — Drip irrigation use karo, paani zyada chahiye',
        'type': 'warning',
      });
    }

    // UV Index check
    if (uv > 8) {
      tips.add({
        'icon': '🕶️',
        'tip': 'UV bahut zyada — Dopahar 11-4 baje khet mein mat jao',
        'type': 'warning',
      });
    }

    // Thunderstorm warning
    if (weatherCode >= 95) {
      tips.add({
        'icon': '⛈️',
        'tip': '⚠️ TOOFAN ALERT — Abhi khet mein mat jao, surakshit jagah raho',
        'type': 'danger',
      });
    }

    // All good
    if (tips.isEmpty) {
      tips.add({
        'icon': '✅',
        'tip': 'Aaj ka mausam kheti ke liye bilkul theek hai! Kaam karo.',
        'type': 'good',
      });
    }

    return tips;
  }

  // ── STEP 5: TTS TEXT BUILD ────────────────────────────
  static String _buildTTSText({
    required String city,
    required int temp,
    required int humidity,
    required String description,
    required int wind,
    required int rainProb,
  }) {
    return '$city mein aaj ka mausam: $description. '
        'Taapman $temp degree celsius hai. '
        'Nami $humidity percent hai. '
        'Hawa ki raftaar $wind kilometer per ghanta hai. '
        'Baarish ki sambhavna $rainProb pratishat hai. '
        '${rainProb > 50 ? "Aaj baarish ho sakti hai, dhyan rakhein." : "Mausam theek hai, kheti ke liye accha din hai."}';
  }
}
