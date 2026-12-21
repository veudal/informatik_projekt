import 'package:informatik_projekt/services/api_service_base.dart';

import '../../models/app_notification.dart';

mixin NotificationService on ApiServiceBase {
  /// Alle Benachrichtigungen des angemeldeten Benutzers, neueste zuerst.
  Future<List<AppNotification>> getNotifications() async {
    final response = await call(
      'GET',
      '/notifications',
      error: 'Fehler beim Laden der Benachrichtigungen',
    );
    return jsonList(
      response,
      'notification',
      lenient: true,
    ).map(AppNotification.fromJson).toList();
  }

  /// Markiert eine Benachrichtigung als gelesen (beim Öffnen).
  Future<void> markNotificationRead(String id) => call(
    'POST',
    '/notifications/$id/read',
    error: 'Fehler beim Markieren der Benachrichtigung',
  );
}
