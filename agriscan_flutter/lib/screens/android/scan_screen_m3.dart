import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Android M3 Scan Screen
/// Big viewfinder, Hindi controls, farmer-accessible
class ScanScreenM3 extends StatefulWidget {
  const ScanScreenM3({super.key});
  @override
  State<ScanScreenM3> createState() => _ScanScreenM3State();
}

class _ScanScreenM3State extends State<ScanScreenM3> with TickerProviderStateMixin {
  late AnimationController _ringCtrl;
  late AnimationController _scanLineCtrl;
  bool _analyzing = false;
  double _progress = 0;
  String _statusText = 'Camera ke samne patti rakhen';

  @override
  void initState() {
    super.initState();
    _ringCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
    _scanLineCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000))..repeat();
  }

  @override
  void dispose() {
    _ringCtrl.dispose();
    _scanLineCtrl.dispose();
    super.dispose();
  }

  Future<void> _runScan() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _analyzing = true;
      _statusText = 'YOLOv8 analysis chal rahi hai...';
      _progress = 0;
    });
    final steps = [
      (0.2, 'Image preprocessing...'),
      (0.45, 'Disease detection...'),
      (0.65, 'NPK analysis...'),
      (0.82, 'Yield prediction...'),
      (1.0, 'Report ready!'),
    ];
    for (final step in steps) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      setState(() { _progress = step.$1; _statusText = step.$2; });
      HapticFeedback.selectionClick();
    }
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) {
      Navigator.of(context).pushReplacementNamed('/results', arguments: {
        'crop': 'Tamatar', 'cropEn': 'Tomato', 'disease': 'Early Blight',
        'health': 0.31, 'status': 'bad', 'icon': '??', 'date': 'Abhi',
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Viewfinder bg
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 0.9,
                colors: [Color(0xFF0A2010), Color(0xFF050A05)],
              ),
            ),
          ),
          // Grid lines
          CustomPaint(painter: _M3GridPainter(cs.primary)),
          // Scanning ring
          Center(
            child: AnimatedBuilder(
              animation: _ringCtrl,
              builder: (_, __) {
                return Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _analyzing ? cs.primary : cs.primary.withOpacity(0.5 + 0.5 * _ringCtrl.value),
                      width: 2,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_analyzing ? '??' : '??', style: const TextStyle(fontSize: 52)),
                      const SizedBox(height: 12),
                      if (_analyzing) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40),
                          child: LinearProgressIndicator(
                            value: _progress,
                            color: cs.primary,
                            backgroundColor: Colors.white12,
                            minHeight: 5,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text('${(_progress * 100).round()}%',
                            style: TextStyle(color: cs.primary, fontSize: 20, fontWeight: FontWeight.w700)),
                      ] else
                        Text(_statusText,
                            style: const TextStyle(color: Colors.white60, fontSize: 13),
                            textAlign: TextAlign.center),
                    ],
                  ),
                );
              },
            ),
          ),
          // Scan line
          AnimatedBuilder(
            animation: _scanLineCtrl,
            builder: (_, __) {
              final h = MediaQuery.of(context).size.height;
              final scanY = (h * 0.2) + (h * 0.45 * _scanLineCtrl.value);
              return Positioned(
                top: scanY,
                left: 0,
                right: 0,
                child: Container(
                  height: 2,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.transparent, cs.primary.withOpacity(0.6), Colors.transparent],
                    ),
                  ),
                ),
              );
            },
          ),
          // Top bar
          Positioned(
            top: 0, left: 0, right: 0,
            child: Container(
              color: Colors.black54,
              padding: EdgeInsets.fromLTRB(8, MediaQuery.of(context).padding.top + 4, 8, 12),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Expanded(
                    child: Text('Fasal Scan', textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
          // Bottom panel
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black.withOpacity(0.85)],
                ),
              ),
              padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(context).padding.bottom + 24),
              child: Column(
                children: [
                  Text(_statusText,
                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 20),
                  // Big scan button  64px height for farmer accessibility
                  SizedBox(
                    height: 64,
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _analyzing ? null : _runScan,
                      icon: Icon(_analyzing ? Icons.hourglass_empty : Icons.document_scanner, size: 26),
                      label: Text(
                        _analyzing ? 'ANALYSIS CHAL RAHI HAI...' : 'ANALYSIS SHURU KAREIN ??',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        backgroundColor: _analyzing ? Colors.grey.shade700 : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilterChip(
                        label: const Text('Auto Flash'),
                        selected: false,
                        onSelected: (_) {},
                        side: const BorderSide(color: Colors.white30),
                        labelStyle: const TextStyle(color: Colors.white70, fontSize: 12),
                        backgroundColor: Colors.transparent,
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('HD Mode'),
                        selected: true,
                        onSelected: (_) {},
                        labelStyle: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _M3GridPainter extends CustomPainter {
  final Color color;
  const _M3GridPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color.withOpacity(0.06)..strokeWidth = 0.8;
    for (double x = 0; x < size.width; x += size.width / 3) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += size.height / 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}
