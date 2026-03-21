import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import '../models/scan_result.dart';
import '../utils/constants.dart';

class ScanProvider extends ChangeNotifier {
  ScanResult? _currentResult;
  bool   _loading = false;
  String _error   = '';
  String _status  = '';  // Step status dikhao

  String _selectedLanguage = 'hi'; // default Hindi as per initial messages

  ScanResult? get currentResult => _currentResult;
  bool        get loading        => _loading;
  String      get error          => _error;
  String      get status         => _status;
  String      get selectedLanguage => _selectedLanguage;

  void setLanguage(String langCode) {
    _selectedLanguage = langCode;
    notifyListeners();
  }

  // URL auto select
  String get _url {
    if (kIsWeb) return 'http://localhost:5000';
    return AppConstants.backendUrl;
  }

  void _setStatus(String s) {
    _status = s;
    print('[SCAN] $s');
    notifyListeners();
  }

  Future<void> scanImage({
    File?   imageFile,
    Uint8List? imageBytes,
    required String cropType,
    required double lat,
    required double lng,
    required String state,
    required String source,
  }) async {
    // Reset sab kuch
    _loading       = true;
    _error         = '';
    _currentResult = null;
    _status        = '';
    notifyListeners();

    try {
      _setStatus('📸 Image read ho rahi hai...');
      Uint8List bytes;
      if (imageBytes != null) {
        bytes = imageBytes;
      } else if (imageFile != null) {
        bytes = await imageFile.readAsBytes();
      } else {
        throw Exception('No image data provided');
      }

      final b64   = base64Encode(bytes);

      print('[SCAN] Image size: ${(bytes.length/1024).round()} KB');
      print('[SCAN] URL: $_url/scan');
      print('[SCAN] State: $state | Crop: $cropType');

      _setStatus('🤖 AI analysis ho rahi hai...');

      final response = await http.post(
        Uri.parse('$_url/scan'),
        headers: {
          'Content-Type': 'application/json',
          'Accept':       'application/json',
        },
        body: jsonEncode({
          'image':     b64,
          'crop_type': cropType.isEmpty ? 'auto' : cropType,
          'latitude':  lat,
          'longitude': lng,
          'state':     state.isEmpty ? 'Punjab' : state,
          'source':    source,
        }),
      ).timeout(
        const Duration(seconds: 90),
        onTimeout: () {
          throw Exception(
            'Server timeout!\n'
            'Backend chal raha hai?\n'
            'python app.py run karo'
          );
        },
      );

      print('[SCAN] Response: ${response.statusCode}');
      print('[SCAN] Body preview: '
            '${response.body.substring(0, response.body.length.clamp(0, 300))}');

      if (response.statusCode == 200) {
        _setStatus('✅ Result process ho raha hai...');

        Map<String, dynamic> data;
        try {
          data = jsonDecode(response.body);
        } catch (e) {
          throw Exception('Response parse error: $e');
        }

        if (data['success'] == true) {
          try {
            _currentResult = ScanResult.fromJson(data);
            _error  = '';
            _status = '✅ Done!';
            print('[SCAN] ✅ Result set: '
                  '${_currentResult?.disease}');
          } catch (e) {
            print('[SCAN] fromJson error: $e');
            print('[SCAN] Raw data: $data');
            // Manually set karo agar fromJson fail ho
            _currentResult = ScanResult.manual(
              disease:    data['disease']    ?? 'Unknown',
              confidence: (data['confidence'] ?? 0).toDouble(),
              severity:   data['severity']   ?? 'medium',
              crop:       data['detected_crop'] ?? 'Crop',
              health:     (data['health_score'] ?? 50).toDouble(),
              steps:      List<String>.from(
                          data['treatment_steps'] ?? []),
              description:data['description'] ?? '',
            );
            _error = '';
          }
        } else {
          _error = data['error'] ?? 'Analysis failed';
          print('[SCAN] API error: $_error');
        }

      } else {
        String errMsg = 'Server error ${response.statusCode}';
        try {
          final e = jsonDecode(response.body);
          errMsg = e['error'] ?? errMsg;
        } catch (_) {}
        _error = errMsg;
        print('[SCAN] HTTP error: $_error');
      }

    } on SocketException catch (e) {
      _error =
        '❌ Backend connect nahi ho raha!\n\n'
        'Karo:\n'
        '1. Terminal mein: python app.py\n'
        '2. Phone aur PC ek WiFi pe?\n'
        '3. constants.dart mein IP sahi hai?\n'
        '   Current: ${AppConstants.backendUrl}';
      print('[SCAN] SocketException: $e');

    } on HttpException catch (e) {
      _error = 'HTTP Error: $e';

    } catch (e) {
      _error = e.toString()
          .replaceAll('Exception:', '').trim();
      print('[SCAN] Error: $e');
    }

    _loading = false;
    notifyListeners();
    print('[SCAN] Final result: '
          '${_currentResult != null ? "✅ SET" : "❌ NULL"}');
    print('[SCAN] Error: $_error');
  }
}
