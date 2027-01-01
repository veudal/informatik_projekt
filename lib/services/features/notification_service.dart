import 'dart:io';

import 'package:informatik_projekt/services/api_service_base.dart';

import '../../models/app_notification.dart';

mixin NotificationService on ApiServiceBase {
  /// Alle Benachrichtigungen des angemeldeten Benutzers, neueste zuerst.
  Future<List<AppNotification>> getNotifications() async {
    final response = await get(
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
  Future<void> markNotificationRead(String id) {
    return post(
      '/notifications/$id/read',
      error: 'Fehler beim Markieren der Benachrichtigung',
    );
  }

  /// Markiert alle eigenen Benachrichtigungen als gelesen.
  Future<void> markAllNotificationsRead() {
    return post(
      '/notifications/read-all',
      ok: const {HttpStatus.noContent},
      error: 'Fehler beim Markieren der Benachrichtigungen',
    );
  }
}
