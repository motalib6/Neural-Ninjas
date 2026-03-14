import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../services/open_meteo_service.dart';
import '../services/user_prefs.dart';

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});
  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {

  // ── STATE ─────────────────────────────────────────────
  Map<String, dynamic>? _weather;
  bool _loading = true;
  String _error = '';
  bool _isSpeaking = false;

  // ── TTS ───────────────────────────────────────────────
  final FlutterTts _tts = FlutterTts();
  String _userLang = 'hi';

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    // User language lo
    _userLang = await UserPrefs.getLanguageCode();

    // TTS setup
    await _tts.setLanguage('hi-IN');
    await _tts.setSpeechRate(0.85);
    _tts.setCompletionHandler(() => setState(() => _isSpeaking = false));

    await _loadWeather();
  }

  // ── MAIN LOAD FUNCTION ────────────────────────────────
  Future<void> _loadWeather() async {
    setState(() { _loading = true; _error = ''; });

    // STEP 1: Location lo
    final loc = await OpenMeteoService.getLocation();
    final double lat = loc['lat'];
    final double lng = loc['lng'];
    final String city = loc['city'];

    // STEP 2: Open-Meteo se weather fetch karo (NO KEY!)
    final data = await OpenMeteoService.fetchWeather(lat, lng, city);

    if (data != null) {
      setState(() {
        _weather = data;
        _loading = false;
      });
    } else {
      setState(() {
        _error = 'Mausam data nahi mila. Internet check karo.';
        _loading = false;
      });
    }
  }

  // ── TTS SPEAK ─────────────────────────────────────────
  Future<void> _speakWeather() async {
    if (_weather == null) return;
    if (_isSpeaking) {
      await _tts.stop();
      setState(() => _isSpeaking = false);
      return;
    }
    setState(() => _isSpeaking = true);
    await _tts.setLanguage('hi-IN');
    await _tts.speak(_weather!['tts_text'] as String);
  }

  // ── FARMING RISK COLOR ────────────────────────────────
  Color _riskColor(String risk) {
    switch (risk) {
      case 'good': return const Color(0xFF2E7D32);
      case 'moderate': return const Color(0xFFF57F17);
      case 'bad': return const Color(0xFFC62828);
      default: return Colors.grey;
    }
  }

  Color _advisoryColor(String type) {
    switch (type) {
      case 'danger': return const Color(0xFFFFEBEE);
      case 'warning': return const Color(0xFFFFF8E1);
      case 'good': return const Color(0xFFE8F5E9);
      default: return Colors.white;
    }
  }

  Color _advisoryBorder(String type) {
    switch (type) {
      case 'danger': return const Color(0xFFC62828);
      case 'warning': return const Color(0xFFF57F17);
      case 'good': return const Color(0xFF2E7D32);
      default: return Colors.grey;
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: Text(
          _weather != null
              ? '🌤️ ${_weather!['city']}'
              : '🌤️ Mausam',
        ),
        actions: [
          // TTS Button
          IconButton(
            icon: Icon(
              _isSpeaking ? Icons.volume_off : Icons.volume_up,
              color: _isSpeaking ? Colors.yellow : Colors.white,
            ),
            onPressed: _speakWeather,
            tooltip: 'Hindi mein suno',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadWeather,
          ),
        ],
      ),

      body: _loading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFF1B5E20)),
                  SizedBox(height: 16),
                  Text('📍 Location dhundh raha hoon...'),
                  SizedBox(height: 8),
                  Text('🌐 Open-Meteo se data la raha hoon...',
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            )
          : _error.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.cloud_off, size: 72, color: Colors.grey),
                      const SizedBox(height: 16),
                      Text(_error,
                          style: const TextStyle(fontSize: 16),
                          textAlign: TextAlign.center),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: _loadWeather,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Dobara Try Karo'),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [

                      // ═══ CURRENT WEATHER CARD ═══════════════
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: _weather!['farming_risk'] == 'good'
                                ? [const Color(0xFF1565C0), const Color(0xFF42A5F5)]
                                : _weather!['farming_risk'] == 'moderate'
                                    ? [const Color(0xFFE65100), const Color(0xFFFFB300)]
                                    : [const Color(0xFF37474F), const Color(0xFF78909C)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            // City + Icon
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _weather!['city'],
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      _weather!['description'],
                                      style: const TextStyle(
                                          color: Colors.white70, fontSize: 14),
                                    ),
                                  ],
                                ),
                                Text(
                                  _weather!['icon'],
                                  style: const TextStyle(fontSize: 52),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // Temperature BIG
                            Text(
                              '${_weather!['current_temp']}°C',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 72,
                                  fontWeight: FontWeight.w100),
                            ),

                            Text(
                              'Lagta hai ${_weather!['feels_like']}°C',
                              style: const TextStyle(
                                  color: Colors.white60, fontSize: 14),
                            ),

                            const SizedBox(height: 20),

                            // Stats Row
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  _Stat('💧', 'Nami',
                                      '${_weather!['humidity']}%'),
                                  _Divider(),
                                  _Stat('💨', 'Hawa',
                                      '${_weather!['wind_speed']} km/h'),
                                  _Divider(),
                                  _Stat('☀️', 'UV Index',
                                      '${(_weather!['uv_index'] as double).toStringAsFixed(1)}'),
                                  _Divider(),
                                  _Stat('🌧️', 'Baarish',
                                      '${_weather!['rain_now']} mm'),
                                ],
                              ),
                            ),

                            const SizedBox(height: 12),

                            // Farming Risk Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _weather!['farming_risk'] == 'good'
                                    ? '🌾 Kheti ke liye ACCHA din!'
                                    : _weather!['farming_risk'] == 'moderate'
                                        ? '⚠️ Kheti ke liye THODA SAVDHAN'
                                        : '🚫 Kheti ke liye ACHA NAHI aaj',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ═══ TTS BUTTON ═══════════════════════════
                      ElevatedButton.icon(
                        onPressed: _speakWeather,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isSpeaking
                              ? Colors.red
                              : const Color(0xFF1B5E20),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: Icon(
                            _isSpeaking ? Icons.stop : Icons.volume_up,
                            size: 22,
                            color: Colors.white),
                        label: Text(
                          _isSpeaking
                              ? '⏹️ Rokna'
                              : '🔊 Hindi Mein Suno',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ═══ 7-DAY FORECAST ════════════════════════
                      const Text(
                        '📅 7 Din Ka Anumaaan:',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 17),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 160,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: (_weather!['forecast_7day'] as List).length,
                          itemBuilder: (ctx, i) {
                            final f = (_weather!['forecast_7day'] as List)[i];
                            final risk = f['farming_risk'] as String;
                            final isToday = i == 0;

                            return Container(
                              width: 110,
                              margin: const EdgeInsets.only(right: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isToday
                                    ? const Color(0xFF1B5E20)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _riskColor(risk).withOpacity(0.4),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                      color: Colors.black12,
                                      blurRadius: 6,
                                      offset: const Offset(0, 3)),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    isToday ? 'Aaj' : f['date'],
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isToday
                                            ? Colors.white
                                            : Colors.grey[600]),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(f['icon'],
                                      style: const TextStyle(fontSize: 28)),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${f['temp_max']}°',
                                    style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: isToday
                                            ? Colors.white
                                            : Colors.black87),
                                  ),
                                  Text(
                                    '${f['temp_min']}°',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: isToday
                                            ? Colors.white70
                                            : Colors.grey),
                                  ),
                                  const SizedBox(height: 4),
                                  // Rain probability
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: (f['rain_prob'] as int) > 50
                                          ? Colors.blue.withOpacity(0.2)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '🌧️ ${f['rain_prob']}%',
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: isToday
                                              ? Colors.white70
                                              : Colors.blue[700]),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ═══ FARMING ADVISORY ══════════════════════
                      const Text(
                        '🌾 Kheti Ki Salah:',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 17),
                      ),
                      const SizedBox(height: 10),
                      ...(_weather!['farming_advisory'] as List)
                          .map((tip) {
                        final t = tip as Map<String, dynamic>;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _advisoryColor(t['type']),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _advisoryBorder(t['type']),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(t['icon'],
                                  style: const TextStyle(fontSize: 24)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  t['tip'],
                                  style: const TextStyle(
                                      fontSize: 14, height: 1.4),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),

                      const SizedBox(height: 16),

                      // ═══ EXTRA DETAILS CARD ════════════════════
                      Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('📊 Aur Jaankari:',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15)),
                              const SizedBox(height: 12),
                              _DetailRow('🌡️ Aaj Maximum:',
                                  '${(_weather!['forecast_7day'] as List)[0]['temp_max']}°C'),
                              _DetailRow('🌡️ Aaj Minimum:',
                                  '${(_weather!['forecast_7day'] as List)[0]['temp_min']}°C'),
                              _DetailRow('🌧️ Baarish Sambhavna:',
                                  '${(_weather!['forecast_7day'] as List)[0]['rain_prob']}%'),
                              _DetailRow('💧 Baarish Aaj:',
                                  '${(_weather!['forecast_7day'] as List)[0]['rain_mm']} mm'),
                              _DetailRow('💨 Tez Hawa Aaj:',
                                  '${(_weather!['forecast_7day'] as List)[0]['wind_max']} km/h'),
                              _DetailRow('☀️ UV Index Max:',
                                  '${(_weather!['forecast_7day'] as List)[0]['uv_max'].toStringAsFixed(1)}'),
                              const SizedBox(height: 8),
                              const Text(
                                '📡 Source: Open-Meteo (Free API) — No Key Required',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }
}

// Helper Widgets
class _Stat extends StatelessWidget {
  final String emoji, label, value;
  const _Stat(this.emoji, this.label, this.value);
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(emoji, style: const TextStyle(fontSize: 18)),
        const SizedBox(height: 2),
        Text(label,
            style:
                const TextStyle(color: Colors.white60, fontSize: 10)),
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold)),
      ]);
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 1, height: 40,
        color: Colors.white30,
      );
}

class _DetailRow extends StatelessWidget {
  final String label, value;
  const _DetailRow(this.label, this.value);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13)),
            Text(value,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      );
}
