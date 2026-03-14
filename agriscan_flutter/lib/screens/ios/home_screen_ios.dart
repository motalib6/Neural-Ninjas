import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:agriscan_flutter/theme/ios_theme.dart';

class HomeScreenIos extends StatefulWidget {
  const HomeScreenIos({super.key});
  @override
  State<HomeScreenIos> createState() => _HomeScreenIosState();
}

class _HomeScreenIosState extends State<HomeScreenIos>
    with SingleTickerProviderStateMixin {
  int _tabIndex = 0;
  late AnimationController _cardCtrl;

  final List<Map<String, dynamic>> _recentScans = [
    {
      'crop': 'Tomato',
      'disease': 'Early Blight',
      'health': 0.31,
      'date': 'Today, 09:42',
      'icon': '🍅',
      'status': 'bad',
    },
    {
      'crop': 'Rice',
      'disease': 'Healthy',
      'health': 0.82,
      'date': 'Yesterday',
      'icon': '🌾',
      'status': 'good',
    },
    {
      'crop': 'Corn',
      'disease': 'Common Rust',
      'health': 0.47,
      'date': 'Jul 22',
      'icon': '🌽',
      'status': 'warn',
    },
  ];

  @override
  void initState() {
    super.initState();
    _cardCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void dispose() {
    _cardCtrl.dispose();
    super.dispose();
  }

  Color _healthColor(String s) {
    if (s == 'good') return IosColors.systemGreen;
    if (s == 'warn') return IosColors.systemOrange;
    return IosColors.systemRed;
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoTabScaffold(
      tabBar: CupertinoTabBar(
        currentIndex: _tabIndex,
        onTap: (i) {
          HapticFeedback.selectionClick();
          setState(() => _tabIndex = i);
        },
        backgroundColor: IosColors.surface.withOpacity(0.92),
        activeColor: IosColors.primary,
        inactiveColor: IosColors.labelTertiary,
        items: const [
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.house_fill), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.camera_viewfinder), label: 'Scan'),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.chart_bar_fill), label: 'Market'),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.chat_bubble_2_fill), label: 'Advisor'),
        ],
      ),
      tabBuilder: (ctx, i) {
        switch (i) {
          case 0:
            return _buildHome(ctx);
          case 1:
            return CupertinoPageScaffold(
              navigationBar: const CupertinoNavigationBar(
                middle: Text('Scan Crop'),
              ),
              child: SafeArea(
                child: Center(
                  child: CupertinoButton.filled(
                    child: const Text('Open Camera'),
                    onPressed: () => Navigator.of(context).pushNamed('/scan_ios'),
                  ),
                ),
              ),
            );
          default:
            return CupertinoPageScaffold(
              child: Center(child: Text('Tab ')),
            );
        }
      },
    );
  }

  Widget _buildHome(BuildContext ctx) {
    return CupertinoPageScaffold(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildNavBar(),
          SliverToBoxAdapter(child: _buildWeatherBanner()),
          SliverToBoxAdapter(child: _buildScanButton()),
          SliverToBoxAdapter(child: _buildStatsRow()),
          SliverToBoxAdapter(child: _buildRecentHeader()),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (c, i) => _buildScanCell(_recentScans[i], i),
              childCount: _recentScans.length,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  Widget _buildNavBar() {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _FrostedNavDelegate(
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              color: IosColors.surface.withOpacity(0.72),
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'AgriScan AI',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: IosColors.labelPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const Icon(CupertinoIcons.bell, color: IosColors.primary),
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeatherBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A6B3A), Color(0xFF2ECC71)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: IosColors.primary.withOpacity(0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          const Text('🌤️', style: TextStyle(fontSize: 36)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('34.2°C  |  84% RH', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                SizedBox(height: 2),
                Text('High humidity → Fungal risk elevated', style: TextStyle(fontSize: 13, color: Colors.white70)),
              ],
            ),
          ),
          const Icon(CupertinoIcons.chevron_right, color: Colors.white60, size: 18),
        ],
      ),
    );
  }

  Widget _buildScanButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () {
          HapticFeedback.mediumImpact();
          Navigator.of(context).pushNamed('/scan_ios');
        },
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: IosColors.primary,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(color: IosColors.primary.withOpacity(0.35), blurRadius: 20, offset: const Offset(0, 8)),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(CupertinoIcons.camera_viewfinder, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Text('Fasal Scan Karein', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatsRow() {
    const stats = [
      {'label': 'Total Scans', 'value': '38', 'icon': '📊'},
      {'label': 'Diseases Found', 'value': '7', 'icon': '🔬'},
      {'label': 'Saved (₹)', 'value': '26K', 'icon': '💰'},
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: stats.map((s) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: IosColors.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(s['icon']!, style: const TextStyle(fontSize: 22)),
                const SizedBox(height: 4),
                Text(s['value']!, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: IosColors.labelPrimary)),
                Text(s['label']!, style: const TextStyle(fontSize: 10, color: IosColors.labelSecondary)),
              ],
            ),
          ),
        )).toList(),
      ),
    );
  }

  Widget _buildRecentHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Row(
        children: [
          const Text('Recent Scans', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: IosColors.labelPrimary)),
          const Spacer(),
          CupertinoButton(
            padding: EdgeInsets.zero,
            child: const Text('See All', style: TextStyle(color: IosColors.primary, fontSize: 15)),
            onPressed: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildScanCell(Map<String, dynamic> scan, int idx) {
    final c = _healthColor(scan['status']);
    return AnimatedBuilder(
      animation: _cardCtrl,
      builder: (_, child) => SlideTransition(
        position: Tween<Offset>(begin: const Offset(0.15, 0), end: Offset.zero)
            .animate(CurvedAnimation(
          parent: _cardCtrl,
          curve: Interval(0.1 * idx, 0.6 + 0.1 * idx, curve: Curves.easeOut),
        )),
        child: FadeTransition(
          opacity: _cardCtrl,
          child: child,
        ),
      ),
      child: _ScanCell(scan: scan, healthColor: c),
    );
  }
}

class _ScanCell extends StatelessWidget {
  final Map<String, dynamic> scan;
  final Color healthColor;
  const _ScanCell({required this.scan, required this.healthColor});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.of(context).pushNamed('/results_ios', arguments: scan);
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: IosColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Text(scan['icon'], style: const TextStyle(fontSize: 36)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(scan['crop'], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: IosColors.labelPrimary)),
                  const SizedBox(height: 2),
                  Text(scan['disease'], style: const TextStyle(fontSize: 14, color: IosColors.labelSecondary)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: (scan['health'] as double),
                    backgroundColor: IosColors.fill,
                    color: healthColor,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('\%',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: healthColor)),
                const SizedBox(height: 4),
                Text(scan['date'], style: const TextStyle(fontSize: 11, color: IosColors.labelTertiary)),
              ],
            ),
            const SizedBox(width: 4),
            const Icon(CupertinoIcons.chevron_right, size: 16, color: IosColors.labelTertiary),
          ],
        ),
      ),
    );
  }
}

class _FrostedNavDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  const _FrostedNavDelegate({required this.child});
  @override double get minExtent => 96;
  @override double get maxExtent => 96;
  @override bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) => false;
  @override Widget build(BuildContext ctx, double shrinkOffset, bool o) => child;
}
