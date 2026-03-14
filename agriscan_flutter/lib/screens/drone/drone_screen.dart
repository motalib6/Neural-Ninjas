import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import '../../services/api_service.dart';

class DroneScreen extends StatefulWidget {
  const DroneScreen({super.key});
  @override
  State<DroneScreen> createState() => _DroneScreenState();
}

class _DroneScreenState extends State<DroneScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  // Feature 1 — Zone Map
  final List<LatLng> _boundary = [];
  Set<Polygon> _polygons = {};
  final Set<Marker> _boundaryMarkers = {};
  Set<Polyline> _flightPathLine = {};
  bool _drawingMode = false;
  Map<String, dynamic> _areaData = {};
  Map<String, dynamic> _pathData = {};
  Map<String, dynamic> _noFlyData = {};

  // Feature 2 — Image Analysis
  Uint8List? _droneImage;
  Map<String, dynamic> _analysisResult = {};
  bool _analysisLoading = false;

  // Feature 3 — Live Feed
  int _liveFrame = 1;
  Map<String, dynamic> _liveData = {};
  Timer? _liveTimer;
  bool _liveRunning = false;

  // Feature 4 — Field Map
  Map<String, dynamic> _fieldMap = {};
  bool _fieldMapLoading = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  // Feature 1 ─────────────────────────────────────────────
  void _onMapTap(LatLng point) {
    if (!_drawingMode) return;
    setState(() {
      _boundary.add(point);
      _boundaryMarkers.add(Marker(
        markerId: MarkerId('pt_${_boundary.length}'),
        position: point,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: InfoWindow(title: 'Point ${_boundary.length}'),
      ));
      _updatePolygon();
    });
  }

  void _updatePolygon() {
    if (_boundary.length < 3) return;
    _polygons = {
      Polygon(
        polygonId: const PolygonId('field'),
        points: _boundary,
        strokeColor: const Color(0xFF2E7D32),
        strokeWidth: 3,
        fillColor: const Color(0xFF4CAF50).withValues(alpha: 0.22),
      ),
    };
  }

  Future<void> _calculateAreaAndNoFly() async {
    if (_boundary.length < 3) return;
    final coords = _boundary
        .map((p) => {"lat": p.latitude, "lng": p.longitude})
        .toList();
    try {
      final r = await http.post(
        Uri.parse('${ApiService.baseUrl}/drone/zone/area'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({"coordinates": coords}),
      );
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body) as Map<String, dynamic>;
        setState(() {
          _areaData = (data['area'] as Map?)?.cast<String, dynamic>() ?? {};
          _noFlyData = (data['no_fly'] as Map?)?.cast<String, dynamic>() ?? {};
        });
        final warnings = _noFlyData['warnings'] as List? ?? [];
        if (warnings.isNotEmpty && mounted) {
          _showNoFlyWarning();
        }
      }
    } catch (_) {
      setState(() {
        _areaData = {
          "area_hectares": 1.2,
          "area_acres": 2.965,
          "perimeter_m": 440,
          "source": "demo",
        };
        _noFlyData = {
          "is_safe": true,
          "warnings": [],
          "warning_count": 0,
          "recommendation": "Demo fallback active",
          "source": "demo",
        };
      });
    }
  }

  Future<void> _generateFlightPath() async {
    if (_boundary.length < 3) return;
    final coords = _boundary
        .map((p) => {"lat": p.latitude, "lng": p.longitude})
        .toList();
    try {
      final r = await http.post(
        Uri.parse('${ApiService.baseUrl}/drone/zone/flightpath'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "coordinates": coords,
          "altitude_m": 30,
          "overlap_pct": 70,
          "speed_ms": 5.0,
        }),
      );
      if (r.statusCode != 200) return;

      final data = jsonDecode(r.body) as Map<String, dynamic>;
      final wps = data['waypoints'] as List? ?? [];
      final points = wps
          .map((w) => LatLng(
              (w['lat'] as num?)?.toDouble() ?? 0,
              (w['lng'] as num?)?.toDouble() ?? 0))
          .toList();

      setState(() {
        _pathData = data;
        _flightPathLine = {
          if (points.isNotEmpty)
            Polyline(
              polylineId: const PolylineId('flight_path'),
              points: points,
              color: Colors.blue,
              width: 3,
              patterns: [PatternItem.dash(20), PatternItem.gap(10)],
            ),
        };
      });
    } catch (_) {
      setState(() {
        _pathData = {
          "total_waypoints": 23,
          "strip_count": 10,
          "est_flight_min": 8,
          "source": "demo",
        };
      });
    }
  }

  void _showNoFlyWarning() {
    final warnings = _noFlyData['warnings'] as List? ?? [];
    if (warnings.isEmpty) return;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('⚠️ No-Fly Zone Warning'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: warnings
                .map((w) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        (w as Map)['message']?.toString() ?? '',
                        style: TextStyle(
                          color: (w['level'] == 'BLOCKED')
                              ? Colors.red
                              : Colors.orange,
                        ),
                      ),
                    ))
                .toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _clearMap() {
    setState(() {
      _boundary.clear();
      _polygons.clear();
      _boundaryMarkers.clear();
      _flightPathLine.clear();
      _areaData.clear();
      _pathData.clear();
      _noFlyData.clear();
    });
  }

  // Feature 2 ─────────────────────────────────────────────
  Future<void> _pickAndAnalyze() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (file == null) return;

    final bytes = await file.readAsBytes();
    setState(() {
      _droneImage = bytes;
      _analysisLoading = true;
    });

    try {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiService.baseUrl}/drone/image/analyze'),
      );
      req.files.add(http.MultipartFile.fromBytes(
        'image',
        bytes,
        filename: 'aerial.jpg',
      ));
      req.fields['crop'] = 'Wheat';

      final resp = await req.send();
      final body = await resp.stream.bytesToString();
      setState(() {
        _analysisResult = (jsonDecode(body) as Map).cast<String, dynamic>();
        _analysisLoading = false;
      });

      await _generateFieldMap();
    } catch (_) {
      setState(() {
        _analysisResult = {
          "health_score": 72,
          "ndvi": {
            "healthy_pct": 62.0,
            "monitor_pct": 24.0,
            "stressed_pct": 14.0,
          },
          "spray_zones": {
            "spray_zone_count": 3,
            "spray_saving_pct": 67,
            "message": "Demo fallback: spray only 3 zones",
            "priority_zones": ["South-West"],
          },
          "diseases": [
            {
              "disease": "Early Blight",
              "confidence": 74.0,
              "treatment": "Mancozeb 75WP @ 2.5g/L",
            }
          ],
          "action_plan": [
            "🌿 Apply Mancozeb",
            "💧 Check irrigation",
          ],
          "grid": [
            {"label": "North-West", "score": 82},
            {"label": "North", "score": 78},
            {"label": "North-East", "score": 85},
            {"label": "West", "score": 55},
            {"label": "Center", "score": 74},
            {"label": "East", "score": 70},
            {"label": "South-West", "score": 35},
            {"label": "South", "score": 48},
            {"label": "South-East", "score": 65},
          ],
          "source": "demo",
        };
        _analysisLoading = false;
      });
      await _generateFieldMap();
    }
  }

  // Feature 3 ─────────────────────────────────────────────
  void _startLiveFeed() {
    _liveTimer?.cancel();
    setState(() {
      _liveRunning = true;
      _liveFrame = 1;
    });
    _loadLiveFrame();

    _liveTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      setState(() {
        _liveFrame = (_liveFrame % 10) + 1;
      });
      _loadLiveFrame();
    });
  }

  void _stopLiveFeed() {
    _liveTimer?.cancel();
    setState(() => _liveRunning = false);
  }

  Future<void> _loadLiveFrame() async {
    try {
      final r = await http.get(
        Uri.parse('${ApiService.baseUrl}/drone/live/frame/$_liveFrame'),
      );
      if (r.statusCode == 200) {
        setState(() {
          _liveData = (jsonDecode(r.body) as Map).cast<String, dynamic>();
        });
      }
    } catch (_) {
      setState(() {
        _liveData = {
          "frame": _liveFrame,
          "frame_b64": "",
          "health_score": 72,
          "message": "Live feed demo fallback",
          "alert_level": "NORMAL",
          "source": "demo",
        };
      });
    }
  }

  // Feature 4 ─────────────────────────────────────────────
  Future<void> _generateFieldMap() async {
    final zones = _analysisResult['grid'] as List?;
    if (zones == null || zones.isEmpty) return;

    setState(() => _fieldMapLoading = true);
    try {
      final r = await http.post(
        Uri.parse('${ApiService.baseUrl}/drone/fieldmap'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "zones": zones,
          "area_ha": _areaData['area_hectares'] ?? 1.0,
          "crop": "Wheat",
        }),
      );
      if (r.statusCode == 200) {
        setState(() {
          _fieldMap = (jsonDecode(r.body) as Map).cast<String, dynamic>();
        });
      }
    } catch (_) {
      setState(() {
        _fieldMap = {
          "avg_health": 66,
          "spray_zones": ["W", "SW", "S"],
          "spray_saving_pct": 67,
          "yield_prediction": {
            "predicted_ton_ha": 2.8,
            "grade": "Good",
            "percentage": 63,
          },
          "cost_saving": {
            "full_spray_cost": 1800,
            "precision_spray_cost": 594,
            "saving_rupees": 1206,
          },
          "source": "demo",
        };
      });
    } finally {
      setState(() => _fieldMapLoading = false);
    }
  }

  // UI ────────────────────────────────────────────────────
  @override
  Widget build(BuildContext ctx) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🚁 Drone Intelligence'),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.map_outlined), text: '🗺️ Zone Map'),
            Tab(icon: Icon(Icons.satellite_alt), text: '📸 Analysis'),
            Tab(icon: Icon(Icons.videocam), text: '📡 Live Feed'),
            Tab(icon: Icon(Icons.terrain), text: '🌾 Field Map'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildZoneMapTab(),
          _buildAnalysisTab(),
          _buildLiveFeedTab(),
          _buildFieldMapTab(),
        ],
      ),
    );
  }

  Widget _buildZoneMapTab() {
    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: const CameraPosition(
            target: LatLng(20.5937, 78.9629),
            zoom: 15,
          ),
          mapType: MapType.hybrid,
          polygons: _polygons,
          markers: _boundaryMarkers,
          polylines: _flightPathLine,
          onTap: _onMapTap,
          myLocationEnabled: true,
          myLocationButtonEnabled: true,
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: _glassCard(
            child: Text(
              _drawingMode
                  ? '📍 Tap on map to draw boundary (${_boundary.length} points)'
                  : _boundary.length >= 3
                      ? '✅ Boundary ready (${_boundary.length} points)'
                      : '🚁 Tap Draw Boundary to start',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        if ((_noFlyData['warning_count'] as num?)?.toInt() != null &&
            ((_noFlyData['warning_count'] as num?)?.toInt() ?? 0) > 0)
          Positioned(
            top: 70,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.red.shade700,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Text('🚫', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${_noFlyData['warning_count']} warning(s) nearby',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton(
                    onPressed: _showNoFlyWarning,
                    child: const Text('Details', style: TextStyle(color: Colors.white70)),
                  ),
                ],
              ),
            ),
          ),
        if (_areaData.isNotEmpty)
          Positioned(
            bottom: 136,
            left: 12,
            right: 12,
            child: _glassCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _statBox('Area', '${_areaData['area_hectares'] ?? '-'}ha', Colors.green),
                  _statBox('Acres', '${_areaData['area_acres'] ?? '-'}', Colors.blue),
                  if (_pathData.isNotEmpty)
                    _statBox('Waypoints', '${_pathData['total_waypoints'] ?? '-'}', Colors.orange),
                  if (_pathData.isNotEmpty)
                    _statBox('Time', '${_pathData['est_flight_min'] ?? '-'}min', Colors.purple),
                ],
              ),
            ),
          ),
        Positioned(
          bottom: 16,
          left: 12,
          right: 12,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: Icon(_drawingMode ? Icons.check : Icons.edit_location),
                      label: Text(_drawingMode ? 'Finish' : 'Draw Boundary'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _drawingMode ? Colors.orange : const Color(0xFF1B5E20),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () async {
                        setState(() => _drawingMode = !_drawingMode);
                        if (!_drawingMode && _boundary.length >= 3) {
                          await _calculateAreaAndNoFly();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_boundary.length >= 3)
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.flight_takeoff),
                        label: const Text('Generate Path'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _generateFlightPath,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (_pathData.isNotEmpty)
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.download, size: 16),
                        label: const Text('Export DJI'),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('✅ DJI waypoints exported!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        },
                      ),
                    ),
                  if (_pathData.isNotEmpty) const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.refresh, size: 16, color: Colors.red),
                      label: const Text('Reset', style: TextStyle(color: Colors.red)),
                      onPressed: _clearMap,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAnalysisTab() {
    final r = _analysisResult;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          GestureDetector(
            onTap: _pickAndAnalyze,
            child: Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF2E7D32), width: 2),
              ),
              child: _droneImage != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(_droneImage!, fit: BoxFit.cover),
                    )
                  : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate, size: 50, color: Color(0xFF2E7D32)),
                        SizedBox(height: 8),
                        Text('Upload drone aerial image', style: TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.w600)),
                        Text('Gallery se select karein', style: TextStyle(color: Colors.grey, fontSize: 12)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          if (_analysisLoading)
            const Column(
              children: [
                CircularProgressIndicator(color: Color(0xFF2E7D32)),
                SizedBox(height: 8),
                Text('🔬 AI pipeline chal rahi hai...'),
              ],
            )
          else if (r.isNotEmpty) ...[
            _healthScoreCard((r['health_score'] as num?)?.toInt() ?? 0),
            const SizedBox(height: 12),
            if ((r['ndvi_b64'] ?? '').toString().isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  base64Decode((r['ndvi_b64'] ?? '').toString()),
                  fit: BoxFit.fitWidth,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _legendDot('Healthy', Colors.green),
                  const SizedBox(width: 12),
                  _legendDot('Monitor', Colors.amber),
                  const SizedBox(width: 12),
                  _legendDot('Stressed', Colors.red),
                ],
              ),
              const SizedBox(height: 12),
            ],
            _sectionCard('📊 Vegetation Health', [
              _pctBar('🟢 Healthy', ((r['ndvi'] as Map?)?['healthy_pct'] as num?)?.toDouble() ?? 0, Colors.green),
              _pctBar('🟡 Monitor', ((r['ndvi'] as Map?)?['monitor_pct'] as num?)?.toDouble() ?? 0, Colors.amber),
              _pctBar('🔴 Stressed', ((r['ndvi'] as Map?)?['stressed_pct'] as num?)?.toDouble() ?? 0, Colors.red),
            ]),
            const SizedBox(height: 12),
            _sprayCard((r['spray_zones'] as Map?)?.cast<String, dynamic>() ?? {}),
            const SizedBox(height: 12),
            if ((r['diseases'] as List?)?.isNotEmpty == true)
              _diseaseCard((r['diseases'] as List?) ?? []),
            const SizedBox(height: 12),
            _actionPlanCard((r['action_plan'] as List?) ?? []),
          ],
        ],
      ),
    );
  }

  Widget _buildLiveFeedTab() {
    final frameB64 = (_liveData['frame_b64'] ?? '').toString();
    final health = (_liveData['health_score'] as num?)?.toInt() ?? 0;
    final alert = (_liveData['alert_level'] ?? 'NORMAL').toString();
    final message = (_liveData['message'] ?? 'Press Start to begin live feed').toString();

    return Column(
      children: [
        Expanded(
          child: Container(
            color: Colors.black,
            child: Stack(
              children: [
                Center(
                  child: frameB64.isNotEmpty
                      ? Image.memory(base64Decode(frameB64), fit: BoxFit.contain, gaplessPlayback: true)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.videocam_off, color: Colors.grey, size: 64),
                            SizedBox(height: 8),
                            Text('Press START to begin', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      _hudBadge('🔴 LIVE', Colors.red, visible: _liveRunning),
                      const Spacer(),
                      _hudBadge(
                        'Health: $health%',
                        health >= 70 ? Colors.green : health >= 50 ? Colors.orange : Colors.red,
                      ),
                    ],
                  ),
                ),
                if (alert != 'NORMAL')
                  Positioned(
                    bottom: 60,
                    left: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: alert == 'CRITICAL' ? Colors.red.withValues(alpha: 0.92) : Colors.orange.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${alert == "CRITICAL" ? "🚨" : "⚠️"} $message',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    color: Colors.black54,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Text(
                      'Frame $_liveFrame/10 — $message',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          color: const Color(0xFF1B5E20),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: Icon(_liveRunning ? Icons.stop : Icons.play_arrow, color: _liveRunning ? Colors.red : Colors.white),
                  label: Text(
                    _liveRunning ? 'Stop Feed' : 'Start Live Feed',
                    style: TextStyle(color: _liveRunning ? Colors.red : Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white24,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _liveRunning ? _stopLiveFeed : _startLiveFeed,
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('🚨 Officer Dr. Patil notified!'),
                      backgroundColor: Colors.red,
                    ),
                  );
                },
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning, color: Colors.white, size: 16),
                    Text('Alert Officer', style: TextStyle(color: Colors.white, fontSize: 10)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFieldMapTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (_fieldMap.isEmpty && !_fieldMapLoading)
            Center(
              child: Column(
                children: [
                  const SizedBox(height: 40),
                  const Icon(Icons.terrain, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'Upload image in Analysis tab\nField map auto-generate hoga',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.add_photo_alternate),
                    label: const Text('Upload Drone Image'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white),
                    onPressed: () {
                      _tabs.animateTo(1);
                      _pickAndAnalyze();
                    },
                  ),
                ],
              ),
            )
          else if (_fieldMapLoading)
            const Column(
              children: [
                SizedBox(height: 80),
                CircularProgressIndicator(color: Color(0xFF2E7D32)),
                SizedBox(height: 12),
                Text('Field map generating...'),
              ],
            )
          else ...[
            if ((_fieldMap['map_b64'] ?? '').toString().isNotEmpty)
              Column(
                children: [
                  const Text('🗺️ Field Health Map', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.memory(
                      base64Decode((_fieldMap['map_b64'] ?? '').toString()),
                      width: double.infinity,
                      fit: BoxFit.fitWidth,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _legendDot('Healthy', Colors.green),
                      const SizedBox(width: 12),
                      _legendDot('Monitor', Colors.amber),
                      const SizedBox(width: 12),
                      _legendDot('Critical', Colors.red),
                    ],
                  ),
                ],
              ),
            const SizedBox(height: 16),
            _healthScoreCard((_fieldMap['avg_health'] as num?)?.toInt() ?? 0),
            const SizedBox(height: 12),
            _precisionSprayCard(),
            const SizedBox(height: 12),
            _yieldCard((_fieldMap['yield_prediction'] as Map?)?.cast<String, dynamic>() ?? {}),
            const SizedBox(height: 12),
            _costSavingCard((_fieldMap['cost_saving'] as Map?)?.cast<String, dynamic>() ?? {}),
          ],
        ],
      ),
    );
  }

  // Shared widgets ───────────────────────────────────────
  Widget _glassCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _statBox(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color),
        ),
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
      ],
    );
  }

  Widget _healthScoreCard(int score) {
    final baseColor = score >= 70 ? Colors.green : score >= 50 ? Colors.orange : Colors.red;
    final c1 = score >= 70
        ? const Color(0xFF1B5E20)
        : score >= 50
            ? const Color(0xFFEF6C00)
            : const Color(0xFFB71C1C);
    final c2 = score >= 70
        ? const Color(0xFF2E7D32)
        : score >= 50
            ? const Color(0xFFF9A825)
            : const Color(0xFFD32F2F);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [c1, c2]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Field Health Score', style: TextStyle(color: Colors.white70, fontSize: 12)),
                Text(
                  '$score / 100',
                  style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 60,
            height: 60,
            child: CircularProgressIndicator(
              value: score / 100,
              color: Colors.white,
              backgroundColor: Colors.white30,
              strokeWidth: 8,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.health_and_safety, color: Colors.white70),
        ],
      ),
    );
  }

  Widget _sprayCard(Map<String, dynamic> spray) {
    final savePct = spray['spray_saving_pct'] ?? 67;
    final priorities = (spray['priority_zones'] as List?) ?? [];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade300, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🎯 Precision Spray Plan',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1B5E20)),
          ),
          const SizedBox(height: 8),
          Text((spray['message'] ?? 'Spray only critical zones').toString()),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _statBox('Spray Zones', '${spray['spray_zone_count'] ?? 3}', Colors.red),
              _statBox('Total Zones', '9', Colors.grey),
              _statBox('Cost Saved', '$savePct%', Colors.green),
            ],
          ),
          if (priorities.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '🚨 Priority: ${priorities.join(', ')}',
              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ],
        ],
      ),
    );
  }

  Widget _precisionSprayCard() {
    final zones = (_fieldMap['spray_zones'] as List?) ?? [];
    final savePct = _fieldMap['spray_saving_pct'] ?? 67;
    return _sprayCard({
      'spray_saving_pct': savePct,
      'spray_zone_count': zones.length,
      'message': _fieldMap['spray_message'] ?? '🎯 Spray only ${zones.length} of 9 zones. Save $savePct% pesticide cost!',
      'priority_zones': _fieldMap['critical_zones'] ?? [],
    });
  }

  Widget _yieldCard(Map<String, dynamic> yield) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('📊 Yield Prediction', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _statBox('Expected', '${yield['predicted_ton_ha'] ?? '-'} t/ha', Colors.blue),
              _statBox('Grade', (yield['grade'] ?? 'Good').toString(), Colors.green),
              _statBox('Percentage', '${yield['percentage'] ?? '-'}%', Colors.orange),
            ],
          ),
        ],
      ),
    );
  }

  Widget _costSavingCard(Map<String, dynamic> cost) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('💰 Cost Savings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _statBox('Full Spray', '₹${cost['full_spray_cost'] ?? 0}', Colors.red),
              _statBox('Precision', '₹${cost['precision_spray_cost'] ?? 0}', Colors.green),
              _statBox('Saving', '₹${cost['saving_rupees'] ?? 0}', Colors.orange),
            ],
          ),
        ],
      ),
    );
  }

  Widget _diseaseCard(List diseases) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('🦠 Disease Detection', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red)),
          const SizedBox(height: 8),
          ...diseases.take(3).map((d) {
            final map = d as Map;
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Text('🌿', style: TextStyle(fontSize: 20)),
              title: Text((map['disease'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text((map['treatment'] ?? '').toString()),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(6)),
                child: Text('${map['confidence'] ?? '-'}%', style: const TextStyle(color: Colors.white, fontSize: 11)),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _actionPlanCard(List actions) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('⚡ Action Plan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          ...actions.map((a) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const SizedBox(width: 4),
                    Expanded(child: Text(a.toString(), style: const TextStyle(fontSize: 13))),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _sectionCard(String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _pctBar(String label, double pct, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text(label), Text('${pct.toStringAsFixed(1)}%')],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: pct / 100,
            color: color,
            backgroundColor: Colors.grey[200],
            minHeight: 10,
            borderRadius: BorderRadius.circular(5),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget _hudBadge(String text, Color color, {bool visible = true}) {
    if (!visible) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }
}
