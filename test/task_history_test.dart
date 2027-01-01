import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:informatik_projekt/models/task.dart';
import 'package:informatik_projekt/screens/tasks/tasks_screen.dart';
import 'package:informatik_projekt/services/task_store.dart';

import 'fake_task_api.dart';

void main() {
  Future<FakeTaskApi> open(
    WidgetTester tester,
    List<Task> tasks, {
    String? failWith,
  }) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeTaskApi(tasks)..failWith = failWith;
    TaskStore.instance.resetForTest(api);
    await tester.pumpWidget(const MaterialApp(home: TasksScreen()));
    await tester.pumpAndSettle();
    return api;
  }

  Future<void> swipe(WidgetTester tester, String title, double dx) async {
    await tester.drag(find.text(title), Offset(dx, 0));
    await tester.pumpAndSettle();
  }

  FilledButton confirmButton(WidgetTester tester) => tester.widget(
    find.ancestor(
      of: find.text('Abhaken & überweisen'),
      matching: find.bySubtype<FilledButton>(),
    ),
  );

  testWidgets('bestätigen nur bei als erledigt gemeldeten Aufgaben', (
    tester,
  ) async {
    final api = await open(tester, [
      testTask('In Arbeit', assigneeId: 'max'),
      testTask(
        'Gemeldet',
        status: TaskStatus.waitingForReview,
        assigneeId: 'max',
      ),
    ]);
    await tester.tap(find.text('Angenommen (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Bestätigen'), findsOneWidget);

    await tester.tap(find.text('In Arbeit'));
    await tester.pumpAndSettle();
    expect(confirmButton(tester).enabled, isFalse);
    await tester.tapAt(const Offset(400, 20));
    await tester.pumpAndSettle();

    // Meldung des Servers, z. B. bei zu wenig Geld: bleibt unbestätigt.
    api.failWith = 'Nicht genügend Guthaben';
    await tester.tap(find.text('Bestätigen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bestätigen & überweisen'));
    await tester.pumpAndSettle();
    expect(find.text('Nicht genügend Guthaben'), findsOneWidget);
    expect(find.text('Angenommen (2)'), findsOneWidget);

    api.failWith = null;
    await tester.tap(find.text('Bestätigen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bestätigen & überweisen'));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'approve Gemeldet');
    expect(find.text('Angenommen (1)'), findsOneWidget);
  });

  testWidgets('beenden, löschen und rückgängig', (tester) async {
    final api = await open(tester, [testTask('Alt', days: -2)]);
    await tester.tap(find.text('Abgelaufen (1)'));
    await tester.pumpAndSettle();

    await swipe(tester, 'Alt', 700);
    expect(api.calls, isEmpty);
    await swipe(tester, 'Alt', -700);
    expect(api.calls, ['end Alt']);
    expect(find.text('Erledigt'), findsOneWidget);

    // Die Meldung mit "Rückgängig" verschwindet von selbst.
    expect(find.text('Rückgängig'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Rückgängig'), findsNothing);

    await swipe(tester, 'Alt', -700);
    expect(api.calls.last, 'delete Alt');
    expect(find.text('Alt'), findsNothing);
    await tester.tap(find.text('Rückgängig'));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'restore Alt');
    expect(find.text('Alt'), findsOneWidget);

    // Fehler beim Beenden: Die Aufgabe bleibt abgelaufen.
    api.failWith = 'Serverfehler';
    await swipe(tester, 'Alt', -700);
    expect(find.text('Serverfehler'), findsOneWidget);
    expect(find.text('Alt'), findsOneWidget);
    expect(find.text('Erledigt'), findsNothing);
  });

  testWidgets('ältere erledigte stehen im Verlauf', (tester) async {
    final now = DateTime.now();
    await open(tester, [
      for (var i = 1; i <= 6; i++)
        testTask(
          'Nr $i',
          status: TaskStatus.done,
          completedAt: now.subtract(Duration(days: i)),
        ),
    ]);
    await tester.tap(find.text('Abgelaufen (5)'));
    await tester.pumpAndSettle();
    expect(find.text('Nr 1'), findsOneWidget);
    expect(find.text('Nr 6'), findsNothing);
    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Nr 6'), findsOneWidget);
    expect(find.text('Nr 1'), findsNothing);
  });

  testWidgets('nach einem Ladefehler erneut versuchen', (tester) async {
    final api = await open(tester, [], failWith: 'Serverfehler');
    expect(find.text('Aufgaben konnten nicht geladen werden.'), findsOneWidget);
    api
      ..failWith = null
      ..tasks = [testTask('Neu')];
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();
    expect(find.text('Angenommen (1)'), findsOneWidget);
  });
}
