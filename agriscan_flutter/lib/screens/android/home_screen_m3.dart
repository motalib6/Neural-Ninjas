import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:badges/badges.dart' as badges;
import '../../theme/m3_theme.dart' show AgriM3Theme;
import '../../widgets/agri_health_gauge.dart';
import '../../widgets/agri_status_chip.dart';
import '../../widgets/agri_action_card.dart';

/// Home screen for Android  Material Design 3
/// Hindi labels, large touch targets, farmer-first UX
class HomeScreenM3 extends StatefulWidget {
  const HomeScreenM3({super.key});
  @override
  State<HomeScreenM3> createState() => _HomeScreenM3State();
}

class _HomeScreenM3State extends State<HomeScreenM3> with SingleTickerProviderStateMixin {
  int _navIndex = 0;
  late AnimationController _listCtrl;

  final List<Map<String, dynamic>> _scans = [
    {'crop': 'Tamatar', 'cropEn': 'Tomato', 'disease': 'Early Blight', 'health': 0.31, 'status': 'bad', 'icon': '🍅', 'date': 'Aaj, 9:42 AM'},
    {'crop': 'Chawal', 'cropEn': 'Rice', 'disease': 'Swasth', 'health': 0.82, 'status': 'good', 'icon': '🌾', 'date': 'Kal'},
    {'crop': 'Makka', 'cropEn': 'Corn', 'disease': 'Common Rust', 'health': 0.47, 'status': 'warn', 'icon': '🌽', 'date': '22 Jul'},
  ];

  @override
  void initState() {
    super.initState();
    _listCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  }

  @override
  void dispose() {
    _listCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: cs.primaryContainer,
              child: const Text('??', style: TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AgriScan AI', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text('Kisan Sahayak', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.primary)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: badges.Badge(
              badgeContent: const Text('2', style: TextStyle(color: Colors.white, fontSize: 10)),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () {},
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        physics: const BouncingScrollPhysics(),
        children: [
          _buildWeatherCard(cs),
          const SizedBox(height: 16),
          _buildScanCta(cs),
          const SizedBox(height: 24),
          _buildStatsRow(cs),
          const SizedBox(height: 24),
          Text('Aapke Recent Scan', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          ..._scans.asMap().entries.map((e) => _buildScanCard(e.value, e.key, cs)).toList(),
          const SizedBox(height: 12),
          _buildAlertCard(cs),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          setState(() => _navIndex = i);
          if (i == 1) Navigator.of(context).pushNamed('/scan');
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Ghar'),
          NavigationDestination(icon: Icon(Icons.camera_alt_outlined), selectedIcon: Icon(Icons.camera_alt), label: 'Scan'),
          NavigationDestination(icon: Icon(Icons.store_outlined), selectedIcon: Icon(Icons.store), label: 'Mandi'),
          NavigationDestination(icon: Icon(Icons.smart_toy_outlined), selectedIcon: Icon(Icons.smart_toy), label: 'Salah'),
        ],
      ),
    );
  }

  Widget _buildWeatherCard(ColorScheme cs) {
    return Card(
      elevation: 0,
      color: cs.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const Text('???', style: TextStyle(fontSize: 40)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('34.2C  |  84% Namee',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: cs.onPrimaryContainer)),
                  const SizedBox(height: 4),
                  Text('Adhik Namee Se Fungi Ka Khatra',
                      style: TextStyle(fontSize: 13, color: cs.onPrimaryContainer.withOpacity(0.7))),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: cs.onPrimaryContainer.withOpacity(0.6)),
          ],
        ),
      ),
    );
  }

  Widget _buildScanCta(ColorScheme cs) {
    return SizedBox(
      height: 64,
      child: FilledButton.icon(
        onPressed: () {
          HapticFeedback.mediumImpact();
          Navigator.of(context).pushNamed('/scan');
        },
        icon: const Icon(Icons.camera_alt, size: 26),
        label: const Text('FASAL SCAN KAREIN ??',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Widget _buildStatsRow(ColorScheme cs) {
    final stats = [
      {'label': 'Kul Scan', 'value': '38', 'icon': Icons.analytics_outlined},
      {'label': 'Bimari', 'value': '7', 'icon': Icons.bug_report_outlined},
      {'label': 'Bachaya (?)', 'value': '26K', 'icon': Icons.savings_outlined},
    ];
    return Row(
      children: stats.map((s) => Expanded(
        child: Card(
          elevation: 0,
          color: cs.surfaceContainerHighest,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                Icon(s['icon'] as IconData, color: cs.primary, size: 22),
                const SizedBox(height: 4),
                Text(s['value'] as String,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: cs.onSurface)),
                Text(s['label'] as String,
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ),
      )).toList(),
    );
  }

  Widget _buildScanCard(Map<String, dynamic> scan, int idx, ColorScheme cs) {
    final health = scan['health'] as double;
    final status = scan['status'] as String;
    return AnimatedBuilder(
      animation: _listCtrl,
      builder: (_, __) {
        final delay = idx * 0.18;
        final prog = ((_listCtrl.value - delay) / (1 - delay)).clamp(0.0, 1.0);
        return Opacity(
          opacity: Curves.easeOut.transform(prog),
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - Curves.easeOut.transform(prog))),
            child: Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 10),
              color: cs.surfaceContainerLow,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).pushNamed('/results', arguments: scan);
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Text(scan['icon'], style: const TextStyle(fontSize: 36)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(scan['crop'], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(scan['disease'], style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                            const SizedBox(height: 6),
                            AgriStatusChip(status: status, small: true),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${(health * 100).round()}%',
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700,
                                  color: status == 'good' ? cs.primary : status == 'warn' ? Colors.orange : cs.error)),
                          Text(scan['date'], style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                        ],
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAlertCard(ColorScheme cs) {
    return Card(
      elevation: 0,
      color: cs.errorContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: cs.onErrorContainer, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Savdhan! Agarle 24 Ghante',
                      style: TextStyle(fontWeight: FontWeight.w700, color: cs.onErrorContainer)),
                  Text('Barish ki sambhavana  phafund ka khatra badh sakta hai',
                      style: TextStyle(fontSize: 12, color: cs.onErrorContainer.withOpacity(0.8))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
