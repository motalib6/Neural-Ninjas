import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../widgets/agri_health_gauge.dart';
import '../../widgets/agri_status_chip.dart';
import '../../widgets/agri_npk_row.dart';

/// Android M3 Results Screen
/// Farmer-optimized, Hindi labels, semantic colors, large text
class ResultsScreenM3 extends StatefulWidget {
  const ResultsScreenM3({super.key});
  @override
  State<ResultsScreenM3> createState() => _ResultsScreenM3State();
}

class _ResultsScreenM3State extends State<ResultsScreenM3>
    with SingleTickerProviderStateMixin {
  late AnimationController _anim;
  final Set<int> _doneActions = {};

  final List<Map<String, String>> _actions = [
    {'text': 'Mancozeb 75 WP dalein (2g/L pani me)', 'priority': 'uchch'},
    {'text': 'Prabhavit patte hatayen aur jalayein', 'priority': 'uchch'},
    {'text': 'Khet ka paani nikalne ka intezam karein', 'priority': 'madhyam'},
    {'text': 'Nitrogen khad dalein  25 kg/ha is hafte', 'priority': 'madhyam'},
  ];

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>? ?? {};
    final health = (args['health'] as double?) ?? 0.31;
    final crop = (args['crop'] as String?) ?? 'Tamatar';
    final disease = (args['disease'] as String?) ?? 'Early Blight';
    final icon = (args['icon'] as String?) ?? '??';
    final status = (args['status'] as String?) ?? 'bad';
    final pct = (health * 100).round();
    final scoreColor = status == 'good' ? cs.primary : status == 'warn' ? Colors.orange : cs.error;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        backgroundColor: cs.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text('Scan Parinaam'),
        actions: [
          IconButton(icon: const Icon(Icons.share_outlined), onPressed: () => HapticFeedback.lightImpact()),
          IconButton(icon: const Icon(Icons.save_outlined), onPressed: () => HapticFeedback.lightImpact()),
        ],
      ),
      body: FadeTransition(
        opacity: _anim,
        child: ListView(
          padding: const EdgeInsets.all(16),
          physics: const BouncingScrollPhysics(),
          children: [
            _buildHeroCard(crop, disease, icon, pct, health, scoreColor, status, cs),
            const SizedBox(height: 16),
            _buildDiagnosisCard(disease, cs),
            const SizedBox(height: 16),
            AgriNPKRow(nutrient: 'N', fullName: 'Nitrogen', value: 28, status: 'LOW'),
            const SizedBox(height: 8),
            AgriNPKRow(nutrient: 'P', fullName: 'Phosphorus', value: 62, status: 'OPTIMAL'),
            const SizedBox(height: 8),
            AgriNPKRow(nutrient: 'K', fullName: 'Potassium', value: 55, status: 'OPTIMAL'),
            const SizedBox(height: 16),
            _buildYieldCard(cs),
            const SizedBox(height: 16),
            _buildActionsCard(cs),
            const SizedBox(height: 24),
            SizedBox(
              height: 56,
              child: FilledButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  Navigator.of(context).pushNamed('/scan');
                },
                icon: const Icon(Icons.refresh, size: 22),
                label: const Text('Dobara Scan Karein', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pushNamed('/home'),
                icon: const Icon(Icons.home_outlined),
                label: const Text('Wapas Ghar', style: TextStyle(fontSize: 16)),
                style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCard(String crop, String disease, String icon, int pct, double health, Color sc, String status, ColorScheme cs) {
    return Card(
      elevation: 0,
      color: sc.withOpacity(0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: sc.withOpacity(0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            AgriHealthGauge(score: health * 100, size: 100),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(icon, style: const TextStyle(fontSize: 28)),
                    const SizedBox(width: 8),
                    Text(crop, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 4),
                  Text(disease, style: TextStyle(fontSize: 16, color: sc, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  AgriStatusChip(status: status),
                  const SizedBox(height: 8),
                  Text(
                    pct < 50 ? '🚨 Turant Kadam Uthayen' : pct < 75 ? '⚠️ Dhyan Rakhein' : '✅ Fasal Swasth Hai',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: sc),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosisCard(String disease, ColorScheme cs) {
    return Card(
      elevation: 0,
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.biotech, color: cs.primary, size: 20),
              const SizedBox(width: 8),
              Text('AI Diagnosis', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: cs.primary)),
            ]),
            const SizedBox(height: 12),
            _detailRow('Fasal', 'Tamatar (Tomato)', cs),
            _detailRow('Bimari', disease, cs),
            _detailRow('AI Vishwas', '74.5%', cs),
            _detailRow('Gambhirta', 'Uchch', cs),
            _detailRow('Model', 'YOLOv8 + PlantVillage', cs),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value, ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 100, child: Text(label, style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }

  Widget _buildYieldCard(ColorScheme cs) {
    return Card(
      elevation: 0,
      color: cs.errorContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.trending_down, color: cs.onErrorContainer),
              const SizedBox(width: 8),
              Text('Paidawar Anuman', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: cs.onErrorContainer)),
            ]),
            const SizedBox(height: 12),
            _yieldRow('Anumanit Paidawar', '2.1 T/Ha', cs.onErrorContainer),
            _yieldRow('Samanya Paidawar', '4.5 T/Ha', cs.onErrorContainer),
            _yieldRow('Nuksan', '-53%', cs.onErrorContainer),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(width: 140, child: Text('Aarthik Haani', style: TextStyle(fontSize: 14, color: cs.onErrorContainer.withOpacity(0.7)))),
                  Text('₹61,530', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: cs.onErrorContainer)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _yieldRow(String l, String v, Color c) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(width: 140, child: Text(l, style: TextStyle(fontSize: 14, color: c.withOpacity(0.7)))),
        Text(v, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c)),
      ]),
    );
  }

  Widget _buildActionsCard(ColorScheme cs) {
    return Card(
      elevation: 0,
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.checklist_rounded, color: cs.primary),
              const SizedBox(width: 8),
              Text('Zaroori Kadam', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: cs.primary)),
            ]),
            const SizedBox(height: 12),
            ..._actions.asMap().entries.map((e) {
              final idx = e.key;
              final a = e.value;
              final done = _doneActions.contains(idx);
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => done ? _doneActions.remove(idx) : _doneActions.add(idx));
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: done,
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            setState(() => v! ? _doneActions.add(idx) : _doneActions.remove(idx));
                          },
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a['text']!,
                              style: TextStyle(
                                fontSize: 14,
                                color: done ? cs.onSurfaceVariant : cs.onSurface,
                                decoration: done ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: a['priority'] == 'uchch' ? cs.errorContainer : cs.secondaryContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                a['priority'] == 'uchch' ? '🚨 Uchch' : '⚠️ Madhyam',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: a['priority'] == 'uchch' ? cs.onErrorContainer : cs.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
            const SizedBox(height: 12),
            ActionChip(
              onPressed: () {},
              avatar: const Icon(Icons.smart_toy_outlined),
              label: const Text('Farm Advisor se Poochho'),
            ),
          ],
        ),
      ),
    );
  }
}
