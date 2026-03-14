class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type;
  final String icon;
  final DateTime time;
  final String actionRoute;
  final String priority; // added
  final String? actionText; // added (for kya karein section)
  bool isRead;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.icon,
    required this.time,
    required this.actionRoute,
    this.priority = 'medium',
    this.actionText,
    this.isRead = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'type': type,
    'icon': icon,
    'time': time.toIso8601String(),
    'actionRoute': actionRoute,
    'priority': priority,
    'actionText': actionText,
    'isRead': isRead,
  };
factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
    id: json['id'],
    title: json['title'],
    body: json['body'],
    type: json['type'],
    icon: json['icon'],
    time: DateTime.parse(json['time']),
    actionRoute: json['actionRoute'],
    priority: json['priority'] ?? 'medium',
    actionText: json['actionText'],
    isRead: json['isRead'] ?? false,
  );
}
