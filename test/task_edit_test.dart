import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:intl/date_symbol_data_local.dart';
import 'package:informatik_projekt/models/task.dart';
import 'package:informatik_projekt/screens/tasks/task/task_edit_screen.dart';
import 'package:informatik_projekt/services/task_store.dart';

import 'fake_task_api.dart';

void main() {
  final now = DateTime.now();
  const passedText = 'Die Deadline liegt in der Vergangenheit';
  late FakeTaskApi api;

  setUp(() {
    api = FakeTaskApi([]);
    TaskStore.instance.resetForTest(api);
  });

  Future<void> open(WidgetTester tester, Task task) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: TaskEditScreen(task: task)));
  }

  testWidgets('erledigte Aufgabe mit Kommentar zurückgeben', (tester) async {
    await open(tester, testTask('A', status: TaskStatus.waitingForReview));
    expect(find.text('Änderungen speichern'), findsNothing);
    await tester.enterText(find.byType(TextField).at(2), 'Ecken fehlen');

    // Bei einem Fehler bleibt die Eingabe offen.
    api.failWith = 'Serverfehler';
    await tester.tap(find.text('Aufgabe zurückgeben'));
    await tester.pumpAndSettle();
    expect(find.text('Serverfehler'), findsOneWidget);
    expect(find.text('Ecken fehlen'), findsOneWidget);

    api.failWith = null;
    await tester.tap(find.text('Aufgabe zurückgeben'));
    await tester.pumpAndSettle();
    expect(api.saved.single.returnComment, 'Ecken fehlen');
  });

  testWidgets('Zurückgeben braucht eine neue Deadline', (tester) async {
    await open(
      tester,
      testTask('B', days: -1, status: TaskStatus.waitingForReview),
    );
    await tester.tap(find.text('Aufgabe zurückgeben'));
    await tester.pump();
    expect(find.text(passedText), findsOneWidget);
    expect(api.calls, isEmpty);
  });

  testWidgets('geänderte Deadline in der Vergangenheit geht nicht', (
    tester,
  ) async {
    // Gestern mit Uhrzeit; nach dem Ausschalten ist die Deadline geändert.
    await open(tester, testTask('C', days: -1, hasTime: true));
    expect(find.text(passedText), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(find.text(passedText), findsOneWidget);
    await tester.tap(find.text('Änderungen speichern'));
    await tester.pump();
    expect(api.calls, isEmpty);
  });

  testWidgets('erstellen: heute mit vergangener Uhrzeit geht nicht', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await initializeDateFormatting('de_DE');
    await tester.pumpWidget(const MaterialApp(home: TaskEditScreen()));
    await tester.enterText(find.byType(TextField).first, 'Zu spät');
    await tester.tap(find.text('Deadline'));
    await tester.pumpAndSettle();
    // Der Kalender zeigt auch Tage der Nachbarmonate mit gleicher Zahl.
    final today = find.text('${now.day}');
    await tester.tap(now.day > 15 ? today.last : today.first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    // 00:00 Uhr heute ist immer vorbei.
    final fields = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), '00');
    await tester.enterText(fields.at(1), '00');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text(passedText), findsOneWidget);
    await tester.tap(find.text('Aufgabe erstellen'));
    await tester.pump();
    expect(api.calls, isEmpty);
  });

  testWidgets('Stern speichert sofort als Vorlage und entfernt sie wieder', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: TaskEditScreen()));
    final store = TaskStore.instance;

    // Ohne Titel geht es nicht.
    await tester.tap(find.byIcon(Icons.star_border_rounded));
    await tester.pumpAndSettle();
    expect(api.calls, isEmpty);

    await tester.enterText(find.byType(TextField).first, 'Müll');
    api.failWith = 'Serverfehler';
    await tester.tap(find.byIcon(Icons.star_border_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Serverfehler'), findsOneWidget);
    expect(find.byIcon(Icons.star_border_rounded), findsOneWidget);

    api.failWith = null;
    await tester.tap(find.byIcon(Icons.star_border_rounded));
    await tester.pumpAndSettle();
    expect(store.templates.single.title, 'Müll');

    // Die Vorlage steht sofort in der Liste.
    await tester.tap(find.byTooltip('Vorlage wählen'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Müll'), findsOneWidget);
    await tester.tapAt(const Offset(500, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.star_rounded));
    await tester.pumpAndSettle();
    expect(store.templates, isEmpty);
    expect(find.byIcon(Icons.star_border_rounded), findsOneWidget);
  });

  testWidgets('Änderungen nach dem Stern landen auch in der Vorlage', (
    tester,
  ) async {
    await open(tester, testTask('D'));
    await tester.tap(find.byIcon(Icons.star_border_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    await tester.tap(find.text('Änderungen speichern'));
    await tester.pumpAndSettle();
    expect(TaskStore.instance.templates.single.rewardCents, 150);
  });

  test('Aufgabe wird vom und für das Backend richtig übersetzt', () {
    final task = Task.fromJson({
      'id': '1',
      'title': 'Müll',
      'description': null,
      'assignedTo': 'lena',
      'rewardCents': 150,
      'dueDate': '2026-12-24',
      'dueTime': '18:05:00',
      'recurrence': 'weekly',
      'status': 'done',
      'archived': false,
      'createdAt': '2026-12-19T10:00:00Z',
    });
    expect(task.status, TaskStatus.waitingForReview);
    expect(task.deadline, DateTime(2026, 12, 24, 18, 5));
    expect(task.repeat, TaskRepeat.weekly);
    final json = task.toJson();
    expect(json['dueDate'], '2026-12-24');
    expect(json['dueTime'], '18:05:00');
    expect(json['recurrence'], 'weekly');
  });
}
