import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'dart:async';

class ApiService {
  // ── URL changes based on platform ───────────────────────
  // Chrome/Web:          http://localhost:5000
  // Android emulator:    http://10.0.2.2:5000
  // Android real phone:  http://YOUR_LAPTOP_IP:5000
  // Windows desktop:     http://localhost:5000
  static String get baseUrl {
    if (kIsWeb) return 'http://localhost:5000';
    // For Android emulator — change to your laptop IP for real phone
    return 'http://10.0.2.2:5000';
  }

  static const Duration _timeout = Duration(seconds: 120);

  // ── Check if backend is online ───────────────────────────
  static Future<bool> checkServerHealth() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── Main analyze endpoint ────────────────────────────────
  static Future<Map<String, dynamic>> analyzeImage({
    required XFile imageFile,
    required String farmerName,
    required String cropType,
    required double lat,
    required double lon,
    String language = 'hi',
    void Function(String step)? onStep,
  }) async {
    onStep?.call('📡 Encoding image...');

    final bytes = await imageFile.readAsBytes();
    final imgB64 = base64Encode(bytes);

    onStep?.call('🤖 Running Mega Scan Pipeline...');

    try {
      final res = await http.post(
        Uri.parse('$baseUrl/scan'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'image': imgB64,
          'crop_type': cropType,
          'user_id': farmerName,
          'latitude': lat,
          'longitude': lon,
          'state': 'Punjab', // Dynamic state calculation can be added
        }),
      ).timeout(_timeout);

      if (res.statusCode == 200) {
        onStep?.call('✅ Scan complete!');
        return jsonDecode(res.body) as Map<String, dynamic>;
      } else {
        throw Exception('Server error ${res.statusCode}: ${res.body}');
      }
    } on TimeoutException {
      throw Exception('Server timeout — check connection.');
    } catch (e) {
      throw Exception('Connection failed: $e');
    }
  }

  // ── Chat init ─────────────────────────────────────────────
  static Future<Map<String, dynamic>> initChat({
    required String farmerName,
    required String crop,
    required double healthScore,
    required String disease,
    String language = 'hinglish',
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/chat/init'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'farmer_name': farmerName,
              'crop': crop,
              'health_score': healthScore,
              'disease': disease,
              'language': language,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      // Fallback if server error
      return _chatFallback();
    } catch (_) {
      return _chatFallback();
    }
  }

  // ── Chat message ──────────────────────────────────────────
  static Future<String> sendChatMessage({
    required String sessionId,
    required String message,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/chat/message'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'session_id': sessionId,
              'message': message,
            }),
          )
          .timeout(const Duration(seconds: 180));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return data['response'] ?? data['reply'] ?? 'No response from advisor';
      }
      return 'Server error ${res.statusCode}. Backend chal raha hai?';
    } catch (e) {
      return 'Connection error: $e\n\nCheck: Is Flask backend running on $baseUrl?';
    }
  }

  // ── Notifications ─────────────────────────────────────────
  static Future<Map<String, dynamic>> getNotifications({
    int farmerId = 1,
    int limit = 20,
  }) async {
    try {
      final res = await http
          .get(Uri.parse(
              '$baseUrl/notifications?farmer_id=$farmerId&limit=$limit'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'success': false, 'notifications': [], 'unread_count': 0};
    } catch (_) {
      return {'success': false, 'notifications': [], 'unread_count': 0};
    }
  }

  // ── Soil data ─────────────────────────────────────────────
  static Future<Map<String, dynamic>> getSoilData(
      double lat, double lon) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/soil?lat=$lat&lon=$lon'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'success': false, 'source': 'none'};
    } catch (_) {
      return {'success': false, 'source': 'offline'};
    }
  }

  // ── Climate data ──────────────────────────────────────────
  static Future<Map<String, dynamic>> getClimateData(
      double lat, double lon) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/climate?lat=$lat&lon=$lon'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'success': false, 'source': 'none'};
    } catch (_) {
      return {'success': false, 'source': 'offline'};
    }
  }

  // ── Crop requirements ─────────────────────────────────────
  static Future<Map<String, dynamic>> getCropRequirements(String crop) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/crop/requirements?crop=$crop'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'success': false, 'source': 'none'};
    } catch (_) {
      return {'success': false, 'source': 'offline'};
    }
  }

  // ── Mandi prices ──────────────────────────────────────────
  static Future<Map<String, dynamic>> getMandiPrices({
    required String crop,
    String state = 'Maharashtra',
  }) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/mandi/prices?crop=$crop&state=$state'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'success': false, 'prices': [], 'source': 'offline'};
    } catch (_) {
      return {'success': false, 'prices': [], 'source': 'offline'};
    }
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  //  GOOGLE API METHODS (5 features, 1 key)
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  // ── Translation ────────────────────────────────────────────
  static Future<Map<String, dynamic>> translateText({
    required String text,
    required String targetLang,
    String sourceLang = 'en',
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/google/translate'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'text': text,
              'target_lang': targetLang,
              'source_lang': sourceLang,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'translated': text, 'source': 'failed'};
    } catch (_) {
      return {'translated': text, 'source': 'offline'};
    }
  }

  // ── Text-to-Speech (returns base64 audio) ──────────────────
  static Future<Map<String, dynamic>> textToSpeech({
    required String text,
    String language = 'hi',
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/google/tts'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'text': text,
              'language': language,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'audio_base64': '', 'source': 'failed'};
    } catch (_) {
      return {'audio_base64': '', 'source': 'offline'};
    }
  }

  // ── Speech-to-Text (send audio bytes) ──────────────────────
  static Future<Map<String, dynamic>> speechToText({
    required List<int> audioBytes,
    required String fileName,
    String language = 'hi',
  }) async {
    try {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/google/stt'),
      );
      req.fields['language'] = language;
      req.files.add(http.MultipartFile.fromBytes(
        'audio',
        audioBytes,
        filename: fileName,
      ));

      final streamed = await req.send().timeout(const Duration(seconds: 15));
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode == 200) {
        return jsonDecode(body) as Map<String, dynamic>;
      }
      return {'text': '', 'source': 'failed'};
    } catch (_) {
      return {'text': '', 'source': 'offline'};
    }
  }

  // ── YouTube Disease Videos ─────────────────────────────────
  static Future<Map<String, dynamic>> getDiseaseVideos({
    required String disease,
    required String crop,
    String language = 'hi',
  }) async {
    try {
      final res = await http
          .get(Uri.parse(
              '$baseUrl/videos/disease?disease=$disease&crop=$crop&language=$language'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'videos': [], 'source': 'failed'};
    } catch (_) {
      return {'videos': [], 'source': 'offline'};
    }
  }

  // ── Nearby Mandis (Map) ────────────────────────────────────
  static Future<Map<String, dynamic>> getNearbyMandis({
    required double lat,
    required double lon,
    required String crop,
    int radius = 50,
  }) async {
    try {
      final res = await http
          .get(Uri.parse(
              '$baseUrl/mandi/nearby?lat=$lat&lon=$lon&crop=$crop&radius=$radius'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'mandis': [], 'source': 'failed'};
    } catch (_) {
      return {'mandis': [], 'source': 'offline'};
    }
  }

  // ── Price History (Charts) ─────────────────────────────────
  static Future<Map<String, dynamic>> getPriceHistory({
    required String crop,
    String state = 'Maharashtra',
  }) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/mandi/chart?crop=$crop&state=$state'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'price_history': {}, 'source': 'failed'};
    } catch (_) {
      return {'price_history': {}, 'source': 'offline'};
    }
  }

  // ── Location Hierarchy ─────────────────────────────────────
  static Future<Map<String, dynamic>> getLocationHierarchy() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/mandi/locations'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {};
    } catch (_) {
      return {};
    }
  }

  // ── Supported Languages ────────────────────────────────────
  static Future<Map<String, dynamic>> getSupportedLanguages() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/languages'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'languages': {}};
    } catch (_) {
      return {'languages': {}};
    }
  }

  // ── Chat fallback when backend unavailable ────────────────
  static Map<String, dynamic> _chatFallback() {
    return {
      'success': true,
      'session_id': 'demo_session',
      'greeting': 'Namaste! 🙏 Main demo mode mein hoon. '
          'Backend start karein real chatbot ke liye.\n\n'
          'Aap mujhse pooch sakte hain:\n'
          '• Fasal ki bimari kaise theek karein?\n'
          '• NPK kitna dena chahiye?\n'
          '• Mausam ke hisaab se kya karein?',
      'is_demo': true,
    };
  }
}
