import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../utils/constants.dart';

class MarketScreen extends StatefulWidget {
  const MarketScreen({super.key});

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  // ── LOCATION ──────────────────────────────────
  double _lat = 20.2961, _lng = 85.8245;
  String _state = '';
  String _district = '';
  String _city = '';
  bool _locLoading = false;

  // ── COMMODITY ─────────────────────────────────
  String _selectedCommodity = 'Wheat';
  List<String> _commodities = [];
  List<String> _states = [];

  // ── PRICES ────────────────────────────────────
  Map<String, dynamic>? _priceData;
  bool _priceLoading = false;
  String _filterState = '';

  // ── COMPARISON ────────────────────────────────
  List<Map<String, dynamic>> _compareData = [];
  bool _compareLoading = false;

  // ── HISTORY CHART ─────────────────────────────
  List<Map<String, dynamic>> _history = [];
  bool _histLoading = false;
  bool _showHigh = true;
  bool _showLow = true;

  // ── NEARBY MANDIS ─────────────────────────────
  List<Map<String, dynamic>> _nearbyMandis = [];
  bool _nearbyLoading = false;

  // ── SEARCH ────────────────────────────────────
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _tabCtrl.addListener(() {
      // Reload data when switching tabs
      if (_tabCtrl.index == 1) {
        _loadComparison();
      }
      if (_tabCtrl.index == 2) {
        _loadHistory();
      }
      if (_tabCtrl.index == 3) {
        _loadNearby();
      }
    });
    _loadMeta();
    _getLocation();
    // Auto-load all tabs immediately (no lazy loading)
    Future.delayed(const Duration(milliseconds: 500), () {
      _loadComparison();
      _loadHistory();
      _loadNearby();
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── LOAD COMMODITIES LIST ─────────────────────
  Future<void> _loadMeta() async {
    try {
      final r = await http.get(
        Uri.parse('${AppConstants.backendUrl}/mandi/commodities'),
      ).timeout(const Duration(seconds: 10));
      if (r.statusCode == 200) {
        final d = jsonDecode(r.body);
        setState(() {
          _commodities = List<String>.from(d['commodities'] ?? []);
          _states = List<String>.from(d['states'] ?? []);
        });
      }
    } catch (_) {
      setState(() {
        _commodities = [
          'Wheat',
          'Rice',
          'Maize',
          'Tomato',
          'Potato',
          'Onion',
          'Cotton',
          'Soybean',
          'Mustard',
          'Sugarcane',
          'Bajra',
          'Jowar',
          'Groundnut',
          'Chilli',
          'Garlic',
          'Banana',
          'Mango',
        ];
      });
    }
  }

  // ── GPS LOCATION ──────────────────────────────
  Future<void> _getLocation() async {
    setState(() => _locLoading = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        _useDefaultLocation();
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
      ).timeout(const Duration(seconds: 10));

      _lat = pos.latitude;
      _lng = pos.longitude;

      // Reverse geocode
      final places = await placemarkFromCoordinates(_lat, _lng);
      if (places.isNotEmpty) {
        final p = places.first;
        setState(() {
          _state = p.administrativeArea ?? 'Punjab';
          _district = p.subAdministrativeArea ?? '';
          _city = p.locality ?? '';
          _locLoading = false;
        });
      }
      // Load prices for detected location
      await _loadPrices();
    } catch (e) {
      _useDefaultLocation();
    }
  }

  void _useDefaultLocation() {
    setState(() {
      _state = 'Punjab';
      _district = 'Ludhiana';
      _city = 'Ludhiana';
      _locLoading = false;
    });
    _loadPrices();
  }

  // ── LOAD PRICES ───────────────────────────────
  Future<void> _loadPrices() async {
    setState(() => _priceLoading = true);
    try {
      final r = await http
          .post(
            Uri.parse('${AppConstants.backendUrl}/mandi/prices'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'commodity': _selectedCommodity,
              'state': _filterState.isNotEmpty ? _filterState : _state,
              'district': _district,
              'limit': 50,
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (r.statusCode == 200) {
        setState(() {
          _priceData = jsonDecode(r.body);
          _priceLoading = false;
        });
      }
    } catch (e) {
      setState(() => _priceLoading = false);
    }
  }

  // ── LOAD COMPARISON ───────────────────────────
  Future<void> _loadComparison() async {
    setState(() => _compareLoading = true);
    try {
      final r = await http
          .post(
            Uri.parse('${AppConstants.backendUrl}/mandi/compare'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'commodity': _selectedCommodity,
            }),
          )
          .timeout(const Duration(seconds: 25));

      if (r.statusCode == 200) {
        final d = jsonDecode(r.body);
        setState(() {
          _compareData = List<Map<String, dynamic>>.from(d['state_prices'] ?? []);
          _compareLoading = false;
        });
      }
    } catch (e) {
      setState(() => _compareLoading = false);
    }
  }

  // ── LOAD HISTORY ──────────────────────────────
  Future<void> _loadHistory() async {
    setState(() => _histLoading = true);
    try {
      final r = await http
          .post(
            Uri.parse('${AppConstants.backendUrl}/mandi/history'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'commodity': _selectedCommodity,
              'state': _state,
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (r.statusCode == 200) {
        final d = jsonDecode(r.body);
        setState(() {
          _history = List<Map<String, dynamic>>.from(d['history'] ?? []);
          _histLoading = false;
        });
      }
    } catch (e) {
      setState(() => _histLoading = false);
    }
  }

  // ── LOAD NEARBY ───────────────────────────────
  Future<void> _loadNearby() async {
    setState(() => _nearbyLoading = true);
    try {
      final r = await http
          .post(
            Uri.parse('${AppConstants.backendUrl}/mandi/nearby'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'lat': _lat,
              'lng': _lng,
              'commodity': _selectedCommodity,
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (r.statusCode == 200) {
        final d = jsonDecode(r.body);
        setState(() {
          _nearbyMandis = List<Map<String, dynamic>>.from(d['mandis'] ?? []);
          _nearbyLoading = false;
        });
      }
    } catch (e) {
      setState(() => _nearbyLoading = false);
    }
  }

  Future<void> _refresh() async {
    _priceData = null;
    _compareData.clear();
    _history.clear();
    _nearbyMandis.clear();
    await _loadPrices();
    if (_tabCtrl.index == 1) await _loadComparison();
    if (_tabCtrl.index == 2) await _loadHistory();
    if (_tabCtrl.index == 3) await _loadNearby();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B5E20),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('📈 Mandi Bhav', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            if (_city.isNotEmpty || _state.isNotEmpty)
              Text(
                '📍 ${_city.isNotEmpty ? _city : _state}${_state.isNotEmpty && _city.isNotEmpty ? ", $_state" : ""}',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
            tooltip: 'Update karo',
          ),
          IconButton(
            icon: _locLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.my_location),
            onPressed: _getLocation,
            tooltip: 'Location update',
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(90),
          child: Column(
            children: [
              Container(
                height: 44,
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(left: 10),
                      child: Text('🌾', style: TextStyle(fontSize: 18)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedCommodity,
                          dropdownColor: const Color(0xFF1B5E20),
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                          icon: const Icon(Icons.expand_more, color: Colors.white),
                          items: (_commodities.isEmpty
                                  ? ['Wheat', 'Rice', 'Tomato', 'Potato', 'Onion', 'Cotton', 'Soybean', 'Mustard']
                                  : _commodities)
                              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() {
                              _selectedCommodity = v;
                              _priceData = null;
                              _compareData.clear();
                              _history.clear();
                            });
                            _loadPrices();
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TabBar(
                controller: _tabCtrl,
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white60,
                labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                tabs: const [
                  Tab(icon: Icon(Icons.store, size: 16), text: 'Prices'),
                  Tab(icon: Icon(Icons.compare, size: 16), text: 'Compare'),
                  Tab(icon: Icon(Icons.show_chart, size: 16), text: 'Chart'),
                  Tab(icon: Icon(Icons.location_on, size: 16), text: 'Nearby'),
                ],
              ),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildPricesTab(),
          _buildCompareTab(),
          _buildChartTab(),
          _buildNearbyTab(),
        ],
      ),
    );
  }

  Widget _buildPricesTab() {
    final analytics = _priceData?['analytics'];
    final records = List<Map<String, dynamic>>.from(_priceData?['records'] ?? []);
    final source = _priceData?['source'] ?? '';
    final updated = _priceData?['last_updated'] ?? '';

    final filtered = _searchQuery.isEmpty
        ? records
        : records.where((r) {
            final mandi = (r['mandi'] ?? '').toString().toLowerCase();
            final state = (r['state'] ?? '').toString().toLowerCase();
            final district = (r['district'] ?? '').toString().toLowerCase();
            final q = _searchQuery.toLowerCase();
            return mandi.contains(q) || state.contains(q) || district.contains(q);
          }).toList();

    return RefreshIndicator(
      onRefresh: _refresh,
      color: const Color(0xFF1B5E20),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            if (analytics != null)
              Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '📊 $_selectedCommodity — Live Prices',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ),
                        Text(source, style: const TextStyle(color: Colors.white54, fontSize: 9)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _statBox('🏆 Best', '₹${analytics['best_price']}', Colors.greenAccent),
                        _statBox('📊 Average', '₹${analytics['avg_price']}', Colors.white),
                        _statBox('📉 Min', '₹${analytics['min_price']}', Colors.orangeAccent),
                        if (analytics['msp'] != null && analytics['msp'] > 0)
                          _statBox('🏛️ MSP', '₹${analytics['msp']}', Colors.yellowAccent),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        analytics['recommendation'] ?? '',
                        style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
                      ),
                    ),
                    if (updated.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Updated: $updated',
                          style: const TextStyle(color: Colors.white38, fontSize: 10),
                        ),
                      ),
                  ],
                ),
              ),
            if (_states.isNotEmpty)
              Container(
                height: 36,
                margin: const EdgeInsets.only(left: 12, bottom: 8),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _filterChip('All States', _filterState.isEmpty, () {
                      setState(() => _filterState = '');
                      _loadPrices();
                    }),
                    ..._states.take(15).map(
                      (s) => _filterChip(s, _filterState == s, () {
                        setState(() => _filterState = s);
                        _loadPrices();
                      }),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Mandi, State, District search...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            if (_priceLoading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: Color(0xFF1B5E20)),
                      SizedBox(height: 12),
                      Text('Real-time prices load ho rahi hain...', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
              )
            else if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Koi data nahi mila.\nDusri commodity try karo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ...filtered.map(
                (rec) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: rec['price_trend'] == 'up'
                            ? Colors.green[50]
                            : rec['price_trend'] == 'down'
                                ? Colors.red[50]
                                : Colors.grey[100],
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          rec['price_trend'] == 'up'
                              ? Icons.trending_up
                              : rec['price_trend'] == 'down'
                                  ? Icons.trending_down
                                  : Icons.trending_flat,
                          color: rec['price_trend'] == 'up'
                              ? Colors.green
                              : rec['price_trend'] == 'down'
                                  ? Colors.red
                                  : Colors.grey,
                        ),
                      ),
                    ),
                    title: Text(
                      rec['mandi'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${rec['district']}, ${rec['state']}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        Text(
                          'Min: ₹${rec['min_price']} — Max: ₹${rec['max_price']}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${rec['modal_price']}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1B5E20)),
                        ),
                        Text('/quintal', style: TextStyle(fontSize: 10, color: Colors.grey[500])),
                        Text(rec['date'] ?? '', style: const TextStyle(fontSize: 9, color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildCompareTab() {
    if (_compareLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Color(0xFF1B5E20)),
            SizedBox(height: 12),
            Text('All India prices compare ho rahi hain...'),
          ],
        ),
      );
    }

    if (_compareData.isEmpty) {
      return Center(
        child: ElevatedButton.icon(
          onPressed: _loadComparison,
          icon: const Icon(Icons.compare_arrows),
          label: const Text('All India Compare Karo'),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20)),
        ),
      );
    }

    final maxPrice = _compareData.isNotEmpty ? (_compareData.first['avg_price'] as int) : 3000;

    return RefreshIndicator(
      onRefresh: () async {
        _compareData.clear();
        await _loadComparison();
      },
      color: const Color(0xFF1B5E20),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1B5E20),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '🇮🇳 All India $_selectedCommodity Prices\n${_compareData.length} States | Real data',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          ..._compareData.asMap().entries.map((entry) {
            final i = entry.key;
            final item = entry.value;
            final pct = (item['avg_price'] as int) / (maxPrice > 0 ? maxPrice : 1);
            final isUser = item['state'] == _state;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isUser ? Colors.green[50] : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: isUser ? Border.all(color: Colors.green, width: 1.5) : null,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('${i + 1}.', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item['state'],
                          style: TextStyle(
                            fontWeight: isUser ? FontWeight.bold : FontWeight.normal,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (isUser)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text('Aapka', style: TextStyle(color: Colors.white, fontSize: 9)),
                        ),
                      const SizedBox(width: 8),
                      Text(
                        '₹${item['avg_price']}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: i == 0 ? Colors.green[700] : const Color(0xFF1B5E20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct.clamp(0.0, 1.0),
                      backgroundColor: Colors.grey[200],
                      color: i == 0
                          ? Colors.green
                          : isUser
                              ? Colors.blue
                              : const Color(0xFF1B5E20),
                      minHeight: 6,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildChartTab() {
    if (_histLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Color(0xFF1B5E20)),
            SizedBox(height: 12),
            Text('Price history load ho rahi hai...'),
          ],
        ),
      );
    }

    if (_history.isEmpty) {
      return Center(
        child: ElevatedButton.icon(
          onPressed: _loadHistory,
          icon: const Icon(Icons.show_chart),
          label: const Text('Price Chart Load Karo'),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20)),
        ),
      );
    }

