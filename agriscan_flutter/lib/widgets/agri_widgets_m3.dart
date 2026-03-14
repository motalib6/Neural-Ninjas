import 'package:flutter/material.dart';
import 'dart:math' as math;

/// M3-styled circular health gauge for AgriScan AI Android
class AgriHealthGauge extends StatefulWidget {
  final int score; // 0–100
  final double size;
  final bool showLabel;

  const AgriHealthGauge({
    super.key,
    required this.score,
    this.size = 100,
    this.showLabel = true,
  });

  @override
  State<AgriHealthGauge> createState() => _AgriHealthGaugeState();
}

class _AgriHealthGaugeState extends State<AgriHealthGauge>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400));
    _anim = Tween<double>(begin: 0, end: widget.score / 100.0).animate(_ctrl);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Color get _color => widget.score >= 70
      ? const Color(0xFF2E7D32)
      : widget.score >= 45
          ? const Color(0xFFFF9500)
          : const Color(0xFFBA1A1A);

  String get _label => widget.score >= 70
      ? 'Good'
      : widget.score >= 45
          ? 'Fair'
          : 'Critical';

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _anim,
        builder: (_, __) => SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size(widget.size, widget.size),
                painter: _GaugePainter(value: _anim.value, color: _color),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${(widget.score * _anim.value).round()}%',
                    style: TextStyle(
                      fontSize: widget.size * 0.24,
                      fontWeight: FontWeight.w800,
                      color: _color,
                    )),
                if (widget.showLabel)
                  Text(_label,
                      style: TextStyle(
                        fontSize: widget.size * 0.14,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade600,
                      )),
              ]),
            ],
          ),
        ),
      );
}

class _GaugePainter extends CustomPainter {
  final double value;
  final Color color;
  _GaugePainter({required this.value, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    final sw = size.width * 0.1;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2,
      false,
      Paint()
        ..color = color.withOpacity(0.12)
        ..strokeWidth = sw
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    if (value > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        Paint()
          ..color = color
          ..strokeWidth = sw
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) => old.value != value;
}

/// M3 status chip — auto colors good/warn/bad/info
class AgriStatusChip extends StatelessWidget {
  final String label;
  final String status; // 'good' | 'warn' | 'bad' | 'info'

  const AgriStatusChip({super.key, required this.label, required this.status});

  Color get _bg => switch (status) {
        'good' => const Color(0xFFB8F5B3),
        'warn' => const Color(0xFFFFE0B2),
        'bad' => const Color(0xFFFFDAD6),
        _ => const Color(0xFFBBEBEC),
      };

  Color get _fg => switch (status) {
        'good' => const Color(0xFF002204),
        'warn' => const Color(0xFFE65100),
        'bad' => const Color(0xFF410002),
        _ => const Color(0xFF002021),
      };

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration:
            BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(100)),
        child: Text(label,
            style: TextStyle(
              color: _fg,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            )),
      );
}

/// M3 action card — CheckboxListTile for action plan
class AgriActionCard extends StatefulWidget {
  final String action;
  final String priority;
  final String timing;
  final bool done;
  final ValueChanged<bool?>? onToggle;

  const AgriActionCard({
    super.key,
    required this.action,
    required this.priority,
    required this.timing,
    this.done = false,
    this.onToggle,
  });

  @override
  State<AgriActionCard> createState() => _AgriActionCardState();
}

class _AgriActionCardState extends State<AgriActionCard> {
  late bool _done;
  @override
  void initState() {
    super.initState();
    _done = widget.done;
  }

  Color get _priorityColor => switch (widget.priority) {
        'URGENT' => const Color(0xFFBA1A1A),
        'HIGH' => const Color(0xFFE65100),
        'MEDIUM' => const Color(0xFF1565C0),
        _ => const Color(0xFF52634F),
      };

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: CheckboxListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          controlAffinity: ListTileControlAffinity.leading,
          checkboxShape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          value: _done,
          onChanged: (v) {
            setState(() => _done = v ?? false);
            widget.onToggle?.call(v);
          },
          title: Text(widget.action,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                decoration: _done ? TextDecoration.lineThrough : null,
                color: _done ? Colors.grey.shade500 : null,
              )),
          subtitle: Text(widget.timing, style: const TextStyle(fontSize: 13)),
          secondary: Container(
            width: 4,
            height: 48,
            decoration: BoxDecoration(
              color: _priorityColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      );
}

/// M3 NPK row — label + bar + status chip
class AgriNpkRow extends StatelessWidget {
  final String label; // 'N', 'P', 'K'
  final String fullName; // 'Nitrogen'
  final String status; // 'OPTIMAL' | 'LOW' | 'DEFICIENT' | 'EXCESS'
  final double value; // 0.0–1.0

  const AgriNpkRow({
    super.key,
    required this.label,
    required this.fullName,
    required this.status,
    required this.value,
  });

  Color get _color => status == 'OPTIMAL'
      ? const Color(0xFF2E7D32)
      : status == 'EXCESS'
          ? const Color(0xFFE65100)
          : const Color(0xFFBA1A1A);

  String get _chipStatus => status == 'OPTIMAL'
      ? 'good'
      : status == 'EXCESS'
          ? 'warn'
          : 'bad';

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Text(label,
                  style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: _color)),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Text(fullName,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w500))),
            AgriStatusChip(label: status, status: _chipStatus),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 10,
              backgroundColor: _color.withOpacity(0.12),
              valueColor: AlwaysStoppedAnimation<Color>(_color),
            ),
          ),
        ]),
      );
}

/// M3 mandi price card
class AgriPriceCard extends StatelessWidget {
  final String market;
  final String crop;
  final int price;
  final bool trending;

  const AgriPriceCard({
    super.key,
    required this.market,
    required this.crop,
    required this.price,
    this.trending = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.store_outlined, color: Color(0xFF2E7D32)),
          ),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(market,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 15)),
              Text(crop,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
            ],
          )),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('₹${price.toString()}',
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(trending ? Icons.trending_up : Icons.trending_down,
                  size: 14,
                  color: trending
                      ? const Color(0xFF2E7D32)
                      : const Color(0xFFBA1A1A)),
              Text(trending ? 'Rising' : 'Falling',
                  style: TextStyle(
                    fontSize: 11,
                    color: trending
                        ? const Color(0xFF2E7D32)
                        : const Color(0xFFBA1A1A),
                  )),
            ]),
          ]),
        ]),
      ),
    );
  }
}
