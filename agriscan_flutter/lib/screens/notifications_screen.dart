import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../models/notification_model.dart';
import 'package:timeago/timeago.dart' as timeago;

/// NotificationsScreen — Smart Farm Alerts
/// Fetches real notifications from backend /notifications endpoint
/// Shows color-coded cards with priority levels
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _notifications = [];
  bool _isLoading = true;
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    try {
      // Pehle sync karo (weather, news, etc.)
      await NotificationService.fetchAndNotify();
      
      final notifs = await NotificationService.getAll();
      final unread = await NotificationService.getUnreadCount();
      
      setState(() {
        _notifications = notifs;
        _unreadCount = unread;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAllRead() async {
    await NotificationService.markAllRead();
    setState(() {
      for (var n in _notifications) {
        n.isRead = true;
      }
      _unreadCount = 0;
    });
  }

  Future<void> _markOneRead(String id) async {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx >= 0 && !_notifications[idx].isRead) {
      _notifications[idx].isRead = true;
      // Update persistent storage
      NotificationService.saveAll(_notifications);
    }
    final unread = await NotificationService.getUnreadCount();
    setState(() {
      _unreadCount = unread;
    });
  }

  String _timeAgo(DateTime dt) {
    return timeago.format(dt);
  }

  /// Get icon and color for notification type
  _NotifStyle _getStyle(String? type) {
    switch (type) {
      case 'weather':
        return _NotifStyle('🌧️', Colors.blue);
      case 'mandi':
        return _NotifStyle('📈', Colors.green);
      case 'news':
        return _NotifStyle('📰', Colors.orange);
      case 'scheme':
        return _NotifStyle('🏛️', Colors.purple);
      case 'tip':
        return _NotifStyle('💡', Colors.amber);
      case 'disease':
        return _NotifStyle('🐛', Colors.red);
      default:
        return _NotifStyle('🔔', Colors.grey);
    }
  }

  /// Get border color based on priority
  Color _getBorderColor(String? priority) {
    switch (priority) {
      case 'urgent': return const Color(0xFFB71C1C);
      case 'high':   return Colors.orange;
      case 'medium': return Colors.amber;
      case 'low':    return Colors.green;
      default:       return Colors.grey;
    }
  }

  /// Show full notification detail in bottom sheet
  void _showDetail(AppNotification notif) {
    _markOneRead(notif.id);
    final style = _getStyle(notif.type);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.3,
        maxChildSize: 0.8,
        expand: false,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Icon + Title
            Row(
              children: [
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    color: style.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(style.emoji, style: const TextStyle(fontSize: 24)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    notif.title,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Priority + Time
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getBorderColor(notif.priority),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    (notif.priority).toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _timeAgo(notif.time),
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Full message
            Text(
              notif.body,
              style: const TextStyle(fontSize: 15, height: 1.5),
            ),
            const SizedBox(height: 16),
            // Action box
            if (notif.actionText != null && notif.actionText!.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF4CAF50).withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '✅ Kya Karein:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1B5E20)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      notif.actionText!,
                      style: const TextStyle(fontSize: 14, height: 1.4),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B5E20),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Theek Hai 👍', style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🔔 Farm Alerts', style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF1B5E20),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (_unreadCount > 0)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Sab Padha', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
            ),
        ],
        bottom: _unreadCount > 0
            ? PreferredSize(
                preferredSize: const Size.fromHeight(30),
                child: Container(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red, borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$_unreadCount unread',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              )
            : null,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF4CAF50)))
          : _notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('🔔', style: TextStyle(fontSize: 48)),
                      const SizedBox(height: 16),
                      const Text('Abhi Koi Alert Nahi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text('Hum aapke kheton ki nigraani kar rahe hain',
                          style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                      const SizedBox(height: 20),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.refresh, color: Color(0xFF4CAF50)),
                        label: const Text('Refresh', style: TextStyle(color: Color(0xFF4CAF50))),
                        onPressed: _loadNotifications,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFF4CAF50)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadNotifications,
                  color: const Color(0xFF4CAF50),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _notifications.length,
                    itemBuilder: (ctx, i) {
                      final notif = _notifications[i];
                      final isRead = notif.isRead;
                      final style = _getStyle(notif.type);
                      final borderColor = _getBorderColor(notif.priority);

                      return GestureDetector(
                        onTap: () => _showDetail(notif),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: isRead ? Colors.grey[50] : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border(left: BorderSide(color: borderColor, width: 4)),
                            boxShadow: isRead ? [] : [
                              BoxShadow(color: borderColor.withValues(alpha: 0.15), blurRadius: 8, offset: const Offset(0, 2)),
                            ],
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Type icon
                              Container(
                                width: 40, height: 40,
                                decoration: BoxDecoration(
                                  color: style.color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(style.emoji, style: const TextStyle(fontSize: 20)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              // Content
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      notif.title,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold, fontSize: 14,
                                        color: isRead ? Colors.grey[600] : Colors.black87,
                                      ),
                                      maxLines: 2, overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      notif.body,
                                      style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                                      maxLines: 2, overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: borderColor.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            (notif.priority).toUpperCase(),
                                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: borderColor),
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          _timeAgo(notif.time),
                                          style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              // Unread indicator
                              if (!isRead)
                                Container(
                                  width: 8, height: 8,
                                  margin: const EdgeInsets.only(top: 4, left: 6),
                                  decoration: const BoxDecoration(
                                    color: Colors.blue, shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

/// Helper class for notification styling
class _NotifStyle {
  final String emoji;
  final Color color;
  _NotifStyle(this.emoji, this.color);
}
