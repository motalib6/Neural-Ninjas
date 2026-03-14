import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:math';
import '../models/notification_model.dart';
import '../utils/constants.dart';

class NotificationService {

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static const String _prefKey = 'app_notifications';

  // ══════════════════════════════════════════════
  // INITIALIZE
  // ══════════════════════════════════════════════
  static Future<void> initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(settings);
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _addDefaultNotifications();
  }

  // ══════════════════════════════════════════════
  // SYSTEM NOTIFICATION SHOW
  // ══════════════════════════════════════════════
  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'agriscan_main',
      'AgriScan Alerts',
      importance: Importance.high,
      priority: Priority.high,
      color: Color(0xFF1B5E20),
    );
    await _plugin.show(
      id, title, body,
      const NotificationDetails(android: androidDetails),
    );
  }

  // ══════════════════════════════════════════════
  // SAVE / LOAD / DELETE
  // ══════════════════════════════════════════════
  static Future<List<AppNotification>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_prefKey);
    if (jsonStr == null) return [];
    final List decoded = jsonDecode(jsonStr);
    return decoded
        .map((e) => AppNotification.fromJson(e))
        .toList()
      ..sort((a, b) => b.time.compareTo(a.time));
  }

  static Future<void> saveAll(List<AppNotification> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _prefKey, jsonEncode(list.map((n) => n.toJson()).toList()));
  }

  static Future<void> addNotification(AppNotification notif) async {
    final all = await getAll();
    if (all.any((n) => n.id == notif.id)) return;
    all.insert(0, notif);
    if (all.length > 50) all.removeLast();
    await saveAll(all);
    await showNotification(
      id: notif.id.hashCode,
      title: '${notif.icon} ${notif.title}',
      body: notif.body,
    );
  }

  static Future<int> getUnreadCount() async {
    final all = await getAll();
    return all.where((n) => !n.isRead).length;
  }

  static Future<void> markAllRead() async {
    final all = await getAll();
    for (var n in all) { n.isRead = true; }
    await saveAll(all);
  }

  static Future<void> deleteNotification(String id) async {
    final all = await getAll();
    all.removeWhere((n) => n.id == id);
    await saveAll(all);
  }

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey);
  }

  // ══════════════════════════════════════════════
  // MAIN FETCH — SABHI LIVE DATA
  // ══════════════════════════════════════════════
  static Future<void> fetchAndNotify({
    double lat = 28.6139,
    double lng = 77.2090,
    String state = 'Punjab',
  }) async {
    await Future.wait([
      _checkWeatherAlerts(lat, lng),
      _fetchFarmingNews(),
      _fetchMandiPrices(state),
      _fetchGovernmentSchemes(),
      _addDailyTip(),
    ]);
  }

  // ══════════════════════════════════════════════
  // 1. WEATHER ALERTS — Open-Meteo (FREE No Key)
  // ══════════════════════════════════════════════
  static Future<void> _checkWeatherAlerts(
      double lat, double lng) async {
    try {
      final url = Uri.parse(
        '${AppConstants.openMeteoUrl}'
        '?latitude=$lat&longitude=$lng'
        '&daily=precipitation_probability_max,'
        'temperature_2m_max,wind_speed_10m_max,weather_code'
        '&forecast_days=3&timezone=Asia/Kolkata',
      );

      final res = await http.get(url)
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        return;
      }

      final data = jsonDecode(res.body);
      final daily = data['daily'];
      final dates = List<String>.from(daily['time']);
      final rainProb =
          List.from(daily['precipitation_probability_max']);
      final tempMax = List.from(daily['temperature_2m_max']);
      final windMax = List.from(daily['wind_speed_10m_max']);
      final codes = List.from(daily['weather_code']);

      for (int i = 0; i < dates.length; i++) {
        final rain = (rainProb[i] as num?)?.toInt() ?? 0;
        final temp = (tempMax[i] as num?)?.toDouble() ?? 30;
        final wind = (windMax[i] as num?)?.toDouble() ?? 10;
        final code = (codes[i] as num?)?.toInt() ?? 0;
        final day = i == 0
            ? 'Aaj'
            : i == 1
                ? 'Kal'
                : '2 din baad';

        if (rain >= 70) {
          await addNotification(AppNotification(
            id: 'weather_rain_${dates[i]}',
            title: 'Baarish Alert 🌧️',
            body: '$day baarish $rain% sambhavna.',
            type: 'weather',
            icon: '🌧️',
            time: DateTime.now(),
            actionRoute: '/weather',
            priority: 'high',
            actionText: 'Pesticide/fertilizer mat daalo khet mein. Baarish se chemical dhul jayega.',
          ));
        }
        if (temp >= 42) {
          await addNotification(AppNotification(
            id: 'weather_heat_${dates[i]}',
            title: 'Loo Ka Khatara 🌡️',
            body: '$day taapman ${temp.round()}°C tak.',
            type: 'weather',
            icon: '🌡️',
            time: DateTime.now(),
            actionRoute: '/weather',
            priority: 'urgent',
            actionText: 'Fasal ko extra paani do aur dopahar mein khet mein mat jao.',
          ));
        }
        if (code >= 95) {
          await addNotification(AppNotification(
            id: 'weather_storm_${dates[i]}',
            title: '⛈️ Toofan Alert — ZARURI',
            body: '$day aandhi-toofan ki sambhavna!',
            type: 'weather',
            icon: '⛈️',
            time: DateTime.now(),
            actionRoute: '/weather',
            priority: 'urgent',
            actionText: 'Drone mat udao. Khet mein jaana avoid karo aur fasal ko sahara do.',
          ));
        }
        if (wind >= 35) {
          await addNotification(AppNotification(
            id: 'weather_wind_${dates[i]}',
            title: 'Tez Hawa Alert 💨',
            body: '$day hawa ${wind.round()} km/h. '
                'Spray aur drone band rakho.',
            type: 'weather',
            icon: '💨',
            time: DateTime.now(),
            actionRoute: '/weather',
          ));
        }
      }
    } catch (e) {
      print('Weather alert error: $e');
    }
  }

  // ══════════════════════════════════════════════
  // 2. FARMING NEWS — NewsAPI
  // Key: a291193a3ce44e9fbbfdf0c4a7e0e25d
  // ══════════════════════════════════════════════
  static Future<void> _fetchFarmingNews() async {
    try {
      final url = Uri.parse(
        '${AppConstants.newsApiUrl}'
        '?q=farming+agriculture+kisan+MSP+india'
        '&language=en'
        '&sortBy=publishedAt'
        '&pageSize=5'
        '&apiKey=${AppConstants.newsApiKey}',
      );

      final res = await http.get(url)
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final articles = List.from(data['articles'] ?? []);

        for (int i = 0;
            i < articles.length && i < 3;
            i++) {
          final a = articles[i];
          final title = a['title'] as String? ?? '';
          final publishedAt =
              a['publishedAt'] as String? ?? '';
          if (title.isEmpty) continue;

          await addNotification(AppNotification(
            id: 'news_${publishedAt}_$i',
            title: '📰 Nayi Kisan Khabar',
            body: title.length > 120
                ? '${title.substring(0, 120)}...'
                : title,
            type: 'news',
            icon: '📰',
            time: DateTime.tryParse(publishedAt) ??
                DateTime.now(),
            actionRoute: '/chat',
            priority: 'medium',
            actionText: 'Is khabar ke baare mein Farm Advisor se baat karein.',
          ));
        }
      } else {
        // API limit ho gayi — fallback use karo
        await _addFallbackNews();
      }
    } catch (_) {
      await _addFallbackNews();
    }
  }

  // ══════════════════════════════════════════════
  // 3. MANDI PRICES — data.gov.in REAL API
  // Key: 579b464db66ec23bdd000001cdd3946e44ce4aad7209ff7b23ac571b
  // Resource: 35985678-0d79-46b4-9ed6-6f13308a1d24
  // ══════════════════════════════════════════════
  static Future<void> _fetchMandiPrices(String state) async {
    try {
      final url = Uri.parse(
        '${AppConstants.mandiApiUrl}'
        '?api-key=${AppConstants.dataGovKey}'
        '&format=json'
        '&filters[State]=$state'
        '&limit=10'
        '&offset=0',
      );

      final res = await http.get(url)
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final records = List.from(data['records'] ?? []);

        if (records.isNotEmpty) {
          // Top 3 prices se notification banao
          final StringBuffer priceText = StringBuffer();
          int count = 0;

          for (var r in records) {
            if (count >= 3) break;
            final crop = r['commodity'] ?? r['Commodity'] ?? '';
            final modal = r['modal_price'] ??
                r['Modal Price'] ?? '0';
            // market variable removed as it was unused

            if (crop.isNotEmpty) {
              priceText.write('$crop: ₹$modal | ');
              count++;
            }
          }

          final today =
              DateTime.now().toString().substring(0, 10);

          await addNotification(AppNotification(
            id: 'mandi_live_$today',
            title: '📈 Aaj Ka Live Mandi Bhav — $state',
            body: priceText.toString().isNotEmpty
                ? '${priceText.toString().trimRight().replaceAll(RegExp(r'\|$'), '')} (per quintal)'
                : 'Aaj ke mandi bhav check karo Market tab mein.',
            type: 'mandi',
            icon: '📈',
            time: DateTime.now(),
            actionRoute: '/market',
          ));
        }
      } else {
        await _addFallbackMandiPrices();
      }
    } catch (e) {
      print('Mandi API error: $e');
      await _addFallbackMandiPrices();
    }
  }

  static Future<void> _addFallbackMandiPrices() async {
    final today =
        DateTime.now().toString().substring(0, 10);
    final all = await getAll();
    if (all.any((n) => n.id == 'mandi_fallback_$today')) {
      return;
    }

    await addNotification(AppNotification(
      id: 'mandi_fallback_$today',
      title: '📈 Mandi Bhav Update',
      body: 'Gehu: ₹2,275 | Dhan: ₹2,183 | Makai: ₹1,962 '
          '| Pyaz: ₹1,850 | Tamatar: ₹2,100 (per quintal)',
      type: 'mandi',
      icon: '📈',
      time: DateTime.now(),
      actionRoute: '/market',
    ));
  }

  // ══════════════════════════════════════════════
  // 4. GOVT SCHEMES — MyScheme API (No Key!)
  // URL: api.myscheme.gov.in/search/v4/schemes
  // ══════════════════════════════════════════════
  static Future<void> _fetchGovernmentSchemes() async {
    try {
      // MyScheme API — No Key Needed!
      final url = Uri.parse(
        '${AppConstants.mySchemeUrl}'
        '?keyword=farmer+kisan+agriculture'
        '&lang=en'
        '&pageSize=3',
      );

      final res = await http.get(url)
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final schemes = List.from(
            data['data']?['schemes'] ?? data['schemes'] ?? []);

        for (int i = 0;
            i < schemes.length && i < 2;
            i++) {
          final s = schemes[i];
          final name = s['name'] ??
              s['schemeName'] ??
              s['title'] ??
              '';
          final desc = s['description'] ??
              s['briefDescription'] ??
              '';
          final id = 'scheme_myscheme_${name.hashCode}';

          if (name.isEmpty) continue;

          await addNotification(AppNotification(
            id: id,
            title: '🏛️ Sarkari Yojna: $name',
            body: desc.length > 120
                ? '${desc.substring(0, 120)}...'
                : desc.isNotEmpty
                    ? desc
                    : '$name ke liye apply karo. '
                        'Najdiki CSC center jao.',
            type: 'scheme',
            icon: '🏛️',
            time: DateTime.now(),
            actionRoute: '/chat',
          ));
        }
      } else {
        await _addHardcodedSchemes();
      }
    } catch (_) {
      await _addHardcodedSchemes();
    }
  }

  static Future<void> _addHardcodedSchemes() async {
    final schemes = [
      {
        'id': 'pmkisan_ekyc_2024',
        'title': 'PM-KISAN eKYC Zaroori ⚠️',
        'body': 'PM-KISAN ki agli kist ke liye eKYC '
            'zaroori hai. pmkisan.gov.in par abhi karo.',
        'icon': '🏛️',
      },
      {
        'id': 'kcc_scheme_2024',
        'title': 'Kisan Credit Card — 4% Byaaj 💳',
        'body': 'KCC par ₹3 lakh tak ka loan sirf '
            '4% byaaj mein. Apne bank se sampark karo.',
        'icon': '💳',
      },
      {
        'id': 'pmfby_2024',
        'title': 'Fasal Bima PMFBY — Apply Karo 📋',
        'body': 'Pradhan Mantri Fasal Bima Yojna mein '
            'registration karo. Fasal surakshit karein.',
        'icon': '📋',
      },
      {
        'id': 'soil_health_2024',
        'title': 'Mitti Swasthya Card — FREE 🌱',
        'body': 'Apni zameen ka soil test bilkul free mein. '
            'Najdiki krishi kendra jao aaj hi.',
        'icon': '🌱',
      },
    ];

    for (var s in schemes) {
      final all = await getAll();
      if (all.any((n) => n.id == s['id'])) continue;

      await addNotification(AppNotification(
        id: s['id']!,
        title: s['title']!,
        body: s['body']!,
        type: 'scheme',
        icon: s['icon']!,
        time: DateTime.now(),
        actionRoute: '/chat',
      ));
    }
  }

  // ══════════════════════════════════════════════
  // 5. DAILY FARMING TIP
  // ══════════════════════════════════════════════
  static Future<void> _addDailyTip() async {
    final prefs = await SharedPreferences.getInstance();
    final today =
        DateTime.now().toString().substring(0, 10);
    if (prefs.getString('last_tip_date') == today) return;

    final tips = [
      {
        'title': 'Subah Ki Salah 🌅',
        'body': 'Spray subah 6-9 baje karo. '
            'Dhoop mein chemical udh jaata hai.',
      },
      {
        'title': 'Paani Bachao 💧',
        'body': 'Drip irrigation se 40-60% paani bachta hai. '
            'Ek baar lagao, saalon fayda uthao.',
      },
      {
        'title': 'Mitti Ki Sehat 🌱',
        'body': 'Har 3 saal mein mitti test karwao. '
            'Sahi khad se 20-30% zyada utpadan.',
      },
      {
        'title': 'Neem Oil Spray 🌿',
        'body': 'Neem oil se kai keede bhagao. '
            'Chemical se sasta aur surakshit.',
      },
      {
        'title': 'Fasal Chakra 🔄',
        'body': 'Ek hi khet mein baar baar ek fasal mat ugao. '
            'Mitti ki shakti bani rehti hai.',
      },
      {
        'title': 'Mandi Ka Sahi Waqt 📈',
        'body': 'Fasal turant mat becho. '
            'Cold storage use karo, jab bhav badhe tab becho.',
      },
      {
        'title': 'Certified Beej 🌾',
        'body': 'Sirf certified seeds use karo. '
            'Naqli beej se poori mehnat barbaad.',
      },
    ];

    final tip = tips[DateTime.now().weekday % tips.length];

    await addNotification(AppNotification(
      id: 'daily_tip_$today',
      title: tip['title']!,
      body: tip['body']!,
      type: 'tip',
      icon: '🌾',
      time: DateTime.now(),
      actionRoute: '/chat',
      priority: 'low',
      actionText: 'Aise hi aur sujhaav pane ke liye humse jude rahein.',
    ));

    await prefs.setString('last_tip_date', today);
  }

  // ══════════════════════════════════════════════
  // FALLBACK NEWS
  // ══════════════════════════════════════════════
  static Future<void> _addFallbackNews() async {
    final fallbacks = [
      {
        'id': 'news_msp_2024',
        'title': 'Gehu MSP 2024-25 Badha',
        'body': 'Sarkar ne gehu MSP ₹2,275/quintal kiya. '
            'Pichhle saal se ₹150 zyada.',
        'icon': '💰',
      },
      {
        'id': 'news_pmkisan_19',
        'title': 'PM-KISAN 19th Installment',
        'body': 'PM-KISAN ki 19vi kist jald aane wali hai. '
            'eKYC complete karo abhi.',
        'icon': '🏛️',
      },
      {
        'id': 'news_kharif_2024',
        'title': 'Kharif Fasal Bima Last Date',
        'body': 'PMFBY registration ki aakhri tarikh nazdik. '
            'Abhi apply karo.',
        'icon': '📋',
      },
    ];

    for (var n in fallbacks) {
      final all = await getAll();
      if (all.any((notif) => notif.id == n['id'])) continue;

      await addNotification(AppNotification(
        id: n['id']!,
        title: n['title']!,
        body: n['body']!,
        type: 'news',
        icon: n['icon']!,
        time: DateTime.now()
            .subtract(Duration(hours: Random().nextInt(6))),
        actionRoute: '/chat',
      ));
    }
  }

  // ══════════════════════════════════════════════
  // DEFAULT (First Time App Open)
  // ══════════════════════════════════════════════
  static Future<void> _addDefaultNotifications() async {
    final all = await getAll();
    if (all.isNotEmpty) {
      return;
    }

    final defaults = [
      AppNotification(
        id: 'welcome_agriscan',
        title: '🎉 AgriScan AI mein Swagat!',
        body: 'Apni fasal ki photo lo aur AI se bimari pata karo.',
        type: 'tip',
        icon: '🎉',
        time: DateTime.now(),
        actionRoute: '/scan',
        priority: 'medium',
        actionText: 'Scan icon par click karein aur photo kheechein.',
      ),
      AppNotification(
        id: 'mandi_welcome',
        title: '📈 Aaj Ka Mandi Bhav',
        body: 'Gehu: ₹2,275 | Dhan: ₹2,183 | Makai: ₹1,962',
        type: 'mandi',
        icon: '📈',
        time: DateTime.now().subtract(const Duration(hours: 1)),
        actionRoute: '/market',
        priority: 'medium',
        actionText: 'Market tab mein sabhi faslon ke bhav dekhein.',
      ),
      AppNotification(
        id: 'weather_welcome',
        title: '🌤️ Weather Alerts On Karo',
        body: 'Location permission do — apne khet ke liye real-time mausam alert pao.',
        type: 'weather',
        icon: '🌤️',
        time: DateTime.now().subtract(const Duration(hours: 2)),
        actionRoute: '/weather',
        priority: 'high',
        actionText: 'Settings mein jakar location ki permission allow karein.',
      ),
      AppNotification(
        id: 'disease_welcome',
        title: '⚠️ Punjab Mein Wheat Rust Alert',
        body: 'Punjab ke kuch ilakon mein Wheat Rust report hui hai.',
        type: 'disease',
        icon: '⚠️',
        time: DateTime.now().subtract(const Duration(hours: 3)),
        actionRoute: '/scan',
        priority: 'urgent',
        actionText: 'Apni gehu ki fasal scan karein aur peeley dhabbe check karein.',
      ),
      AppNotification(
        id: 'pmkisan_welcome',
        title: '🏛️ PM-KISAN eKYC Zaroori',
        body: 'Agli kist ke liye eKYC zaroori hai. pmkisan.gov.in par check karo.',
        type: 'scheme',
        icon: '🏛️',
        time: DateTime.now().subtract(const Duration(hours: 5)),
        actionRoute: '/chat',
        priority: 'urgent',
        actionText: 'Najdiki CSC center jayein ya mobile se eKYC poora karein.',
      ),
    ];

    await saveAll(defaults);
  }
}
