import 'package:http/http.dart' as http;
import 'dart:convert';
import '../utils/constants.dart';

class MandiService {

  // ── REAL data.gov.in API CALL ─────────────────
  static Future<List<Map<String, dynamic>>> fetchPrices({
    required String state,
    String crop = '',
    int limit = 20,
  }) async {
    try {
      String url =
          '${AppConstants.mandiApiUrl}'
          '?api-key=${AppConstants.dataGovKey}'
          '&format=json'
          '&filters[State]=$state'
          '&limit=$limit'
          '&offset=0';

      if (crop.isNotEmpty) {
        url += '&filters[Commodity]=$crop';
      }

      final res = await http.get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final records = List.from(data['records'] ?? []);

        return records.map<Map<String, dynamic>>((r) {
          return {
            'crop': r['commodity'] ??
                r['Commodity'] ?? 'Unknown',
            'market': r['market'] ??
                r['Market'] ?? 'Unknown',
            'state': r['state'] ?? r['State'] ?? state,
            'district': r['district'] ??
                r['District'] ?? '',
            'min_price': double.tryParse(
                    r['min_price']?.toString() ??
                    r['Min Price']?.toString() ?? '0') ?? 0,
            'max_price': double.tryParse(
                    r['max_price']?.toString() ??
                    r['Max Price']?.toString() ?? '0') ?? 0,
            'modal_price': double.tryParse(
                    r['modal_price']?.toString() ??
                    r['Modal Price']?.toString() ?? '0') ?? 0,
            'date': r['arrival_date'] ??
                r['Arrival Date'] ?? '',
          };
        }).toList();
      }
    } catch (e) {
      print('MandiService error: $e');
    }

    return _fallbackPrices(state, crop);
  }

  // ── PRICE HISTORY (30 din) ────────────────────
  static Future<List<Map<String, dynamic>>> fetchHistory({
    required String crop,
    required String state,
  }) async {
    // data.gov.in se history fetch karo
    try {
      final url =
          '${AppConstants.mandiApiUrl}'
          '?api-key=${AppConstants.dataGovKey}'
          '&format=json'
          '&filters[State]=$state'
          '&filters[Commodity]=$crop'
          '&limit=30'
          '&offset=0';

      final res = await http.get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final records = List.from(data['records'] ?? []);

        return records.map<Map<String, dynamic>>((r) {
          final modal = double.tryParse(
                  r['modal_price']?.toString() ??
                  r['Modal Price']?.toString() ?? '0') ?? 0;
          final date = r['arrival_date'] ??
              r['Arrival Date'] ?? '';
          return {
            'date': date.length >= 5
                ? date.substring(0, 5) // DD-MM
                : date,
            'price': modal.round(),
            'min': double.tryParse(
                        r['min_price']?.toString() ?? '0')
                    ?.round() ?? 0,
            'max': double.tryParse(
                        r['max_price']?.toString() ?? '0')
                    ?.round() ?? 0,
          };
        }).toList();
      }
    } catch (e) {
      print('History fetch error: $e');
    }

    return _fallbackHistory(crop);
  }

  static List<Map<String, dynamic>> _fallbackPrices(
      String state, String crop) {
    return [
      {
        'crop': crop.isNotEmpty ? crop : 'Gehu',
        'market': '$state Mandi',
        'state': state,
        'district': '',
        'min_price': 2050.0,
        'max_price': 2400.0,
        'modal_price': 2275.0,
        'date': DateTime.now().toString().substring(0, 10),
      },
    ];
  }

  static List<Map<String, dynamic>> _fallbackHistory(
      String crop) {
    final base = 2200;
    return List.generate(30, (i) {
      final variation = (i % 5 - 2) * 30;
      return {
        'date': '${i + 1}/01',
        'price': base + variation,
        'min': base + variation - 100,
        'max': base + variation + 100,
      };
    });
  }
}