    final prices = _history.map((h) => (h['price'] as num).toDouble()).toList();
    final highs = _history.map((h) => (h['high'] as num).toDouble()).toList();
    final lows = _history.map((h) => (h['low'] as num).toDouble()).toList();

    final minY = (lows.reduce((a, b) => a < b ? a : b) - 100).clamp(0, double.infinity);
    final maxY = highs.reduce((a, b) => a > b ? a : b) + 200;

    final spots = prices.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value)).toList();
    final highSpots = highs.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value)).toList();
    final lowSpots = lows.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value)).toList();

    final currPrice = prices.last;
    final firstPrice = prices.first;
    final change = currPrice - firstPrice;
    final changePct = firstPrice > 0 ? (change / firstPrice * 100) : 0.0;

    return RefreshIndicator(
      onRefresh: () async {
        _history.clear();
        await _loadHistory();
      },
      color: const Color(0xFF1B5E20),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: change >= 0 ? [const Color(0xFF1B5E20), const Color(0xFF43A047)] : [Colors.red[900]!, Colors.red[700]!],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text('$_selectedCommodity Price Chart', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(
                    '₹${currPrice.round()}',
                    style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(change >= 0 ? Icons.arrow_upward : Icons.arrow_downward, color: Colors.white70, size: 16),
                      Text(
                        '₹${change.abs().round()} (${changePct.abs().toStringAsFixed(1)}%) ${change >= 0 ? "↑" : "↓"} last 30 din',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _miniStat('30D High', '₹${highs.reduce((a, b) => a > b ? a : b).round()}'),
                      _miniStat('30D Low', '₹${lows.reduce((a, b) => a < b ? a : b).round()}'),
                      _miniStat('Avg', '₹${(prices.reduce((a, b) => a + b) / prices.length).round()}'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _toggleBtn('High', _showHigh, Colors.orange, () => setState(() => _showHigh = !_showHigh)),
                const SizedBox(width: 8),
                _toggleBtn('Price', true, const Color(0xFF1B5E20), () {}),
                const SizedBox(width: 8),
                _toggleBtn('Low', _showLow, Colors.red, () => setState(() => _showLow = !_showLow)),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 260,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: LineChart(
                LineChartData(
                  minY: minY.toDouble(),
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: (maxY - minY) / 5,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: Colors.grey.withOpacity(0.15),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 55,
                        getTitlesWidget: (v, _) => Text(
                          '₹${v.round()}',
                          style: const TextStyle(fontSize: 9, color: Colors.grey),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: (_history.length / 5).floorToDouble().clamp(1, double.infinity),
                        getTitlesWidget: (v, _) {
                          final idx = v.toInt();
                          if (idx < 0 || idx >= _history.length) {
                            return const SizedBox.shrink();
                          }
                          return Text(
                            _history[idx]['date'] ?? '',
                            style: const TextStyle(fontSize: 8, color: Colors.grey),
                          );
                        },
                      ),
                    ),
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (spots) => spots
                          .map(
                            (s) => LineTooltipItem(
                              '₹${s.y.round()}',
                              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  lineBarsData: [
                    if (_showHigh)
                      LineChartBarData(
                        spots: highSpots,
                        isCurved: true,
                        color: Colors.orange,
                        barWidth: 1.5,
                        dotData: const FlDotData(show: false),
                        dashArray: [5, 3],
                      ),
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: const Color(0xFF1B5E20),
                      barWidth: 2.5,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: const Color(0xFF1B5E20).withOpacity(0.08),
                      ),
                    ),
                    if (_showLow)
                      LineChartBarData(
                        spots: lowSpots,
                        isCurved: true,
                        color: Colors.red,
                        barWidth: 1.5,
                        dotData: const FlDotData(show: false),
                        dashArray: [5, 3],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_history.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('📋 Daily Price Data', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    const Divider(height: 1),
                    ..._history.reversed.take(10).map(
                      (h) => ListTile(
                        dense: true,
                        leading: Text(h['date'] ?? '', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        title: Text('₹${h['price']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        trailing: Text(
                          'L:₹${h['low']}  H:₹${h['high']}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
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
  }

  Widget _buildNearbyTab() {
    if (_nearbyLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Color(0xFF1B5E20)),
            SizedBox(height: 12),
            Text('Nearby mandis dhundhi ja rahi hain...'),
          ],
        ),
      );
    }

    if (_nearbyMandis.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('📍 Location permission do', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                _getLocation();
                _loadNearby();
              },
              icon: const Icon(Icons.location_on),
              label: const Text('Nearby Mandis Dhundho'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20)),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        _nearbyMandis.clear();
        await _loadNearby();
      },
      color: const Color(0xFF1B5E20),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.blue[200]!),
            ),
            child: Row(
              children: [
                const Icon(Icons.location_on, color: Colors.blue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '📍 $_city, $_district, $_state\nLat: ${_lat.toStringAsFixed(4)}, Lng: ${_lng.toStringAsFixed(4)}',
                    style: const TextStyle(fontSize: 12, color: Colors.blue),
                  ),
                ),
                TextButton(
                  onPressed: _getLocation,
                  child: const Text('Update'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '🏪 ${_nearbyMandis.length} Mandis Mili (50km range):',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),
          ..._nearbyMandis.map(
            (mandi) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.store, color: Color(0xFF1B5E20)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            mandi['name'] ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '📍 ${mandi['distance_km']} km',
                            style: TextStyle(color: Colors.green[700], fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      mandi['address'] ?? '',
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                    if (mandi['rating'] != null && mandi['rating'] > 0) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 14),
                          Text(' ${mandi['rating']}', style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final url = Uri.parse(mandi['directions_url'] ?? '');
                              if (await canLaunchUrl(url)) {
                                await launchUrl(url, mode: LaunchMode.externalApplication);
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            icon: const Icon(Icons.directions, size: 16),
                            label: const Text('Directions', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final url = Uri.parse(mandi['maps_url'] ?? '');
                              if (await canLaunchUrl(url)) {
                                await launchUrl(url, mode: LaunchMode.externalApplication);
                              }
                            },
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8)),
                            icon: const Icon(Icons.map, size: 16, color: Color(0xFF1B5E20)),
                            label: const Text('Map', style: TextStyle(fontSize: 12, color: Color(0xFF1B5E20))),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBox(String label, String value, Color color) => Column(
        children: [
          Text(value, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
        ],
      );

  Widget _miniStat(String label, String val) => Column(
        children: [
          Text(val, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
        ],
      );

  Widget _filterChip(String label, bool selected, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF1B5E20) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? const Color(0xFF1B5E20) : Colors.grey[300]!,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.black87,
              fontSize: 12,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      );

  Widget _toggleBtn(String label, bool active, Color color, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: active ? color.withOpacity(0.15) : Colors.grey[100],
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? color : Colors.grey[300]!,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: active ? color : Colors.grey, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(color: active ? color : Colors.grey, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
}
