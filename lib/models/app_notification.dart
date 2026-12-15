/// Eine Benachrichtigung des angemeldeten Benutzers.
class AppNotification {
  final String id;
  final String title;
  final String body;
  final DateTime? createdAt;
  final DateTime? readAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    this.createdAt,
    this.readAt,
  });

  bool get isRead => readAt != null;

  AppNotification markedAsRead() => AppNotification(
    id: id,
    title: title,
    body: body,
    createdAt: createdAt,
    readAt: readAt ?? DateTime.now(),
  );

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    DateTime? date(Object? value) =>
        value != null ? DateTime.tryParse(value.toString())?.toLocal() : null;
    return AppNotification(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      createdAt: date(json['createdAt']),
      readAt: date(json['readAt']),
    );
  }
}
