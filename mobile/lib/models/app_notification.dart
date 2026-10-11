class AppNotification {
  final String id;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final String? actionUrl;
  final bool isRead;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.data = const {},
    this.actionUrl,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
    id: json['id'] as String,
    type: json['type'] as String? ?? 'general',
    title: json['title'] as String? ?? '',
    body: json['body'] as String? ?? '',
    data: Map<String, dynamic>.from(json['data'] as Map? ?? const {}),
    actionUrl: json['action_url'] as String?,
    isRead: json['read'] as bool? ?? (json['read_at'] != null),
    createdAt: DateTime.parse(json['created_at'] as String),
  );
}
