import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import '../providers/scan_provider.dart';
import '../models/scan_result.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FlutterTts _tts = FlutterTts();
  bool _isSpeaking = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _setupTts();
  }

  void _setupTts() async {
    await _tts.setLanguage("hi-IN");
    await _tts.setPitch(1.0);
    _tts.setCompletionHandler(() => setState(() => _isSpeaking = false));
  }

  void _speak(String text) async {
    if (_isSpeaking) {
      await _tts.stop();
      setState(() => _isSpeaking = false);
    } else {
      setState(() => _isSpeaking = true);
      await _tts.speak(text);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scanRes = context.watch<ScanProvider>().currentResult;

    if (scanRes == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Analysis Results")),
        body: const Center(child: Text("No scan data found.")),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text("${scanRes.detectedCrop} Analysis"),
        backgroundColor: Colors.green.shade800,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.orange,
          tabs: const [
            Tab(text: "Disease", icon: Icon(Icons.bug_report)),
            Tab(text: "Stats", icon: Icon(Icons.bar_chart)),
            Tab(text: "Treatment", icon: Icon(Icons.healing)),
            Tab(text: "Mandi", icon: Icon(Icons.shopping_cart)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDiseaseTab(scanRes),
          _buildStatsTab(scanRes),
          _buildTreatmentTab(scanRes),
          _buildMandiTab(scanRes),
        ],
      ),
    );
  }

  Widget _buildDiseaseTab(ScanResult res) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderCard(res),
          const SizedBox(height: 16),
          _buildWeatherCard(res),
          const SizedBox(height: 16),
          Text("Symptoms & Description", 
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Text(res.description.isNotEmpty ? res.description : "No specific symptoms found."),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(ScanResult res) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Container(
        padding: const EdgeInsets.all(16),
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          gradient: LinearGradient(
            colors: [Colors.green.shade50, Colors.white],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          children: [
            Text(res.disease, 
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.green)),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _StatItem(label: "Confidence", value: "${res.confidence}%", color: Colors.blue),
                const SizedBox(width: 16),
                _StatItem(label: "Severity", value: res.severity.toUpperCase(), color: res.severityColor),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: res.severityColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: res.severityColor),
              ),
              child: Text(res.severityText, 
                  style: TextStyle(color: res.severityColor, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeatherCard(ScanResult res) {
    final w = res.weather;
    if (w == null) return const SizedBox();
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                 Icon(Icons.wb_sunny, color: Colors.orange),
                 SizedBox(width: 8),
                 Text("Current Field Weather", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _WeatherItem(icon: Icons.thermostat, label: "Temp", value: "${w['temperature']}°C"),
                _WeatherItem(icon: Icons.water_drop, label: "Humidity", value: "${w['humidity']}%"),
                _WeatherItem(icon: Icons.air, label: "Wind", value: "${w['wind_speed']} km/h"),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: w['spray_recommended'] == true ? Colors.green.shade50 : Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(w['spray_advice'] ?? "", 
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: w['spray_recommended'] == true ? Colors.green.shade800 : Colors.red.shade800,
                  fontWeight: FontWeight.bold
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsTab(ScanResult res) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildHealthScoreGauge(res),
          const SizedBox(height: 24),
          _buildNpkCard(res),
          const SizedBox(height: 16),
          _buildSoilAdviceCard(res),
        ],
      ),
    );
  }

  Widget _buildHealthScoreGauge(ScanResult res) {
    return Column(
      children: [
        const Text("Overall Crop Health Score", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SizedBox(
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: CircularProgressIndicator(
                  value: res.healthScore / 100,
                  strokeWidth: 15,
                  backgroundColor: Colors.grey.shade200,
                  color: res.healthScore > 70 ? Colors.green : (res.healthScore > 40 ? Colors.orange : Colors.red),
                ),
              ),
              Text("${res.healthScore.toInt()}%", 
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNpkCard(ScanResult res) {
    final npk = res.npk;
    if (npk == null) return const SizedBox();

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Soil Nutrient Estimate (NPK)", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _NpkBar(label: "N (Nitrogen)", value: (npk['nitrogen'] as num).toDouble(), color: Colors.blue, status: npk['n_status']),
            _NpkBar(label: "P (Phosphorus)", value: (npk['phosphorus'] as num).toDouble(), color: Colors.purple, status: npk['p_status']),
            _NpkBar(label: "K (Potassium)", value: (npk['potassium'] as num).toDouble(), color: Colors.orange, status: npk['k_status']),
            const SizedBox(height: 12),
            Text("💡 Advice: ${npk['recommendation']}", 
              style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.indigo)),
          ],
        ),
      ),
    );
  }

  Widget _buildSoilAdviceCard(ScanResult res) {
    final soil = res.soilInfo;
    if (soil == null) return const SizedBox();

    return Card(
      color: Colors.brown.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Your Area Soil & Location Advice", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const Divider(),
            _TextRow("Preferred Soil", soil['type'] ?? "Unknown"),
            _TextRow("Soil pH Range", soil['pH'] ?? "Unknown"),
            _TextRow("Best Crops", (soil['best_crops'] as List?)?.join(", ") ?? "Unknown"),
          ],
        ),
      ),
    );
  }

  Widget _buildTreatmentTab(ScanResult res) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Step-by-Step Treatment", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(
                icon: Icon(_isSpeaking ? Icons.stop_circle : Icons.volume_up, color: Colors.green),
                onPressed: () {
                  String fullTreatment = "Aapki fasal mein ${res.disease} hai. " + 
                                       res.treatmentSteps.join(". ") + 
                                       ". Pesticide ke liye " + (res.pesticide?['name'] ?? "") + " use karein.";
                  _speak(fullTreatment);
                },
              )
            ],
          ),
          const SizedBox(height: 8),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: res.treatmentSteps.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(radius: 12, backgroundColor: Colors.green, 
                      child: Text("${index+1}", style: const TextStyle(color: Colors.white, fontSize: 12))),
                    const SizedBox(width: 12),
                    Expanded(child: Text(res.treatmentSteps[index], style: const TextStyle(fontSize: 15))),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          if (res.pesticide != null) _buildPesticideCard(res.pesticide!),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => _launchYoutube(res.youtubeQuery),
            icon: const Icon(Icons.play_circle_fill, color: Colors.red),
            label: const Text("Watch Treatment Video (Hindi)"),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              side: const BorderSide(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPesticideCard(Map<String, dynamic> p) {
    return Card(
      color: Colors.red.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.red.shade200)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.science, color: Colors.red),
                SizedBox(width: 8),
                Text("Recommended Pesticide", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red)),
              ],
            ),
            const Divider(),
            _PesticideRow("Name", p['name'] ?? "Unknown"),
            _PesticideRow("Dose", p['dose'] ?? "N/A"),
            _PesticideRow("Frequency", p['frequency'] ?? "N/A"),
            _PesticideRow("Timing", p['timing'] ?? "N/A"),
            _PesticideRow("Method", p['method'] ?? "N/A"),
          ],
        ),
      ),
    );
  }

  Widget _buildMandiTab(ScanResult res) {
    return const _MandiView();
  }

  void _launchYoutube(String query) async {
    final url = Uri.parse("https://www.youtube.com/results?search_query=$query");
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Widget _TextRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _PesticideRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(color: Colors.black, fontSize: 14),
          children: [
            TextSpan(text: "$label: ", style: const TextStyle(fontWeight: FontWeight.bold)),
            TextSpan(text: value),
          ]
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _StatItem({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}

class _WeatherItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _WeatherItem({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 20, color: Colors.blueGrey),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }
}

class _NpkBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final String status;
  const _NpkBar({required this.label, required this.value, required this.color, required this.status});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
              Text(status, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: value / 100,
            backgroundColor: Colors.grey.shade200,
            color: color,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }
}

