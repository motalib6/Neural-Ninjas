import 'package:http/http.dart' as http;
import 'dart:convert';
import '../utils/constants.dart';

class SchemeService {

  // MyScheme.gov.in — No Key Needed!
  static Future<List<Map<String, dynamic>>>
      fetchSchemes({String keyword = 'farmer kisan'}) async {
    try {
      final url =
          '${AppConstants.mySchemeUrl}'
          '?keyword=${Uri.encodeComponent(keyword)}'
          '&lang=en'
          '&pageSize=10';

      final res = await http.get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final schemes = List.from(
          data['data']?['schemes'] ??
          data['schemes'] ?? [],
        );

        return schemes.map<Map<String, dynamic>>((s) {
          return {
            'name': s['name'] ??
                s['schemeName'] ?? 'Unknown Scheme',
            'description': s['description'] ??
                s['briefDescription'] ?? '',
            'ministry': s['ministry'] ?? '',
            'benefit': s['benefit'] ?? '',
            'link': s['link'] ?? s['url'] ?? '',
            'category': 'Agriculture',
          };
        }).toList();
      }
    } catch (e) {
      print('SchemeService error: $e');
    }

    return _hardcodedSchemes();
  }

  static List<Map<String, dynamic>> _hardcodedSchemes() {
    return [
      {
        'name': 'PM-KISAN Samman Nidhi',
        'description': 'Kisan parivaron ko ₹6000 salana '
            '3 kiston mein.',
        'ministry': 'Agriculture Ministry',
        'benefit': '₹6000/year',
        'link': 'https://pmkisan.gov.in',
      },
      {
        'name': 'Pradhan Mantri Fasal Bima Yojna',
        'description': 'Fasal ka bima karo aur nuqsan se '
            'bachao.',
        'ministry': 'Agriculture Ministry',
        'benefit': 'Fasal Suraksha',
        'link': 'https://pmfby.gov.in',
      },
      {
        'name': 'Kisan Credit Card (KCC)',
        'description': 'Sirf 4% byaaj mein ₹3 lakh tak '
            'ka loan.',
        'ministry': 'Finance Ministry',
        'benefit': '₹3 Lakh Loan @ 4%',
        'link': 'https://www.nabard.org',
      },
      {
        'name': 'Soil Health Card Yojna',
        'description': 'Apni zameen ki mitti ka test '
            'bilkul free mein karwao.',
        'ministry': 'Agriculture Ministry',
        'benefit': 'Free Soil Testing',
        'link': 'https://soilhealth.dac.gov.in',
      },
    ];
  }
}
