import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// M3 action card with checkbox, priority badge, and Hindi label
/// Designed for Indian farmer action plans
class AgriActionCard extends StatelessWidget {
  final String action;
  final String priority; // urgent, high, medium, low
  final String timing;
  final bool done;
  final ValueChanged<bool>? onToggle;

  const AgriActionCard({
    super.key,
    required this.action,
    required this.priority,
    required this.timing,
    this.done = false,
    this.onToggle,
  });

  Color _priorityColor() {
    switch (priority.toLowerCase()) {
      case 'urgent':
      case 'critical':
        return const Color(0xFFC62828);
      case 'high':
        return const Color(0xFFE65100);
      case 'medium':
        return const Color(0xFFF9A825);
      default:
        return const Color(0xFF2E7D32);
    }
  }

  String _priorityEmoji() {
    switch (priority.toLowerCase()) {
      case 'urgent':
      case 'critical':
        return '🔴';
      case 'high':
        return '🟠';
      case 'medium':
        return '🟡';
      default:
        return '🟢';
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = _priorityColor();

    return Card(
      elevation: done ? 0 : 1,
      surfaceTintColor: done ? null : color.withOpacity(0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: done
              ? scheme.outlineVariant.withOpacity(0.3)
              : color.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.lightImpact();
          onToggle?.call(!done);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Checkbox (large — 24px)
              Container(
                width: 28,
                height: 28,
                margin: const EdgeInsets.only(right: 14, top: 2),
                decoration: BoxDecoration(
                  color: done ? color : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: done ? color : scheme.outline,
                    width: 2,
                  ),
                ),
                child: done
                    ? const Icon(Icons.check, size: 18, color: Colors.white)
                    : null,
              ),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Priority badge row
                    Row(
                      children: [
                        Text(_priorityEmoji()),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            priority.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: color,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          timing,
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Action text (large for farmers, supports Hindi)
                    Text(
                      action,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: done ? FontWeight.w400 : FontWeight.w600,
                        color: done
                            ? scheme.onSurfaceVariant.withOpacity(0.5)
                            : scheme.onSurface,
                        decoration: done ? TextDecoration.lineThrough : null,
                        decorationColor: scheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
