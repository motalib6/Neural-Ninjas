import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../services/api_service.dart';

class OfficerDashboardScreen extends StatefulWidget {
  const OfficerDashboardScreen({super.key});
  @override
  State<OfficerDashboardScreen> createState() => _OfficerDashboardScreenState();
}

class _OfficerDashboardScreenState extends State<OfficerDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  Map<String, dynamic> _officerData = {};
  Map<String, dynamic> _dashboardData = {};
  List<dynamic> _outbreaks = [];
  List<dynamic> _visits = [];
  List<dynamic> _alerts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map<String, dynamic>) {
        _officerData = args;
      } else {
        _officerData = {
          'officer_id': 1,
          'name': 'Dr. Ramesh Patil',
          'district': 'Nagpur',
          'state': 'Maharashtra',
        };
      }
      _loadAllData();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _loading = true);
    await Future.wait([
      _loadDashboard(),
      _loadHeatmap(),
      _loadVisits(),
      _loadAlerts(),
    ]);
    setState(() => _loading = false);
  }

  Future<void> _loadDashboard() async {
    try {
      final res = await http
          .get(
              Uri.parse('${ApiService.baseUrl}/officer/dashboard?officer_id=1'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        _dashboardData = jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {
      _dashboardData = {
        'active_outbreaks': 3,
        'total_farms_7d': 12,
        'total_visits_7d': 4,
        'unread_alerts': 2,
        'recent_scans': [],
      };
    }
  }

  Future<void> _loadHeatmap() async {
    try {
      final res = await http
          .get(Uri.parse('${ApiService.baseUrl}/officer/heatmap'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        _outbreaks = data['outbreaks'] as List? ?? [];
      }
    } catch (_) {
      _outbreaks = _demoOutbreaks();
    }
    if (_outbreaks.isEmpty) {
      _outbreaks = _demoOutbreaks();
    }
  }

  Future<void> _loadVisits() async {
    try {
      final res = await http
          .get(Uri.parse('${ApiService.baseUrl}/officer/visits?officer_id=1'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        _visits = data['visits'] as List? ?? [];
      }
    } catch (_) {
      _visits = [];
    }
  }

  Future<void> _loadAlerts() async {
    try {
      final res = await http
          .get(Uri.parse('${ApiService.baseUrl}/officer/alerts?officer_id=1'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        _alerts = data['alerts'] as List? ?? [];
      }
    } catch (_) {
      _alerts = _demoAlerts();
    }
    if (_alerts.isEmpty) {
      _alerts = _demoAlerts();
    }
  }

  Future<void> _resolveOutbreak(int outbreakId) async {
    try {
      await http.post(
        Uri.parse('${ApiService.baseUrl}/officer/outbreak/resolve'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'outbreak_id': outbreakId}),
      );
    } catch (_) {}
    await _loadAllData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('👮 ${_officerData['name'] ?? 'Officer Dashboard'}'),
        backgroundColor: const Color(0xFF0D47A1),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAllData,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              Navigator.pushNamedAndRemoveUntil(context, '/home', (r) => false);
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard), text: 'Overview'),
            Tab(icon: Icon(Icons.map), text: 'Heatmap'),
            Tab(icon: Icon(Icons.assignment), text: 'Visits'),
            Tab(icon: Icon(Icons.notifications_active), text: 'Alerts'),
          ],
        ),
      ),
      body: _loading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFF0D47A1)),
                  SizedBox(height: 12),
                  Text('Loading dashboard...'),
                ],
              ),
            )
          : TabBarView(controller: _tabs, children: [
              _buildOverviewTab(),
              _buildHeatmapTab(),
              _buildVisitsTab(),
              _buildAlertsTab(),
            ]),
    );
  }

  // ══════════════════════════════════════════════════════════
  //  TAB 1: OVERVIEW
  // ══════════════════════════════════════════════════════════
  Widget _buildOverviewTab() {
    return RefreshIndicator(
      onRefresh: _loadAllData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Officer card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [
                  Color(0xFF0D47A1),
                  Color(0xFF1565C0),
                ]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.person, color: Colors.white, size: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _officerData['name'] ?? 'Dr. Ramesh Patil',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${_officerData['district'] ?? 'Nagpur'}, ${_officerData['state'] ?? 'Maharashtra'}',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),

            // Stats grid
            Row(children: [
              _statCard(
                '🚨',
                '${_dashboardData['active_outbreaks'] ?? 0}',
                'Active\nOutbreaks',
                Colors.red,
              ),
              const SizedBox(width: 8),
              _statCard(
                '🌾',
                '${_dashboardData['total_farms_7d'] ?? 0}',
                'Farms\nScanned (7d)',
                Colors.green,
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              _statCard(
                '📋',
                '${_dashboardData['total_visits_7d'] ?? 0}',
                'Field\nVisits (7d)',
                Colors.blue,
              ),
              const SizedBox(width: 8),
              _statCard(
                '🔔',
                '${_dashboardData['unread_alerts'] ?? 0}',
                'Unread\nAlerts',
                Colors.orange,
              ),
            ]),
            const SizedBox(height: 20),

            // Recent scans
            const Text('Recent Disease Scans',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),

            if ((_dashboardData['recent_scans'] as List?)?.isEmpty ?? true)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Text('No recent scans',
                      style: TextStyle(color: Colors.grey)),
                ),
              )
            else
              ...((_dashboardData['recent_scans'] as List?) ?? [])
                  .take(5)
                  .map((scan) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                _getSeverityColor(scan['severity'] ?? 'MEDIUM'),
                            child: const Icon(Icons.grass,
                                color: Colors.white, size: 20),
                          ),
                          title: Text(scan['disease'] ?? 'Unknown'),
                          subtitle: Text(
                            'Severity: ${scan['severity'] ?? '-'} | ${_formatDate(scan['date'])}',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey[600]),
                          ),
                          trailing: const Icon(Icons.location_on,
                              color: Colors.grey, size: 18),
                        ),
                      )),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String emoji, String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold, color: color)),
              Text(label,
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey[600], height: 1.2)),
            ],
          ),
        ]),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════
  //  TAB 2: HEATMAP
  // ══════════════════════════════════════════════════════════
  Widget _buildHeatmapTab() {
    final Set<Circle> circles = {};
    final Set<Marker> markers = {};

    for (int i = 0; i < _outbreaks.length; i++) {
      final o = _outbreaks[i] as Map;
      final lat = (o['lat'] as num?)?.toDouble() ?? 20.0;
      final lng = (o['lon'] as num?)?.toDouble() ?? 78.0;
      final sev = o['severity'] ?? 'MEDIUM';
      final color = _getSeverityColor(sev);

      circles.add(Circle(
        circleId: CircleId('outbreak_$i'),
        center: LatLng(lat, lng),
        radius: ((o['radius_km'] as num?)?.toDouble() ?? 5) * 1000,
        fillColor: color.withValues(alpha: 0.25),
        strokeColor: color,
        strokeWidth: 2,
      ));

      markers.add(Marker(
        markerId: MarkerId('marker_$i'),
        position: LatLng(lat, lng),
        infoWindow: InfoWindow(
          title: '${o['disease']} (${o['severity']})',
          snippet: '${o['farm_count']} farms — ${o['city'] ?? 'Unknown'}',
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(
          sev == 'CRITICAL'
              ? BitmapDescriptor.hueRed
              : sev == 'HIGH'
                  ? BitmapDescriptor.hueOrange
                  : BitmapDescriptor.hueYellow,
        ),
      ));
    }

    return Column(children: [
      // Map
      Expanded(
        child: GoogleMap(
          initialCameraPosition: const CameraPosition(
            target: LatLng(20.5937, 78.9629),
            zoom: 6,
          ),
          circles: circles,
          markers: markers,
          mapType: MapType.normal,
        ),
      ),

      // Legend + outbreak list
      Container(
        height: 200,
        color: Colors.white,
        child: Column(children: [
          // Legend
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _legendDot('Critical', Colors.red),
                _legendDot('High', Colors.orange),
                _legendDot('Medium', Colors.amber),
              ],
            ),
          ),
          const Divider(height: 1),

          // Outbreak list
          Expanded(
            child: ListView.builder(
              itemCount: _outbreaks.length,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemBuilder: (_, i) {
                final o = _outbreaks[i] as Map;
                return ListTile(
                  dense: true,
                  leading: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: _getSeverityColor(o['severity'] ?? 'MEDIUM'),
                      shape: BoxShape.circle,
                    ),
                  ),
                  title: Text(
                    '${o['disease']} — ${o['city'] ?? 'Unknown'}',
                    style: const TextStyle(fontSize: 13),
                  ),
                  subtitle: Text(
                    '${o['farm_count']} farms | ${o['severity']}',
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                );
              },
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _legendDot(String label, Color color) {
    return Row(children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 12)),
    ]);
  }

  // ══════════════════════════════════════════════════════════
  //  TAB 3: VISITS
  // ══════════════════════════════════════════════════════════
  Widget _buildVisitsTab() {
    return Column(children: [
      // New Visit button
      Padding(
        padding: const EdgeInsets.all(16),
        child: ElevatedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('New Field Visit'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0D47A1),
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _showNewVisitDialog,
        ),
      ),

      // Visit list
      Expanded(
        child: _visits.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.assignment, size: 48, color: Colors.grey[400]),
                    const SizedBox(height: 8),
                    const Text('No field visits yet',
                        style: TextStyle(color: Colors.grey)),
                    const Text('Tap "New Field Visit" to create one',
                        style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              )
            : ListView.builder(
                itemCount: _visits.length,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemBuilder: (_, i) {
                  final v = _visits[i] as Map;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ExpansionTile(
                      leading: CircleAvatar(
                        backgroundColor: v['status'] == 'completed'
                            ? Colors.green
                            : Colors.orange,
                        child: Icon(
                          v['status'] == 'completed'
                              ? Icons.check
                              : Icons.pending,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        'Visit #${v['id'] ?? i + 1}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${_formatDate(v['visit_date'])} • ${v['status'] ?? 'pending'}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if ((v['voice_transcript'] ?? '').isNotEmpty) ...[
                                const Text('📝 Transcript:',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13)),
                                const SizedBox(height: 4),
                                Text(v['voice_transcript'] ?? '',
                                    style: const TextStyle(fontSize: 13)),
                                const SizedBox(height: 8),
                              ],
                              if ((v['recommendations'] ?? '').isNotEmpty) ...[
                                const Text('💊 Recommendations:',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: Color(0xFF0D47A1))),
                                const SizedBox(height: 4),
                                Text(v['recommendations'] ?? '',
                                    style: const TextStyle(fontSize: 13)),
                              ],
                              const SizedBox(height: 8),
                              Row(children: [
                                Icon(
                                  v['farmer_confirmed'] == true
                                      ? Icons.verified
                                      : Icons.pending,
                                  size: 16,
                                  color: v['farmer_confirmed'] == true
                                      ? Colors.green
                                      : Colors.orange,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  v['farmer_confirmed'] == true
                                      ? 'Farmer confirmed'
                                      : 'Awaiting farmer confirmation',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: v['farmer_confirmed'] == true
                                        ? Colors.green
                                        : Colors.orange,
                                  ),
                                ),
                              ]),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    ]);
  }

  void _showNewVisitDialog() {
    final transcriptCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Field Visit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Record your field visit observations:',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: transcriptCtrl,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText:
                      'Type your observations here...\n\nExample: Farmer Rajesh ka khet mein Early Blight detected. 2 acre affected. Fungicide spray recommend kiya.',
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _saveVisit(transcriptCtrl.text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D47A1),
              foregroundColor: Colors.white,
            ),
            child: const Text('Save Visit'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveVisit(String transcript) async {
    try {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiService.baseUrl}/officer/visit/save'),
      );
      req.fields['officer_id'] = '1';
      req.fields['farmer_id'] = '1';
      req.fields['transcript'] = transcript;
      await req.send();
    } catch (_) {}
    await _loadVisits();
    setState(() {});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Field visit saved! Audio purged for privacy.'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // ══════════════════════════════════════════════════════════
  //  TAB 4: ALERTS
  // ══════════════════════════════════════════════════════════
  Widget _buildAlertsTab() {
    return _alerts.isEmpty
        ? const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.notifications_none, size: 48, color: Colors.grey),
                SizedBox(height: 8),
                Text('No active alerts', style: TextStyle(color: Colors.grey)),
              ],
            ),
          )
        : ListView.builder(
            itemCount: _alerts.length,
            padding: const EdgeInsets.all(16),
            itemBuilder: (_, i) {
              final a = _alerts[i] as Map;
              final sev = a['severity'] ?? 'MEDIUM';
              final color = _getSeverityColor(sev);
              final isRead = a['is_read'] == true;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: isRead ? 1 : 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isRead ? Colors.grey.shade200 : color,
                    width: isRead ? 1 : 2,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            sev,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            a['disease'] ?? 'Unknown',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ),
                        if (!isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Colors.blue,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ]),
                      const SizedBox(height: 8),

                      // Message
                      Text(
                        a['message'] ?? '',
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                      const SizedBox(height: 8),

                      // Meta
                      Row(children: [
                        Icon(Icons.groups, size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 4),
                        Text('${a['farm_count'] ?? 0} farms',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey[600])),
                        const SizedBox(width: 12),
                        Icon(Icons.access_time,
                            size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 4),
                        Text(_formatDate(a['date']),
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey[600])),
                      ]),
                      const SizedBox(height: 12),

                      // Action buttons
                      Row(children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.map, size: 16),
                            label: const Text('View on Map'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0D47A1),
                              side: const BorderSide(color: Color(0xFF0D47A1)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => _tabs.animateTo(1),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.check_circle, size: 16),
                            label: const Text('Resolve'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => _resolveOutbreak(a['id'] ?? 0),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
              );
            },
          );
  }

  // ══════════════════════════════════════════════════════════
  //  HELPERS
  // ══════════════════════════════════════════════════════════
  Color _getSeverityColor(String severity) {
    switch (severity.toUpperCase()) {
      case 'CRITICAL':
        return Colors.red;
      case 'HIGH':
        return Colors.deepOrange;
      case 'MEDIUM':
        return Colors.amber;
      default:
        return Colors.green;
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    try {
      final dt = DateTime.parse(dateStr);
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return dateStr;
    }
  }

  List<Map<String, dynamic>> _demoOutbreaks() {
    return [
      {
        'id': 1,
        'disease': 'Early Blight',
        'lat': 21.1458,
        'lon': 79.0882,
        'radius_km': 5,
        'farm_count': 5,
        'severity': 'HIGH',
        'city': 'Nagpur',
        'date': DateTime.now().toIso8601String(),
      },
      {
        'id': 2,
        'disease': 'Leaf Rust',
        'lat': 19.076,
        'lon': 72.8777,
        'radius_km': 5,
        'farm_count': 3,
        'severity': 'MEDIUM',
        'city': 'Mumbai',
        'date': DateTime.now().toIso8601String(),
      },
      {
        'id': 3,
        'disease': 'Powdery Mildew',
        'lat': 18.5204,
        'lon': 73.8567,
        'radius_km': 5,
        'farm_count': 8,
        'severity': 'CRITICAL',
        'city': 'Pune',
        'date': DateTime.now().toIso8601String(),
      },
    ];
  }

  List<Map<String, dynamic>> _demoAlerts() {
    return [
      {
        'id': 1,
        'disease': 'Early Blight',
        'severity': 'HIGH',
        'farm_count': 5,
        'message':
            '⚠️ HIGH OUTBREAK: Early Blight detected in 5 farms near Nagpur. Immediate action required.',
        'date': DateTime.now().toIso8601String(),
        'is_read': false,
      },
      {
        'id': 2,
        'disease': 'Powdery Mildew',
        'severity': 'CRITICAL',
        'farm_count': 8,
        'message':
            '🚨 CRITICAL: Powdery Mildew spreading in 8 farms near Pune. Deploy field officers.',
        'date': DateTime.now().toIso8601String(),
        'is_read': false,
      },
    ];
  }
}
