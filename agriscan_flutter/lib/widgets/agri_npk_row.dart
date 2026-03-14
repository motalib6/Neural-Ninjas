import 'package:flutter/material.dart';
import '../theme/m3_theme.dart';

/// M3 NPK row — shows nutrient name, value bar, and status chip
/// Large labels (16px+) for farmer readability
class AgriNPKRow extends StatefulWidget {
  final String nutrient; // N, P, or K
  final String fullName; // Nitrogen, Phosphorus, Potassium
  final double value; // 0-100
  final String status; // Optimal, Low, Critical
  final String unit;
  final bool animate;

  const AgriNPKRow({
    super.key,
    required this.nutrient,
    required this.fullName,
    required this.value,
    required this.status,
    this.unit = 'kg/ha',
    this.animate = true,
  });

  @override
  State<AgriNPKRow> createState() => _AgriNPKRowState();
}

class _AgriNPKRowState extends State<AgriNPKRow>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _anim = Tween<double>(begin: 0, end: widget.value / 100).animate(_ctrl);
    if (widget.animate) {
      _ctrl.forward();
    } else {
      _ctrl.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(AgriNPKRow old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _anim = Tween<double>(begin: 0, end: widget.value / 100).animate(_ctrl);
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = AgriM3Theme.npkColor(widget.status);
    final hindiName = _hindiName(widget.nutrient);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label row
          Row(
            children: [
              // Nutrient circle
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    widget.nutrient,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Name + Hindi
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.fullName,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (hindiName.isNotEmpty)
                    Text(
                      hindiName,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const Spacer(),
              // Status chip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Animated bar
          AnimatedBuilder(
            animation: _anim,
            builder: (ctx, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 16,
                  child: Stack(
                    children: [
                      // Track
                      Container(
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      // Fill
                      FractionallySizedBox(
                        widthFactor: _anim.value,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [color.withOpacity(0.7), color],
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // Value label
          const SizedBox(height: 4),
          Text(
            '${widget.value.round()} ${widget.unit}',
            style: TextStyle(
              fontSize: 13,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  String _hindiName(String nutrient) {
    switch (nutrient.toUpperCase()) {
      case 'N':
        return 'नाइट्रोजन';
      case 'P':
        return 'फॉस्फोरस';
      case 'K':
        return 'पोटैशियम';
      default:
        return '';
    }
  }
}
