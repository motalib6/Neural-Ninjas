import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../providers/scan_provider.dart';
import '../models/scan_result.dart';
import '../utils/constants.dart';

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

  String get _baseUrl => AppConstants.backendUrl;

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
    // ── CONSUMER se result lo ──────────────────
    return Consumer<ScanProvider>(
      builder: (context, scanProvider, _) {
        
        // Loading state
        if (scanProvider.loading) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Scan Result'),
              backgroundColor: const Color(0xFF1B5E20),
            ),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(
                      color: Color(0xFF1B5E20)),
                  const SizedBox(height: 20),
                  Text(
                    scanProvider.status.isNotEmpty
                        ? scanProvider.status
                        : 'AI scan kar raha hai...',
                    style: const TextStyle(
                        fontSize: 16,
                        color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        // Error state
        if (scanProvider.error.isNotEmpty) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Scan Result'),
              backgroundColor: const Color(0xFF1B5E20),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline,
                        color: Colors.red, size: 64),
                    const SizedBox(height: 16),
                    const Text(
                      'Scan fail ho gayi',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red[200]!),
                      ),
                      child: Text(
                        scanProvider.error,
                        style: const TextStyle(
                            fontSize: 14, height: 1.5),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1B5E20),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 32, vertical: 14),
                      ),
                      icon: const Icon(Icons.camera_alt),
                      label: const Text(
                          'Dobara Scan Karo',
                          style: TextStyle(fontSize: 16)),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Backend URL: ${AppConstants.backendUrl}',
                      style: const TextStyle(
                          fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // No result state
        final result = scanProvider.currentResult;
        if (result == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Scan Result'),
              backgroundColor: const Color(0xFF1B5E20),
            ),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.agriculture,
                      size: 80, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'Pehle image scan karo!',
                    style: TextStyle(
                        fontSize: 18, color: Colors.grey),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 14),
                    ),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text(
                      'Scan Karo',
                      style: TextStyle(fontSize: 16)),
                  ),
                ],
              ),
            ),
          );
        }

        // ✅ RESULT AVAILABLE — Show it!
        return _buildResultUI(result);
      },
    );
  }

  // ✅ NEW UI Wrapper
  Widget _buildResultUI(ScanResult result) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Results'),
        backgroundColor: const Color(0xFF1B5E20),
        actions: [
          IconButton(
            icon: Icon(_isSpeaking
                ? Icons.volume_off : Icons.volume_up),
            onPressed: _speakTreatment,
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
          _buildDiseaseTab(result),
          _buildNpkTab(result),
          _buildTreatmentTab(result),
          _buildMandiTab(),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════
  // TAB 1: DISEASE
  // ════════════════════════════════════════════════════════
  Widget _buildDiseaseTab(ScanResult result) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Disease Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: result.gradientColors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: result.severityColor.withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Detected Disease',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 4),
                Text(result.disease,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),

                // Severity Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    result.severityLabel,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),

                const SizedBox(height: 16),

                // Stats Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _StatItem(label: 'Confidence', value: "${result.confidence}%"),
                    _StatItem(label: 'Health', value: "${result.healthScore}/100"),
                    _StatItem(label: 'Crop', value: result.detectedCrop),
                  ],
                ),

                const SizedBox(height: 12),

                // Progress Bar
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "AI Confidence: ${result.confidence}%",
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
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

          // Weather Card
          if (result.weather != null)
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('🌤️ Weather Conditions',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFF1565C0))),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _WeatherItem('🌡️', 'Temp', "${result.weather!['temperature']}°C"),
                        _WeatherItem('💧', 'Humidity', "${result.weather!['humidity']}%"),
                        _WeatherItem('💨', 'Wind', "${result.weather!['wind_speed']} km/h"),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (result.weather!['spray_recommended'] as bool)
                            ? Colors.green[50]
                            : Colors.orange[50],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        result.weather!['spray_advice'] as String,
                        style: TextStyle(
                          color: (result.weather!['spray_recommended'] as bool)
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
              backgroundColor: _isSpeaking ? Colors.red : const Color(0xFF1B5E20),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: Icon(_isSpeaking ? Icons.stop : Icons.volume_up),
            label: Text(_isSpeaking ? '⏹️ Rokna' : '🔊 Hindi Mein Suno'),
          ),

          const SizedBox(height: 12),

          // Description Card
          if (result.description.isNotEmpty)
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('📋 Diagnosis Summary',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    Text(
                      result.description,
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════
  // TAB 2: NPK
  // ════════════════════════════════════════════════════════
  Widget _buildNpkTab(ScanResult result) {
    if (result.npk == null) {
      return const Center(child: Text("NPK data process ho raha hai..."));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('🧪 Soil Nutrient Analysis',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          
          _NpkBar('Nitrogen (N)', (result.npk!['nitrogen'] as num).toDouble(),
              result.npk!['n_status'] as String, Colors.blue),
          const SizedBox(height: 12),
          _NpkBar('Phosphorus (P)', (result.npk!['phosphorus'] as num).toDouble(),
              result.npk!['p_status'] as String, Colors.orange),
          const SizedBox(height: 12),
          _NpkBar('Potassium (K)', (result.npk!['potassium'] as num).toDouble(),
              result.npk!['k_status'] as String, Colors.green),
          
          const SizedBox(height: 20),
          
          Card(
            color: Colors.blue[50],
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.lightbulb, color: Colors.blue),
                      SizedBox(width: 8),
                      Text('Fertilizer Recommendation:',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    result.npk!['recommendation'] as String,
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                ],
              ),
            ),
          ),

          if (result.soilInfo != null) ...[
            const SizedBox(height: 20),
            const Text('🌱 Soil Information',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Card(
              color: Colors.brown[50],
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _SoilDetailRow('Mitti Ka Prakar', result.soilInfo!['type']),
                    _SoilDetailRow('pH Level', result.soilInfo!['pH'].toString()),
                    _SoilDetailRow('Best Crops', (result.soilInfo!['best_crops'] as List).join(', ')),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _SoilDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.brown, fontWeight: FontWeight.w500)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════
  // TAB 3: TREATMENT
  // ════════════════════════════════════════════════════════
  Widget _buildTreatmentTab(ScanResult result) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('💊 Treatment Action Plan',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B5E20))),
          const SizedBox(height: 12),

          ...result.treatmentSteps.asMap().entries.map((e) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green[100]!, width: 1),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2))
                  ],
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFF1B5E20),
                    radius: 14,
                    child: Text("${e.key + 1}",
                        style: const TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                  title: Text(e.value,
                      style: const TextStyle(fontSize: 14, height: 1.4)),
                ),
              )),

          if (result.pesticide != null) ...[
            const SizedBox(height: 20),
            const Text('🧴 Recommended Pesticide',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red[100]!),
              ),
              child: Column(
                children: [
                  _PesticideRow('Naam', result.pesticide!['name'] ?? 'N/A'),
                  _PesticideRow('Dose', result.pesticide!['dose'] ?? 'N/A'),
                  _PesticideRow('Frequency', result.pesticide!['frequency'] ?? 'N/A'),
                  _PesticideRow('Method', result.pesticide!['method'] ?? 'N/A'),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () async {
              final query = Uri.encodeComponent(result.youtubeQuery);
              final uri = Uri.parse('https://www.youtube.com/results?search_query=$query');
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.play_circle_fill),
            label: const Text('Watch Treatment Guide on YouTube'),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════
  // TAB 4: MANDI
  // ════════════════════════════════════════════════════════
  Widget _buildMandiTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('🌾 Market & Harvest Analysis',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),

          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _cropCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Crop Name',
                      hintText: 'e.g. Wheat, Tomato, Rice',
                      prefixIcon: Icon(Icons.grass),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _quantityCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harvest Quantity (Quintal)',
                      prefixIcon: Icon(Icons.scale),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _harvestLoading ? null : _submitHarvest,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: _harvestLoading
                        ? const SizedBox(
                            width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.show_chart),
                    label: Text(_harvestLoading ? 'Fetching Prices...' : 'Get Mandi Prices'),
                  ),
                ],
              ),
            ),
          ),

          if (_harvestResult != null) ...[
            const SizedBox(height: 20),
            // Earnings Summary
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF2E7D32), Color(0xFF43A047)]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  const Text('Estimated Earnings', style: TextStyle(color: Colors.white70)),
                  Text("₹${_harvestResult!['total_earnings_estimate']}",
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text("Based on modal price: ₹${_harvestResult!['modal_price']}/quintal",
                      style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ],
              ),
            ),
            
            const SizedBox(height: 20),
            const Text('Nearby Mandi Prices',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ...(_harvestResult!['mandi_prices'] as List).take(3).map((p) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.store, color: Color(0xFF1B5E20)),
                    title: Text(p['market'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text("${p['district']} • ${p['date']}"),
                    trailing: Text("₹${p['modal_price']}",
                        style: const TextStyle(
                            color: Color(0xFF1B5E20), fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                )),
          ],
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
