import 'package:flutter/material.dart';
import 'dart:convert';

class DroneResultsScreen extends StatefulWidget {
  final Map analysisData;
  const DroneResultsScreen({super.key, required this.analysisData});
  @override
  State<DroneResultsScreen> createState() => _DroneResultsScreenState();
}

class _DroneResultsScreenState extends State<DroneResultsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  Widget build(BuildContext ctx) {
    final data = widget.analysisData;
    final score = data['field_health_score'] ?? 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F5),
      appBar: AppBar(
        title: const Text('🚁 Drone Analysis Report'),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.satellite), text: 'NDVI'),
            Tab(icon: Icon(Icons.bug_report), text: 'Pests'),
            Tab(icon: Icon(Icons.science), text: 'Nutrients'),
            Tab(icon: Icon(Icons.grid_on), text: 'Grid'),
          ],
        ),
      ),
      body: Column(children: [
        // ── Health score banner ──────────────────────
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: score >= 70
              ? const Color(0xFF1B5E20)
              : score >= 50
                  ? Colors.orange.shade700
                  : Colors.red.shade700,
          child: Row(children: [
            Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Field Health Score',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
                Text('$score / 100',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold)),
              ],
            )),
            // Pipeline badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('AI Pipeline ✓',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold)),
            ),
          ]),
        ),

        // ── Priority action ──────────────────────────
        if ((data['action_plan'] as List?)?.isNotEmpty == true)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.orange.shade50,
            child: Text(
              '⚡ ${data['action_plan'][0]}',
              style: TextStyle(
                  fontSize: 13,
                  color: Colors.orange.shade900,
                  fontWeight: FontWeight.w600),
            ),
          ),

        // ── Tabs ────────────────────────────────────
        Expanded(
          child: TabBarView(controller: _tabs, children: [
            _buildNdviTab(data['ndvi'] ?? {}),
            _buildPestsTab(data['pest_detection'] ?? {}),
            _buildNutrientsTab(data['nutrient_analysis'] ?? {}),
            _buildGridTab(data['grid_analysis'] ?? {}),
          ]),
        ),
      ]),
    );
  }

  // ── NDVI TAB ────────────────────────────────────────
  Widget _buildNdviTab(Map ndvi) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        // Heatmap image
        if ((ndvi['heatmap_b64'] ?? '').isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(base64Decode(ndvi['heatmap_b64']),
                height: 200, width: double.infinity, fit: BoxFit.cover),
          )
        else
          Container(
            height: 200,
            decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(12)),
            child: const Center(
                child: Text('NDVI Heatmap',
                    style: TextStyle(color: Colors.grey, fontSize: 16))),
          ),
        const SizedBox(height: 16),

        // Legend
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _legend('🟢 Healthy', Colors.green),
            const SizedBox(width: 16),
            _legend('🟡 Monitor', Colors.amber),
            const SizedBox(width: 16),
            _legend('🔴 Stressed', Colors.red),
          ],
        ),
        const SizedBox(height: 16),

        // Zone bars
        _pctBar('Healthy', (ndvi['healthy_pct'] as num?)?.toDouble() ?? 0,
            Colors.green),
        _pctBar('Monitor', (ndvi['monitor_pct'] as num?)?.toDouble() ?? 0,
            Colors.amber),
        _pctBar('Stressed', (ndvi['stressed_pct'] as num?)?.toDouble() ?? 0,
            Colors.red),
      ]),
    );
  }

  // ── PESTS TAB ───────────────────────────────────────
  Widget _buildPestsTab(Map pests) {
    final list = pests['pests_found'] as List? ?? [];
    if (list.isEmpty) {
      return const Center(
          child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle, size: 64, color: Colors.green),
          SizedBox(height: 12),
          Text('No pests detected! 🎉',
              style: TextStyle(
                  fontSize: 18,
                  color: Colors.green,
                  fontWeight: FontWeight.bold)),
          Text('Field looks pest-free from aerial view'),
        ],
      ));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final p = list[i] as Map;
        final sevColor = p['severity'] == 'HIGH' ? Colors.red : Colors.orange;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: sevColor, width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Text('🐛', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(p['pest'] ?? '',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16))),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: sevColor,
                        borderRadius: BorderRadius.circular(6)),
                    child: Text(p['severity'] ?? '',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  ),
                ]),
                const SizedBox(height: 8),
                Text('Affected: ${p['affected']}% of field'),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('💊 Treatment:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade800)),
                      Text(p['treatment'] ?? ''),
                      Text('⏰ ${p['urgency'] ?? ''}',
                          style: TextStyle(
                              color: Colors.orange.shade700,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── NUTRIENTS TAB ───────────────────────────────────
  Widget _buildNutrientsTab(Map nutrients) {
    final list = nutrients['deficiencies'] as List? ?? [];
    if (list.isEmpty) {
      return const Center(
          child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('🌿', style: TextStyle(fontSize: 64)),
          SizedBox(height: 12),
          Text('Nutrients look adequate!',
              style: TextStyle(
                  fontSize: 18,
                  color: Colors.green,
                  fontWeight: FontWeight.bold)),
        ],
      ));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final d = list[i] as Map;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Text('⚗️', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 8),
                  Text(d['nutrient'] ?? '',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                ]),
                const SizedBox(height: 8),
                Text('Affected: ${d['area_pct']}%'),
                Text('Symptom: ${d['symptom'] ?? ''}',
                    style: TextStyle(color: Colors.grey[600])),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('🌱 Fertilizer:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade800)),
                      Text(d['fertilizer'] ?? ''),
                      Text('⏰ ${d['timing'] ?? ''}',
                          style: const TextStyle(
                              color: Colors.orange,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── GRID TAB ────────────────────────────────────────
  Widget _buildGridTab(Map grid) {
    final zones = grid['zones'] as List? ?? [];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Text('9-Zone Field Analysis',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text(
            'Avg: ${grid['avg_health']}% | '
            '${grid['critical']} critical zone(s)',
            style: TextStyle(color: Colors.grey[600])),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
          ),
          itemCount: zones.length,
          itemBuilder: (_, i) {
            final z = zones[i] as Map;
            final c = z['status'] == 'Healthy'
                ? Colors.green
                : z['status'] == 'Monitor'
                    ? Colors.amber
                    : Colors.red;
            return Container(
              decoration: BoxDecoration(
                  color: c.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c, width: 2)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(z['label'] ?? '',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 10),
                      textAlign: TextAlign.center),
                  Text('${z['score']}%',
                      style: TextStyle(
                          color: c, fontWeight: FontWeight.bold, fontSize: 20)),
                  Text(z['status'] ?? '',
                      style: TextStyle(color: c, fontSize: 9)),
                ],
              ),
            );
          },
        ),
      ]),
    );
  }

  Widget _legend(String label, Color color) {
    return Row(children: [
      Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 11)),
    ]);
  }

  Widget _pctBar(String label, double pct, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label),
              Text('${pct.toStringAsFixed(1)}%'),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: pct / 100,
            color: color,
            backgroundColor: Colors.grey[200],
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }
}
