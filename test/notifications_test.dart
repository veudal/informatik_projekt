import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:informatik_projekt/models/app_notification.dart';
import 'package:informatik_projekt/screens/notifications/notifications_screen.dart';
import 'package:informatik_projekt/services/api_service.dart';

class _FakeApi extends ApiService {
  bool fail = false;
  int calls = 0;

  @override
  Future<List<AppNotification>> getNotifications() async => [
    for (final id in ['1', '2'])
      AppNotification.fromJson({
        'id': id,
        'title': 'Max hat „Müll $id“ angenommen',
        'body': 'Text',
        'createdAt': '2027-01-01T10:00:00Z',
      }),
  ];

  @override
  Future<void> markAllNotificationsRead() async {
    calls++;
    if (fail) throw Exception('weg');
  }
}

void main() {
  testWidgets('alle als gelesen markieren', (tester) async {
    final api = _FakeApi()..fail = true;
    final unread = ValueNotifier(0);
    await tester.pumpWidget(
      MaterialApp(home: NotificationsScreen(api: api, unreadCount: unread)),
    );
    await tester.pumpAndSettle();
    expect(unread.value, 2);

    // Klappt es nicht, bleiben sie ungelesen.
    await tester.tap(find.text('Alle gelesen'));
    await tester.pumpAndSettle();
    expect(unread.value, 2);

    api.fail = false;
    await tester.tap(find.text('Alle gelesen'));
    await tester.pumpAndSettle();
    expect(api.calls, 2);
    expect(unread.value, 0);
    expect(find.text('Alle gelesen'), findsNothing);
    expect(find.text('Keine ungelesenen Benachrichtigungen'), findsOneWidget);
  });
}
