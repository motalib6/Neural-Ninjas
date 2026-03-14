import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/ios_theme.dart';

class ScanScreenIos extends StatefulWidget {
  const ScanScreenIos({super.key});
  @override
  State<ScanScreenIos> createState() => _ScanScreenIosState();
}

class _ScanScreenIosState extends State<ScanScreenIos> with TickerProviderStateMixin {
  late AnimationController _ringCtrl;
  late AnimationController _pulseCtrl;
  late Animation<double> _ringScale;
  late Animation<double> _pulseOpacity;
  bool _scanning = false;
  double _scanProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _ringCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
    _ringScale = Tween<double>(begin: 1.0, end: 1.12).animate(_ringCtrl);
    _pulseOpacity = Tween<double>(begin: 0.4, end: 1.0).animate(_pulseCtrl);
  }

  @override
  void dispose() {
    _ringCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _startScan() async {
    HapticFeedback.mediumImpact();
    setState(() { _scanning = true; _scanProgress = 0; });
    for (int i = 1; i <= 20; i++) {
      await Future.delayed(const Duration(milliseconds: 120));
      if (!mounted) return;
      setState(() => _scanProgress = i / 20.0);
    }
    HapticFeedback.heavyImpact();
    if (mounted) {
      Navigator.of(context).pushReplacementNamed('/results_ios', arguments: {
        'crop': 'Tomato', 'disease': 'Early Blight',
        'health': 0.31, 'date': 'Just now', 'icon': '🍅', 'status': 'bad',
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0A1A0A), Color(0xFF102010), Color(0xFF0A0A0A)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          CustomPaint(painter: _GridPainter()),
          Center(
            child: AnimatedBuilder(
              animation: _ringCtrl,
              builder: (_, __) => ScaleTransition(
                scale: _ringScale,
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _scanning ? IosColors.systemGreen : IosColors.primary.withOpacity(0.9),
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (_scanning ? IosColors.systemGreen : IosColors.primary).withOpacity(0.3),
                        blurRadius: 24,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: _scanning
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('🔬', style: TextStyle(fontSize: 48)),
                            const SizedBox(height: 16),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 32),
                              child: LinearProgressIndicator(
                                value: _scanProgress,
                                color: IosColors.systemGreen,
                                backgroundColor: Colors.white12,
                                minHeight: 4,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Analyzing... ${(_scanProgress * 100).round()}%',
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        )
                      : AnimatedBuilder(
                          animation: _pulseCtrl,
                          builder: (_, __) => Opacity(
                            opacity: _pulseOpacity.value,
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('🌿', style: TextStyle(fontSize: 56)),
                                SizedBox(height: 12),
                                Text('Point at crop leaf',
                                    style: TextStyle(color: Colors.white70, fontSize: 14)),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0, left: 0, right: 0,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  color: Colors.black45,
                  padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 4, bottom: 12, left: 16, right: 16),
                  child: Row(
                    children: [
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        child: const Icon(CupertinoIcons.xmark, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Expanded(
                        child: Text('Fasal Scan', textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white)),
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        child: const Icon(CupertinoIcons.photo_on_rectangle, color: Colors.white),
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  color: Colors.black54,
                  padding: EdgeInsets.fromLTRB(32, 24, 32, MediaQuery.of(context).padding.bottom + 24),
                  child: Column(
                    children: [
                      if (!_scanning) ...[
                        const Text(
                          'Capture crop leaf or field image',
                          style: TextStyle(color: Colors.white60, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                      ],
                      GestureDetector(
                        onTap: _scanning ? null : _startScan,
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _scanning ? Colors.grey.shade700 : IosColors.primary,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: IosColors.primary.withOpacity(0.5),
                                blurRadius: 20,
                              ),
                            ],
                          ),
                          child: _scanning
                              ? const CupertinoActivityIndicator(color: Colors.white, radius: 14)
                              : const Icon(CupertinoIcons.camera_fill, color: Colors.white, size: 30),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.05)
      ..strokeWidth = 0.5;
    for (double x = 0; x < size.width; x += size.width / 3) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += size.height / 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