class _MandiView extends StatefulWidget {
  const _MandiView();

  @override
  State<_MandiView> createState() => _MandiViewState();
}

class _MandiViewState extends State<_MandiView> {
  final TextEditingController _quantityController = TextEditingController(text: "10");
  bool _isLoading = false;
  Map<String, dynamic>? _harvestResult;

  void _fetchMandiData() async {
    final provider = context.read<ScanProvider>();
    final crop = provider.currentResult?.detectedCrop ?? "Wheat";

    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse("http://localhost:5000/harvest"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "crop": crop,
          "quantity": double.parse(_quantityController.text),
          "state": "Punjab",
          "waste_kg": 50,
        }),
      );

      if (response.statusCode == 200) {
        setState(() => _harvestResult = jsonDecode(response.body));
      }
    } catch (e) {
      debugPrint("Harvest error: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_harvestResult == null && !_isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.inventory_2, size: 60, color: Colors.green),
              const SizedBox(height: 16),
              const Text("Calculate Your Harvest Earnings", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const Text("Mandi prices aur waste utilization dekhne ke liye quantity daalein.", textAlign: TextAlign.center),
              const SizedBox(height: 24),
              TextField(
                controller: _quantityController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "Harvested Quantity (Quintal)",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.scale),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _fetchMandiData,
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                child: const Text("Get Mandi Prices & Earnings"),
              ),
            ],
          ),
        ),
      );
    }

    if (_isLoading) return const Center(child: CircularProgressIndicator());

    final data = _harvestResult!;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildEarningCard(data),
          const SizedBox(height: 16),
          const Text("Live Mandi Prices", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _buildMandiList(data['mandi_prices'] ?? []),
          const SizedBox(height: 20),
          const Text("30 Days Price Trend", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _buildPriceChart(data['price_history'] ?? []),
          const SizedBox(height: 20),
          const Text("Waste Product Utilization", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          _buildWasteCard(data['waste_options'] ?? {}),
        ],
      ),
    );
  }

  Widget _buildEarningCard(Map<String, dynamic> data) {
    return Card(
      color: Colors.green.shade800,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text("Estimated Earnings", style: TextStyle(color: Colors.white70, fontSize: 16)),
            Text("₹${data['total_earnings_estimate']}", 
              style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
            const Divider(color: Colors.white24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Rate: ₹${data['modal_price']}/Q", style: const TextStyle(color: Colors.white)),
                Text("Qty: ${data['quantity_quintal']} Quintal", style: const TextStyle(color: Colors.white)),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildMandiList(List prices) {
    return Column(
      children: prices.map((m) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: const Icon(Icons.location_on, color: Colors.red),
          title: Text(m['market'] ?? "Unknown Market"),
          subtitle: Text("District: ${m['district'] ?? "Unknown"}"),
          trailing: Text("₹${m['modal_price']}", 
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 16)),
        ),
      )).toList(),
    );
  }

  Widget _buildPriceChart(List history) {
    if (history.isEmpty) return const SizedBox(height: 200, child: Center(child: Text("No history data")));
    
    List<FlSpot> spots = [];
    for (int i = 0; i < history.length; i++) {
        spots.add(FlSpot(i.toDouble(), (history[i]['price'] as num).toDouble()));
    }

    return Container(
      height: 200,
      padding: const EdgeInsets.only(right: 16, top: 16),
      child: LineChart(
        LineChartData(
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: true, border: Border.all(color: Colors.grey.shade300)),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: Colors.green,
              barWidth: 3,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: true, color: Colors.green.withOpacity(0.1)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWasteCard(Map<String, dynamic> waste) {
    final uses = waste['uses'] as List?;
    if (uses == null) return const SizedBox();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Waste Type: ${waste['waste_type'] ?? "Unknown"}", style: const TextStyle(fontWeight: FontWeight.bold)),
            const Divider(),
            ...uses.map((u) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.recycling, size: 16, color: Colors.brown),
                  const SizedBox(width: 8),
                  Expanded(child: Text("${u['use']} (Rate: ${u['price']})")),
                ],
              ),
            )).toList()
          ],
        ),
      ),
    );
  }
}
