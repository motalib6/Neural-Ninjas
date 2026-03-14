import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/ios_theme.dart';
import '../../widgets/ios/health_gauge_ios.dart';

class ResultsScreenIos extends StatefulWidget {
  const ResultsScreenIos({super.key});
  @override
  State<ResultsScreenIos> createState() => _ResultsScreenIosState();
}

class _ResultsScreenIosState extends State<ResultsScreenIos>
    with SingleTickerProviderStateMixin {
  late AnimationController _entryCtrl;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;

  final List<Map<String, dynamic>> _actions = [
    {'done': false, 'text': 'Apply Mancozeb 75 WP fungicide (2g/L)', 'priority': 'HIGH'},
    {'done': false, 'text': 'Remove affected leaves, destroy (do not compost)', 'priority': 'HIGH'},
    {'done': false, 'text': 'Improve field drainage before next rain', 'priority': 'MED'},
    {'done': false, 'text': 'Apply nitrogen fertilizer 25 kg/ha this week', 'priority': 'MED'},
  ];

  @override
  void initState() {
    super.initState();
    _entryCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOut));
    _fadeAnim = Tween<double>(begin: 0, end: 1)
        .animate(CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOut));
    _entryCtrl.forward();
  }

  @override
  void dispose() {
    _entryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>? ?? {};
    final health = (args['health'] as double?) ?? 0.31;
    final crop = (args['crop'] as String?) ?? 'Tomato';
    final disease = (args['disease'] as String?) ?? 'Early Blight';
    final icon = (args['icon'] as String?) ?? '🍅';
    final status = (args['status'] as String?) ?? 'bad';
    final healthColor = status == 'good'
        ? IosColors.systemGreen
        : status == 'warn'
            ? IosColors.systemOrange
            : IosColors.systemRed;
    final pct = (health * 100).round();

    return CupertinoPageScaffold(
      backgroundColor: IosColors.background,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: IosColors.surface.withOpacity(0.92),
        border: const Border(bottom: BorderSide(color: IosColors.separator, width: 0.5)),
        middle: const Text('Scan Results'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          child: const Icon(CupertinoIcons.share, size: 22, color: IosColors.primary),
          onPressed: () => HapticFeedback.lightImpact(),
        ),
      ),
      child: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _buildHeroCard(crop, disease, icon, pct, healthColor, health)),
              SliverToBoxAdapter(child: _buildSegment('AI Diagnosis', [
                _buildDetailRow('Crop', crop),
                _buildDetailRow('Disease', disease),
                _buildDetailRow('Confidence', '74.5%'),
                _buildDetailRow('Severity', status == 'bad' ? 'High' : 'Moderate'),
              ])),
              SliverToBoxAdapter(child: _buildNPKSection()),
              SliverToBoxAdapter(child: _buildYieldSection()),
              SliverToBoxAdapter(child: _buildActionsSection()),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(String crop, String disease, String icon, int pct, Color hc, double health) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [hc.withOpacity(0.12), IosColors.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: hc.withOpacity(0.3)),
        boxShadow: [BoxShadow(color: hc.withOpacity(0.12), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Row(
        children: [
          HealthGaugeIos(value: health, color: hc, size: 90),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(icon, style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 8),
                  Text(crop, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: IosColors.labelPrimary)),
                ]),
                const SizedBox(height: 4),
                Text(disease, style: TextStyle(fontSize: 15, color: hc, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: hc.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: hc.withOpacity(0.4)),
                  ),
                  child: Text(
                    pct < 50 ? '🚨 Urgent Action' : pct < 75 ? '⚠️ Monitor' : '✅ Healthy',
                    style: TextStyle(fontSize: 12, color: hc, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegment(String title, List<Widget> rows) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        color: IosColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(title.toUpperCase(),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                    color: IosColors.labelSecondary, letterSpacing: 1.0)),
          ),
          const Divider(color: IosColors.separator, height: 0.5, indent: 16),
          ...rows,
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 15, color: IosColors.labelSecondary)),
          const Spacer(),
          Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: IosColors.labelPrimary)),
        ],
      ),
    );
  }

  Widget _buildNPKSection() {
    final npk = [
      {'name': 'Nitrogen (N)', 'val': 0.28, 'status': 'LOW', 'color': IosColors.systemRed},
      {'name': 'Phosphorus (P)', 'val': 0.62, 'status': 'OK', 'color': IosColors.systemGreen},
      {'name': 'Potassium (K)', 'val': 0.55, 'status': 'OK', 'color': IosColors.systemGreen},
    ];
    return _buildSegment('NPK Analysis', [
      ...npk.map((n) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(n['name'] as String,
                    style: const TextStyle(fontSize: 15, color: IosColors.labelPrimary)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: (n['color'] as Color).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(n['status'] as String,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: n['color'] as Color)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: n['val'] as double,
              color: n['color'] as Color,
              backgroundColor: IosColors.fill,
              minHeight: 5,
              borderRadius: BorderRadius.circular(3),
            ),
          ],
        ),
      )).toList(),
    ]);
  }

  Widget _buildYieldSection() {
    return _buildSegment('Yield Prediction', [
      _buildDetailRow('Predicted Yield', '2.1 T/Ha'),
      _buildDetailRow('Normal Yield', '4.5 T/Ha'),
      _buildDetailRow('Yield Loss', '53%'),
      _buildDetailRow('Financial Loss', '₹61,530'),
    ]);
  }

  Widget _buildActionsSection() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      decoration: BoxDecoration(color: IosColors.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text('RECOMMENDED ACTIONS',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                    color: IosColors.labelSecondary, letterSpacing: 1.0)),
          ),
          const Divider(color: IosColors.separator, height: 0.5, indent: 16),
          ..._actions.asMap().entries.map((entry) {
            final i = entry.key;
            final action = entry.value;
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _actions[i]['done'] = !_actions[i]['done']);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      action['done'] ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                      color: action['done'] ? IosColors.systemGreen : IosColors.labelTertiary,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            action['text'],
                            style: TextStyle(
                              fontSize: 15,
                              color: action['done'] ? IosColors.labelTertiary : IosColors.labelPrimary,
                              decoration: action['done'] ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(action['priority'],
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: action['priority'] == 'HIGH'
                                    ? IosColors.systemRed
                                    : IosColors.systemOrange,
                              )),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }
}
