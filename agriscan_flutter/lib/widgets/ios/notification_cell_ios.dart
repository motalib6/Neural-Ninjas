import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../theme/ios_theme.dart';

/// iOS notification center style cell
/// Swipe to dismiss, colored icon circles, time labels
class NotificationCellIOS extends StatelessWidget {
  final String title;
  final String message;
  final String time;
  final String type; // weather, npk, disease, mandi
  final String priority; // urgent, high, medium, low
  final bool isRead;
  final VoidCallback? onTap;
  final VoidCallback? onDismiss;

  const NotificationCellIOS({
    super.key,
    required this.title,
    required this.message,
    required this.time,
    this.type = 'info',
    this.priority = 'medium',
    this.isRead = false,
    this.onTap,
    this.onDismiss,
  });

  Color get _iconBg {
    switch (type.toLowerCase()) {
      case 'weather':
        return const Color(0xFF007AFF);
      case 'npk':
        return const Color(0xFF34C759);
      case 'disease':
        return const Color(0xFFFF3B30);
      case 'mandi':
        return const Color(0xFFFF9500);
      default:
        return const Color(0xFF8E8E93);
    }
  }

  String get _emoji {
    switch (type.toLowerCase()) {
      case 'weather':
        return '🌧️';
      case 'npk':
        return '🧪';
      case 'disease':
        return '🦠';
      case 'mandi':
        return '📈';
      default:
        return '🔔';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cell = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isRead ? Colors.white : const Color(0xFFF8FFF8),
        border: Border(
          bottom: BorderSide(
            color: AgriIOSTheme.separator.withValues(alpha: 0.5),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon circle
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(_emoji, style: const TextStyle(fontSize: 20)),
            ),
          ),
          const SizedBox(width: 12),

          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight:
                              isRead ? FontWeight.w400 : FontWeight.w600,
                          color: const Color(0xFF000000),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      time,
                      style: AgriIOSTheme.caption1,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF8E8E93),
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Unread dot
          if (!isRead)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(left: 8, top: 6),
              decoration: const BoxDecoration(
                color: Color(0xFF007AFF),
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );

    if (onDismiss != null) {
      return Dismissible(
        key: ValueKey('${title}_$time'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          color: AgriIOSTheme.destructive,
          child: const Icon(CupertinoIcons.delete, color: Colors.white),
        ),
        onDismissed: (_) => onDismiss?.call(),
        child: GestureDetector(onTap: onTap, child: cell),
      );
    }

    return GestureDetector(onTap: onTap, child: cell);
  }
}
