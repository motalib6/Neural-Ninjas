import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../providers/scan_provider.dart';
import '../models/scan_result.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key});
  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen>
    with SingleTickerProviderStateMixin {

  late TabController _tabCtrl;
  final FlutterTts _tts = FlutterTts();
  bool _isSpeaking = false;

  // Harvest data
  final _cropCtrl = TextEditingController();
  final _quantityCtrl = TextEditingController();
  final _wasteCtrl = TextEditingController();
  Map<String, dynamic>? _harvestResult;
  bool _harvestLoading = false;

  static const String _baseUrl = 'http://10.0.2.2:5000';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _initTTS();

    // Pre-fill crop from scan result
    final result = context.read<ScanProvider>().currentResult;
    if (result != null) {
      _cropCtrl.text = result.detectedCrop;
    }
  }

  Future<void> _initTTS() async {
    await _tts.setLanguage('hi-IN');
    await _tts.setSpeechRate(0.85);
    _tts.setCompletionHandler(
        () => setState(() => _isSpeaking = false));
  }

  Future<void> _speakTreatment() async {
    final result = context.read<ScanProvider>().currentResult;
    if (result == null) return;

    if (_isSpeaking) {
      await _tts.stop();
      setState(() => _isSpeaking = false);
      return;
    }

    setState(() => _isSpeaking = true);

    final text = '''
      ${result.disease} bimari mili hai ${result.detectedCrop} mein.
      Vishwas ${result.confidence} pratishat hai.
      Gambhirta ${result.severity} hai.
      Ilaj ke liye:
      ${result.treatmentSteps.asMap().entries.map((e) => 'Step ${e.key + 1}: ${e.value}').join('. ')}
      ${result.pesticide != null ? 'Pesticide: ${result.pesticide!['name']} use karo.' : ''}
    ''';

    await _tts.speak(text);
  }

  Future<void> _submitHarvest() async {
    if (_cropCtrl.text.isEmpty || _quantityCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Fasal aur quantity daalo!'),
            backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _harvestLoading = true);

    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/harvest'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'crop': _cropCtrl.text,
          'quantity': double.tryParse(_quantityCtrl.text) ?? 1,
          'waste_kg': double.tryParse(_wasteCtrl.text) ?? 0,
          'state': 'Punjab',
          'lat': 28.6,
          'lng': 77.2,
        }),
      ).timeout(const Duration(seconds: 20));

      if (res.statusCode == 200) {
        setState(() {
          _harvestResult = jsonDecode(res.body);
          _harvestLoading = false;
        });
        _tabCtrl.animateTo(3); // Mandi tab pe jao
      }
    } catch (e) {
      setState(() => _harvestLoading = false);
    }
  }

  @override
  void dispose() {
    _tts.stop();
    _tabCtrl.dispose();
    _cropCtrl.dispose();
    _quantityCtrl.dispose();
    _wasteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = context.watch<ScanProvider>().currentResult;
    if (result == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scan Result')),
        body: const Center(child: Text('Koi result nahi. Dobara scan karo.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Results'),
        actions: [
          IconButton(
            icon: Icon(_isSpeaking ? Icons.volume_off : Icons.volume_up),
            onPressed: _speakTreatment,
            tooltip: 'Hindi mein suno',
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.white,
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.biotech), text: 'Disease'),
            Tab(icon: Icon(Icons.science), text: 'NPK'),
            Tab(icon: Icon(Icons.healing), text: 'Treatment'),
            Tab(icon: Icon(Icons.store), text: 'Mandi'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [

          // ════ TAB 1: DISEASE RESULT ════
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [

                // Disease Card — Real Data
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: result.severity == 'critical'
                          ? [const Color(0xFFB71C1C), const Color(0xFFE53935)]
                          : result.severity == 'high'
                              ? [const Color(0xFFE65100), const Color(0xFFFF6D00)]
                              : result.severity == 'healthy'
                                  ? [const Color(0xFF1B5E20), const Color(0xFF43A047)]
                                  : [const Color(0xFF37474F), const Color(0xFF607D8B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Detected Disease',
                          style: TextStyle(
                              color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(result.disease,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),

                      // Severity Badge — Real
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          result.severityLabel,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Stats Row — REAL numbers
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _StatItem(
                            label: 'Confidence',
                            value: "${result.confidence}%",
                            // Real % from Roboflow
                          ),
                          _StatItem(
                            label: 'Health',
                            value: "${result.healthScore}/100",
                          ),
                          _StatItem(
                            label: 'Crop',
                            value: result.detectedCrop,
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Confidence Progress Bar
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "AI Confidence: ${result.confidence}%",
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 11),
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: result.confidence / 100,
                            backgroundColor: Colors.white30,
                            color: result.confidence > 70
                                ? Colors.greenAccent
                                : Colors.orangeAccent,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Weather Card — Real temp (no null)
                if (result.weather != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('🌤️ Weather',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Color(0xFF1565C0))),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceEvenly,
                            children: [
                              _WeatherItem(
                                  '🌡️',
                                  'Temp',
                                  // REAL temp — no null
                                  "${result.weather!['temperature']}°C"),
                              _WeatherItem(
                                  '💧',
                                  'Humidity',
                                  "${result.weather!['humidity']}%"),
                              _WeatherItem(
                                  '💨',
                                  'Wind',
                                  "${result.weather!['wind_speed']} km/h"),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: (result.weather!['spray_recommended']
                                          as bool)
                                      ? Colors.green[50]
                                      : Colors.orange[50],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              result.weather!['spray_advice'] as String,
                              style: TextStyle(
                                color: (result.weather!['spray_recommended']
                                            as bool)
                                        ? Colors.green[800]
                                        : Colors.orange[800],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 12),

                // Voice Button
                ElevatedButton.icon(
                  onPressed: _speakTreatment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isSpeaking
                        ? Colors.red
                        : const Color(0xFF1B5E20),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: Icon(_isSpeaking ? Icons.stop : Icons.volume_up),
                  label: Text(_isSpeaking
                      ? '⏹️ Rokna'
                      : '🔊 Hindi Mein Suno'),
                ),

                const SizedBox(height: 8),

                // Description
                if (result.description.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('📋 Kya Hua?',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15)),
                          const SizedBox(height: 8),
                          Text(result.description),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // ════ TAB 2: NPK ANALYSIS ════
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('🧪 NPK Analysis',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),

                if (result.npk != null) ...[
                  _NpkBar('Nitrogen (N)',
                      (result.npk!['nitrogen'] as num).toDouble(),
                      result.npk!['n_status'] as String,
                      Colors.blue),
                  const SizedBox(height: 12),
                  _NpkBar('Phosphorus (P)',
                      (result.npk!['phosphorus'] as num).toDouble(),
                      result.npk!['p_status'] as String,
                      Colors.orange),
                  const SizedBox(height: 12),
                  _NpkBar('Potassium (K)',
                      (result.npk!['potassium'] as num).toDouble(),
                      result.npk!['k_status'] as String,
                      Colors.green),
                  const SizedBox(height: 16),
                  Card(
                    color: Colors.blue[50],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('💊 NPK Recommendation:',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text(
                            result.npk!['recommendation'] as String,
                            style: const TextStyle(fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // Soil Info
                const SizedBox(height: 16),
                if (result.soilInfo != null) ...[
                  const Text('🌱 Mitti Ki Jaankari:',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Card(
                    color: Colors.brown[50],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              "Mitti ka prakar: ${result.soilInfo!['type']}"),
                          Text("pH: ${result.soilInfo!['pH']}"),
                          Text(
                              "Best fasalein: ${(result.soilInfo!['best_crops'] as List).join(', ')}"),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // ════ TAB 3: TREATMENT TO-DO LIST ════
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Treatment To-Do List
                const Text('💊 Ilaj Ki To-Do List:',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold,
                        color: Color(0xFF1B5E20))),
                const SizedBox(height: 12),

                ...result.treatmentSteps.asMap().entries.map((e) =>
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: Colors.green[200]!, width: 1.5),
                      boxShadow: const [
                        BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 2))
                      ],
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFF1B5E20),
                        radius: 18,
                        child: Text("${e.key + 1}",
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                      title: Text(e.value,
                          style: const TextStyle(fontSize: 14,
                              height: 1.4)),
                      trailing: const Icon(
                          Icons.check_circle_outline,
                          color: Colors.grey),
                    ),
                  ),
                ),

                // Pesticide Section
                if (result.pesticide != null) ...[
                  const SizedBox(height: 16),
                  const Text('🧴 Pesticide Details:',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red[200]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PesticideRow('💊 Naam:',
                            result.pesticide!['name'] ?? ''),
                        _PesticideRow('⚖️ Matra:',
                            result.pesticide!['dose'] ?? ''),
                        _PesticideRow('🔁 Kitni Baar:',
                            result.pesticide!['frequency'] ?? ''),
                        _PesticideRow('⏰ Kab:',
                            result.pesticide!['timing'] ?? ''),
                        _PesticideRow('🌿 Kaise:',
                            result.pesticide!['method'] ?? ''),
                      ],
                    ),
                  ),
                ],

                // YouTube Videos
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () async {
                    final query = Uri.encodeComponent(
                        result.youtubeQuery);
                    final uri = Uri.parse(
                        'https://www.youtube.com/results?search_query=$query');
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri,
                          mode: LaunchMode.externalApplication);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          vertical: 14)),
                  icon: const Icon(Icons.play_circle_fill),
                  label: const Text('📺 YouTube Par Treatment Video Dekho'),
                ),
              ],
            ),
          ),

          // ════ TAB 4: MANDI + HARVEST ════
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('🌾 Apni Fasal Ka Data Daalo:',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),

                // Input Form
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        TextField(
                          controller: _cropCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Fasal Ka Naam',
                            hintText: 'Jaise: Wheat, Tomato, Rice',
                            prefixIcon: Icon(Icons.grass),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _quantityCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Kitni Fasal Kati (Quintal mein)',
                            hintText: 'Jaise: 5.5',
                            prefixIcon: Icon(Icons.scale),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _wasteCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Waste Kitna Nikla (kg mein)',
                            hintText: 'Jaise: 120',
                            prefixIcon: Icon(Icons.recycling),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _harvestLoading
                              ? null
                              : _submitHarvest,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                vertical: 14),
                            minimumSize:
                                const Size(double.infinity, 50),
                          ),
                          icon: _harvestLoading
                              ? const SizedBox(
                                  width: 16, height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white))
                              : const Icon(Icons.search),
                          label: Text(_harvestLoading
                              ? 'Real mandi prices dhundh rahe hain...'
                              : '📈 Real Mandi Bhav Dekho'),
                        ),
                      ],
                    ),
                  ),
                ),

                // Harvest Results — Real API Data
                if (_harvestResult != null) ...[
                  const SizedBox(height: 16),

                  // Earnings Estimate
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1B5E20), Color(0xFF43A047)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        const Text('💰 Kamai Ka Anumaan:',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13)),
                        Text(
                          "₹${_harvestResult!['total_earnings_estimate']}",
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 36,
                              fontWeight: FontWeight.bold),
                        ),
                        Text(
                          "Modal Price: ₹${_harvestResult!['modal_price']}/quintal × "
                          "${_harvestResult!['quantity_quintal']} quintal",
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Mandi Prices Table
                  const Text('📈 Real Mandi Bhav (data.gov.in):',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15)),
                  const SizedBox(height: 8),
                  ...(_harvestResult!['mandi_prices'] as List)
                      .take(5)
                      .map((p) => Card(
                            child: ListTile(
                              leading: const Icon(Icons.store,
                                  color: Color(0xFF1B5E20)),
                              title: Text(
                                  p['market'] ?? '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                  "${p['district']} • ${p['date']}"),
                              trailing: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.center,
                                crossAxisAlignment:
                                    CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    "₹${p['modal_price']}",
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Color(0xFF1B5E20)),
                                  ),
                                  Text(
                                    "${p['min_price']}-${p['max_price']}",
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                          )),

                  // Nearby Mandis
                  const SizedBox(height: 12),
                  const Text('📍 Najdiki Mandi:',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15)),
                  const SizedBox(height: 8),
                  ...(_harvestResult!['nearby_mandis'] as List)
                      .map((m) => Card(
                            child: ListTile(
                              leading: const Icon(Icons.location_on,
                                  color: Colors.red),
                              title: Text(m['name'] ?? ''),
                              subtitle:
                                  Text("📍 ${m['distance']}"),
                              trailing: ElevatedButton(
                                onPressed: () async {
                                  final uri = Uri.parse(
                                    'https://www.google.com/maps/search/'
                                    "?api=1&query=${m['lat']},${m['lng']}",
                                  );
                                  if (await canLaunchUrl(uri)) {
                                    await launchUrl(uri,
                                        mode: LaunchMode
                                            .externalApplication);
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue, foregroundColor: Colors.white),
                                child: const Text('Map'),
                              ),
                            ),
                          )),

                  // Price History Chart
                  const SizedBox(height: 12),
                  const Text('📊 Price History (30 Din):',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 200,
                    child: LineChart(
                      LineChartData(
                        gridData: const FlGridData(show: true),
                        borderData: FlBorderData(show: false),
                        titlesData: const FlTitlesData(
                          leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 45)),
                          bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                  showTitles: false)),
                          topTitles: AxisTitles(
                              sideTitles: SideTitles(
                                  showTitles: false)),
                          rightTitles: AxisTitles(
                              sideTitles: SideTitles(
                                  showTitles: false)),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: (_harvestResult!['price_history']
                                    as List)
                                .asMap()
                                .entries
                                .map((e) => FlSpot(
                                      e.key.toDouble(),
                                      (e.value['price'] as num)
                                          .toDouble(),
                                    ))
                                .toList(),
                            isCurved: true,
                            color: const Color(0xFF1B5E20),
                            barWidth: 2.5,
                            dotData: const FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              color: const Color(0xFF1B5E20)
                                  .withOpacity(0.1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Waste Utilization
                  const SizedBox(height: 12),
                  const Text('♻️ Waste Ko Paise Mein Badlo:',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15)),
                  const SizedBox(height: 8),
                  Card(
                    color: Colors.green[50],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Waste Type: ${(_harvestResult!['waste_options'] as Map)['waste_type']}",
                            style: const TextStyle(
                                fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          ...((_harvestResult!['waste_options']
                                          as Map)['uses']
                                      as List)
                              .map((u) => Padding(
                                    padding: const EdgeInsets
                                        .symmetric(vertical: 4),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text('♻️ '),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment
                                                    .start,
                                            children: [
                                              Text(
                                                u['use'] ?? '',
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight
                                                            .bold,
                                                    fontSize: 13),
                                              ),
                                              Text(
                                                "💰 ${u['price']}",
                                                style: TextStyle(
                                                    color: Colors
                                                        .green[700],
                                                    fontSize: 12),
                                              ),
                                              Text(
                                                "📍 ${u['where']}",
                                                style: const TextStyle(
                                                    color: Colors.grey,
                                                    fontSize: 11),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  )),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── HELPER WIDGETS ────────────────────────────────
class _StatItem extends StatelessWidget {
  final String label, value;
  const _StatItem({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
        Text(label,
            style: const TextStyle(
                color: Colors.white70, fontSize: 11)),
      ]);
}

class _WeatherItem extends StatelessWidget {
  final String emoji, label, value;
  const _WeatherItem(this.emoji, this.label, this.value);
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(emoji, style: const TextStyle(fontSize: 20)),
        Text(value,
            style: const TextStyle(
                fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label,
            style: const TextStyle(
                color: Colors.grey, fontSize: 11)),
      ]);
}

class _NpkBar extends StatelessWidget {
  final String name, status;
  final double value;
  final Color color;
  const _NpkBar(this.name, this.value, this.status, this.color);
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Row(children: [
                  Text("${value.toStringAsFixed(1)} mg/kg  ",
                      style: const TextStyle(fontSize: 13)),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: status == 'Sufficient'
                          ? Colors.green[100]
                          : status == 'Deficient'
                              ? Colors.red[100]
                              : Colors.orange[100],
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(status,
                        style: TextStyle(
                            fontSize: 11,
                            color: status == 'Sufficient'
                                ? Colors.green[800]
                                : status == 'Deficient'
                                    ? Colors.red[800]
                                    : Colors.orange[800],
                            fontWeight: FontWeight.bold)),
                  ),
                ]),
              ]),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: (value / 150).clamp(0.0, 1.0),
            backgroundColor: Colors.grey[200],
            color: color,
            minHeight: 8,
          ),
        ],
      );
}

class _PesticideRow extends StatelessWidget {
  final String label, value;
  const _PesticideRow(this.label, this.value);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 100,
              child: Text(label,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
            ),
            Expanded(
                child: Text(value,
                    style: const TextStyle(fontSize: 13))),
          ],
        ),
      );
}
