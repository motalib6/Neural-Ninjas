import 'package:flutter/material.dart';

/// M3 styled status chip — auto-colors by status
/// Usage: AgriStatusChip(label: 'Nitrogen', status: 'low')
class AgriStatusChip extends StatelessWidget {
  final String? label;
  final String status; // good, warn, bad, info
  final IconData? icon;
  final double fontSize;
  final bool small;

  const AgriStatusChip({
    super.key,
    this.label,
    required this.status,
    this.icon,
    this.fontSize = 14,
    this.small = false,
  });

  Color _bgColor(ColorScheme scheme) {
    switch (status.toLowerCase()) {
      case 'good':
      case 'optimal':
      case 'healthy':
        return const Color(0xFF2E7D32).withOpacity(0.12);
      case 'warn':
      case 'warning':
      case 'low':
      case 'medium':
        return const Color(0xFFE65100).withOpacity(0.12);
      case 'bad':
      case 'critical':
      case 'danger':
      case 'high':
        return scheme.errorContainer;
      default:
        return scheme.surfaceContainerHighest;
    }
  }

  Color _fgColor(ColorScheme scheme) {
    switch (status.toLowerCase()) {
      case 'good':
      case 'optimal':
      case 'healthy':
        return const Color(0xFF1B5E20);
      case 'warn':
      case 'warning':
      case 'low':
      case 'medium':
        return const Color(0xFFE65100);
      case 'bad':
      case 'critical':
      case 'danger':
      case 'high':
        return scheme.error;
      default:
        return scheme.onSurfaceVariant;
    }
  }

  IconData get _icon {
    if (icon != null) return icon!;
    switch (status.toLowerCase()) {
      case 'good':
      case 'optimal':
      case 'healthy':
        return Icons.check_circle_outline;
      case 'warn':
      case 'warning':
      case 'low':
      case 'medium':
        return Icons.warning_amber_rounded;
      case 'bad':
      case 'critical':
      case 'danger':
      case 'high':
        return Icons.error_outline;
      default:
        return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = _bgColor(scheme);
    final fg = _fgColor(scheme);

    final effectiveFontSize = small ? 12.0 : fontSize;
    final displayLabel = label ?? status.toUpperCase();

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 12,
        vertical: small ? 3 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(small ? 6 : 10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: effectiveFontSize + 2, color: fg),
          const SizedBox(width: 6),
          Text(
            displayLabel,
            style: TextStyle(
              fontSize: effectiveFontSize,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
