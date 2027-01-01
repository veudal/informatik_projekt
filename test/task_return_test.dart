import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:intl/date_symbol_data_local.dart';
import 'package:informatik_projekt/models/task.dart';
import 'package:informatik_projekt/screens/tasks/tasks_screen.dart';
import 'package:informatik_projekt/services/task_store.dart';

import 'fake_task_api.dart';

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Öffnet die Details einer von Max gemeldeten Aufgabe.
  Future<FakeTaskApi> openDetails(
    WidgetTester tester, {
    int days = 3,
    String assigneeId = 'max',
  }) async {
    await initializeDateFormatting('de_DE');
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeTaskApi([
      testTask(
        'Müll',
        days: days,
        status: TaskStatus.waitingForReview,
        assigneeId: assigneeId,
      ),
    ]);
    TaskStore.instance.resetForTest(api);
    await tester.pumpWidget(const MaterialApp(home: TasksScreen()));
    await tester.pumpAndSettle();
    final filter = days < 0 ? 'Abgelaufen (1)' : 'Angenommen (1)';
    await tap(tester, find.text(filter));
    await tap(tester, find.text('Müll'));
    return api;
  }

  testWidgets('zurückgeben ändert nur den Kommentar', (tester) async {
    final api = await openDetails(tester);
    expect(find.text('Bearbeiten'), findsNothing);
    await tap(tester, find.text('Zurückgeben'));

    // Titel und Belohnung sind nur Text, eingeben kann man nur den Kommentar.
    expect(find.text('Müll'), findsOneWidget);
    expect(find.text('Max · 1,00 €'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Ecken fehlen');

    // Bei einem Fehler bleibt die Eingabe offen.
    api.failWith = 'Serverfehler';
    await tap(tester, find.text('An Max zurückgeben'));
    expect(find.text('Serverfehler'), findsOneWidget);
    expect(find.text('Ecken fehlen'), findsOneWidget);

    api.failWith = null;
    await tap(tester, find.text('An Max zurückgeben'));
    final saved = api.saved.single;
    expect(saved.returnComment, 'Ecken fehlen');
    expect(saved.title, 'Müll');
    expect(saved.rewardCents, 100);
    expect(saved.assigneeId, 'max');
  });

  testWidgets('abgelaufene brauchen eine neue Deadline', (tester) async {
    final api = await openDetails(tester, days: -1);
    await tap(tester, find.text('Zurückgeben'));
    await tap(tester, find.text('An Max zurückgeben'));
    expect(api.saved, isEmpty);

    await tap(tester, find.text('Deadline'));
    // Der Kalender zeigt auch Tage der Nachbarmonate mit gleicher Zahl.
    final now = DateTime.now();
    final today = find.text('${now.day}');
    await tap(tester, now.day > 15 ? today.last : today.first);
    await tap(tester, find.text('An Max zurückgeben'));
    expect(DateUtils.isSameDay(api.saved.single.deadline, now), isTrue);
  });

  testWidgets('die eigene Arbeit gibt man sich nicht selbst zurück', (
    tester,
  ) async {
    await openDetails(tester, assigneeId: 'lena');
    expect(find.text('Zurückgeben'), findsNothing);
    expect(find.text('Bearbeiten'), findsNothing);
  });
}
