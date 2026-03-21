import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:agriscan_flutter/services/api_service.dart';
import '../utils/constants.dart';

class MandiScreen extends StatefulWidget {
  const MandiScreen({super.key});
  @override
  State<MandiScreen> createState() => _MandiScreenState();
}

class _MandiScreenState extends State<MandiScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  String _selectedCrop = 'Wheat';
  final List<String> _crops = const [
    'Wheat',
    'Rice',
    'Maize',
    'Tomato',
    'Potato',
    'Onion',
    'Cotton',
    'Soybean',
  ];

  bool _loadingMap = false;
  bool _loadingChart = false;
  bool _loadingLocations = false;

  Map<String, dynamic> _nearby = {};
  Map<String, dynamic> _chartData = {};
  Map<String, dynamic> _locations = {};

  String? _selectedState;
  String? _selectedDistrict;
  String? _selectedBlock;

  GoogleMapController? _mapController;
  final LatLng _defaultLatLng = const LatLng(20.5937, 78.9629);

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadAll();
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _loadNearbyMandis(),
      _loadPriceHistory(),
      _loadLocations(),
    ]);
  }

  Future<void> _loadNearbyMandis() async {
    setState(() => _loadingMap = true);
    try {
      final data = await ApiService.getNearbyMandis(
        lat: _defaultLatLng.latitude,
        lon: _defaultLatLng.longitude,
        crop: _selectedCrop,
        radius: 100,
      );
      if (mounted) setState(() => _nearby = data);
    } finally {
      if (mounted) setState(() => _loadingMap = false);
    }
  }

  Future<void> _loadPriceHistory() async {
    setState(() => _loadingChart = true);
    try {
      final data = await ApiService.getPriceHistory(crop: _selectedCrop);
      if (mounted) setState(() => _chartData = data);
    } finally {
      if (mounted) setState(() => _loadingChart = false);
    }
  }

  Future<void> _loadLocations() async {
    setState(() => _loadingLocations = true);
    try {
      final data = await ApiService.getLocationHierarchy();
      if (mounted) {
        setState(() {
          _locations = data;
          if (_locations.isNotEmpty && _selectedState == null) {
            _selectedState = _locations.keys.first;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _loadingLocations = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Mandi Intelligence'),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'MAP'),
            Tab(text: 'PRICE CHART'),
            Tab(text: 'LOCATION'),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: DropdownButtonFormField<String>(
              value: _selectedCrop,
              decoration: const InputDecoration(
                labelText: 'Commodity',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.agriculture),
              ),
              items: _crops
                  .map((c) => DropdownMenuItem<String>(value: c, child: Text(c)))
                  .toList(),
              onChanged: (value) async {
                if (value == null) return;
                setState(() => _selectedCrop = value);
                await Future.wait([_loadNearbyMandis(), _loadPriceHistory()]);
              },
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                _buildMapTab(),
                _buildChartTab(),
                _buildLocationTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapTab() {
    if (_loadingMap) {
      return const Center(child: CircularProgressIndicator());
    }

    final mandis = (_nearby['mandis'] as List?) ?? [];

    final markers = mandis.map((m) {
      final name = (m['name'] ?? 'Mandi').toString();
      final lat = (m['lat'] as num?)?.toDouble() ?? 0;
      final lng = (m['lng'] as num?)?.toDouble() ?? 0;
      final modalPrice = (m['modal_price'] as num?)?.toDouble() ?? 0;
      final distance = (m['distance_km'] as num?)?.toDouble() ?? 0;
      final markerColor = (m['marker_color'] ?? 'orange').toString();

      final hue = markerColor == 'green'
          ? BitmapDescriptor.hueGreen
          : markerColor == 'red'
              ? BitmapDescriptor.hueRed
              : BitmapDescriptor.hueOrange;

      return Marker(
        markerId: MarkerId(name),
        position: LatLng(lat, lng),
        icon: BitmapDescriptor.defaultMarkerWithHue(hue),
        infoWindow: InfoWindow(
          title: name,
          snippet: '₹${modalPrice.toStringAsFixed(0)} | ${distance.toStringAsFixed(1)} km',
          onTap: () => _showMandiBottomSheet(m),
        ),
      );
    }).toSet();

    return Column(
      children: [
        Expanded(
          child: GoogleMap(
            initialCameraPosition: CameraPosition(target: _defaultLatLng, zoom: 6),
            myLocationButtonEnabled: true,
            myLocationEnabled: false,
            markers: markers,
            onMapCreated: (c) => _mapController = c,
          ),
        ),
        if ((_nearby['recommendation']?['text'] ?? '').toString().isNotEmpty)
          Container(
            width: double.infinity,
            color: Colors.green.shade50,
            padding: const EdgeInsets.all(12),
            child: Text(
              '💡 ${_nearby['recommendation']['text']}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
      ],
    );
  }

  void _showMandiBottomSheet(Map mandi) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final name = (mandi['name'] ?? '').toString();
        final price = (mandi['modal_price'] ?? 0).toString();
        final distance = (mandi['distance_km'] ?? 0).toString();
        final district = (mandi['district'] ?? '').toString();
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text('$district • ₹$price / quintal • $distance km'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.directions),
                  onPressed: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Directions handoff ready for Maps app.')),
                    );
                  },
                  label: const Text('Get Directions'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildChartTab() {
    if (_loadingChart) {
      return const Center(child: CircularProgressIndicator());
    }

    final history = (_chartData['history'] as Map?) ?? {};
    final bestMonthName = (_chartData['best_month_name'] ?? '').toString();
    final bestPrice = (_chartData['best_avg_price'] ?? 0);
    final advice = (_chartData['sell_advice'] ?? '').toString();

    final y2024 = _spotsForYear(history, '2024');
    final y2025 = _spotsForYear(history, '2025');
    final y2026 = _spotsForYear(history, '2026');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Price Trend (2024 vs 2025 vs 2026)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          SizedBox(
            height: 260,
            child: LineChart(
              LineChartData(
                minX: 1,
                maxX: 12,
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (val, meta) {
                        const labels = [
                          '',
                          'Jan',
                          'Feb',
                          'Mar',
                          'Apr',
                          'May',
                          'Jun',
                          'Jul',
                          'Aug',
                          'Sep',
                          'Oct',
                          'Nov',
                          'Dec'
                        ];
                        final idx = val.toInt();
                        return Text(idx >= 0 && idx < labels.length ? labels[idx] : '',
                            style: const TextStyle(fontSize: 9));
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: y2024,
                    color: Colors.blue,
                    barWidth: 2,
                    dotData: const FlDotData(show: false),
                  ),
                  LineChartBarData(
                    spots: y2025,
                    color: Colors.green,
                    barWidth: 2,
                    dotData: const FlDotData(show: false),
                  ),
                  LineChartBarData(
                    spots: y2026,
                    color: Colors.orange,
                    barWidth: 2,
                    dashArray: [5, 5],
                    dotData: const FlDotData(show: false),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              border: Border.all(color: Colors.green),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                const Text('📈 Best Month to Sell',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text('$bestMonthName — Avg ₹$bestPrice/quintal',
                    style: const TextStyle(
                      fontSize: 20,
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                    )),
                Text(advice, textAlign: TextAlign.center),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<FlSpot> _spotsForYear(Map history, String year) {
    final yearMap = (history[year] as Map?) ?? {};
    final spots = <FlSpot>[];
    for (int m = 1; m <= 12; m++) {
      final val = yearMap['$m'];
      if (val is num) {
        spots.add(FlSpot(m.toDouble(), val.toDouble()));
      }
    }
    return spots;
  }

  Widget _buildLocationTab() {
    if (_loadingLocations) {
      return const Center(child: CircularProgressIndicator());
    }

    final stateKeys = _locations.keys.toList()..sort();
    final districtMap = _selectedState != null
        ? ((_locations[_selectedState] as Map?) ?? {})
        : <String, dynamic>{};
    final districtKeys = districtMap.keys.toList()..sort();
    final List<String> blocks = _selectedDistrict != null
      ? ((districtMap[_selectedDistrict] as List?) ?? const [])
        .map((b) => b.toString())
        .toList()
      : const <String>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          DropdownButtonFormField<String>(
            value: _selectedState,
            decoration: const InputDecoration(labelText: 'State'),
            items: stateKeys
                .map((s) => DropdownMenuItem<String>(value: s, child: Text(s)))
                .toList(),
            onChanged: (val) {
              setState(() {
                _selectedState = val;
                _selectedDistrict = null;
                _selectedBlock = null;
              });
            },
          ),
          const SizedBox(height: 12),
          if (_selectedState != null)
            DropdownButtonFormField<String>(
              value: _selectedDistrict,
              decoration: const InputDecoration(labelText: 'District'),
              items: districtKeys
                  .map((d) => DropdownMenuItem<String>(value: d, child: Text(d)))
                  .toList(),
              onChanged: (val) {
                setState(() {
                  _selectedDistrict = val;
                  _selectedBlock = null;
                });
              },
            ),
          const SizedBox(height: 12),
          if (_selectedDistrict != null)
            DropdownButtonFormField<String>(
              value: _selectedBlock,
              decoration: const InputDecoration(labelText: 'Block'),
              items: blocks
                  .map((b) => DropdownMenuItem<String>(value: b, child: Text(b)))
                  .toList(),
              onChanged: (val) => setState(() => _selectedBlock = val),
            ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.search),
              label: const Text('Load Nearby Mandis'),
              onPressed: () async {
                await _loadNearbyMandis();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Nearby mandi data refreshed.')),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── HELPER WIDGETS ──────────────────────────────────────────

class _MandiCard extends StatelessWidget {
  final Map<String, dynamic> mandi;
  final VoidCallback onTap;
  final VoidCallback onDirections;
  const _MandiCard({
    required this.mandi,
    required this.onTap,
    required this.onDirections,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 160,
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            (mandi['name'] ?? '') as String,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            '₹${mandi['modal_price']}/qtl',
            style: const TextStyle(
                color: Color(0xFF1B5E20), fontWeight: FontWeight.bold, fontSize: 15),
          ),
          Text(
            '${mandi['distance_km']} km away',
            style: const TextStyle(color: Colors.grey, fontSize: 11),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 28,
            child: ElevatedButton(
              onPressed: onDirections,
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue, padding: EdgeInsets.zero),
              child: const Text('Directions',
                  style: TextStyle(fontSize: 11, color: Colors.white)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _StateBar extends StatelessWidget {
  final Map<String, dynamic> comparison;
  final String currentState;
  const _StateBar({required this.comparison, required this.currentState});

  @override
  Widget build(BuildContext context) {
    final price = (comparison['avg_price'] as num).toDouble();
    const maxPrice = 8000.0;
    final isMe = comparison['state'] == currentState;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        SizedBox(
          width: 90,
          child: Text(
            (comparison['state'] ?? '') as String,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isMe ? FontWeight.bold : FontWeight.normal,
              color: isMe ? const Color(0xFF1B5E20) : Colors.black87,
            ),
          ),
        ),
        Expanded(
          child: Stack(children: [
            Container(
              height: 20,
              decoration: BoxDecoration(
                  color: Colors.grey[200], borderRadius: BorderRadius.circular(4)),
            ),
            FractionallySizedBox(
              widthFactor: (price / maxPrice).clamp(0.0, 1.0),
              child: Container(
                height: 20,
                decoration: BoxDecoration(
                  color: isMe ? const Color(0xFF1B5E20) : Colors.orange,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Text(
          '₹${price.round()}',
          style: TextStyle(fontSize: 12, fontWeight: isMe ? FontWeight.bold : FontWeight.normal),
        ),
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 24, height: 3, color: color),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ]);
}
