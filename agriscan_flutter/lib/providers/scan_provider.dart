
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import '../models/scan_result.dart';
import '../utils/constants.dart';

class ScanProvider extends ChangeNotifier {
  ScanResult? _currentResult;
  bool        _loading = false;
  String      _error   = '';
  String      _selectedLanguage = 'hi';

  ScanResult? get currentResult => _currentResult;
  bool        get loading        => _loading;
  String      get error          => _error;
  String      get selectedLanguage => _selectedLanguage;

  Future<void> init() async {}

  Future<void> saveFarmerData(String name, String crop) async {}

  Future<void> setDemoMode(bool mode) async {}

  Future<void> setLanguage(String lang) async {
    _selectedLanguage = lang;
    notifyListeners();
  }

  // ── AUTO URL DETECT ───────────────────────────
  // Chrome = localhost, Phone = PC IP, Emulator = 10.0.2.2
  String get _baseUrl {
    if (kIsWeb) {
      // Chrome/Browser
      return 'http://localhost:5000';
    }
    // Real Phone ya Emulator
    return AppConstants.backendUrl;
  }

  Future<void> scanImage({
    required Uint8List imageBytes,
    required String cropType,
    required double lat,
    required double lng,
    required String state,
    required String source,
  }) async {
    _loading = true;
    _error   = '';
    notifyListeners();

    try {
      final bytes = imageBytes;
      final b64   = base64Encode(bytes);

      print('📡 URL: $_baseUrl/scan');
      print('📦 Image: ${(bytes.length / 1024).round()} KB');
      print('📍 State: $state | Source: $source');

      final res = await http.post(
        Uri.parse('$_baseUrl/scan'),
        headers: {
          'Content-Type': 'application/json',
          'Accept':       'application/json',
        },
        body: jsonEncode({
          'image':     b64,
          'crop_type': cropType,
          'latitude':  lat,
          'longitude': lng,
          'state':     state,
          'source':    source,
        }),
      ).timeout(
        const Duration(seconds: 90),
        onTimeout: () => throw Exception(
          'Timeout! Backend chal raha hai?\n'
          'Terminal: python app.py'
        ),
      );

      print('📨 Status: ${res.statusCode}');

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true) {
          _currentResult = ScanResult.fromJson(data);
          _error = '';
          print('✅ Scan done! Disease: ${data['disease']}');
        } else {
          _error = data['error'] ?? 'Analysis failed';
        }
      } else {
        try {
          final e = jsonDecode(res.body);
          _error = e['error'] ?? 'Server error ${res.statusCode}';
        } catch (_) {
          _error = 'Server error ${res.statusCode}';
        }
      }

    } on SocketException {
      _error =
        'Backend connect nahi ho raha!\n\n'
        '✅ Check karo:\n'
        '1. python app.py chal raha hai?\n'
        '2. Real phone? → 172.20.10.2:5000 use karo\n'
        '3. Chrome? → localhost:5000 use karo\n'
        '4. Phone + PC ek WiFi pe hai?';
    } catch (e) {
      _error = e.toString().replaceAll('Exception:', '').trim();
      print('❌ Error: $e');
    }

    _loading = false;
    notifyListeners();
  }
}
