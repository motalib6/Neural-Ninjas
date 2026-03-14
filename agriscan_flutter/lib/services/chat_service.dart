import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_service.dart';

class ChatService {
  static String get baseUrl => ApiService.baseUrl;

  static Future<Map<String, dynamic>> initChat({
    required String farmerName,
    required String cropType,
    required double healthScore,
    required String disease,
    required Map<String, dynamic> npk,
    required double yieldPrediction,
    required String language,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/chat/init'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'farmer_name': farmerName,
          'crop': cropType,
          'health_score': healthScore,
          'disease': disease,
          'npk': npk,
          'yield': yieldPrediction,
          'language': language,
        }),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      throw Exception('Failed to init chat');
    } catch (e) {
      throw Exception('Network logic error: $e');
    }
  }

  static Future<String> sendMessage({
    required String sessionId,
    required String message,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/chat/message'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'session_id': sessionId,
        'message': message,
      }),
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body)['response'];
    }
    return 'Failed to send message';
  }

  static Stream<String> streamMessage({
    required String sessionId,
    required String message,
  }) async* {
    final client = http.Client();
    try {
      final request = http.Request('POST', Uri.parse('$baseUrl/chat/stream'))
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'session_id': sessionId, 'message': message});
        
      final response = await client.send(request);
      
      if (response.statusCode != 200) {
        yield '[Connection Error]';
        return;
      }
      
      final stream = response.stream.transform(utf8.decoder);
      
      await for (var chunk in stream) {
        final lines = chunk.split('\n');
        for (var line in lines) {
          if (line.startsWith('data: ')) {
            final dataStr = line.substring(6);
            if (dataStr == '[DONE]') {
              return;
            }
            try {
              final parsed = jsonDecode(dataStr);
              yield parsed['chunk'] ?? '';
            } catch (_) {
              // Handle malformed json
            }
          }
        }
      }
    } catch (e) {
      yield '[Connection lost, retry karein]';
    } finally {
      client.close();
    }
  }

  static Future<List<String>> getQuickTips(String sessionId) async {
    final response = await http.get(Uri.parse('$baseUrl/chat/tips/$sessionId'));
    if (response.statusCode == 200) {
      final List<dynamic> tips = jsonDecode(response.body)['tips'] ?? [];
      return tips.map((e) => e.toString()).toList();
    }
    return [];
  }
}
