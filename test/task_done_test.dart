import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:informatik_projekt/models/task.dart';
import 'package:informatik_projekt/screens/tasks/tasks_screen.dart';
import 'package:informatik_projekt/services/task_store.dart';

import 'fake_task_api.dart';

void main() {
  const doneText = 'Als erledigt melden';

  Future<FakeTaskApi> open(
    WidgetTester tester,
    List<Task> tasks, {
    String? role = 'admin',
  }) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeTaskApi(tasks)..role = role;
    TaskStore.instance.resetForTest(api);
    await tester.pumpWidget(const MaterialApp(home: TasksScreen()));
    await tester.pumpAndSettle();
    return api;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('eigene angenommene Aufgabe als erledigt melden', (tester) async {
    final api = await open(tester, [testTask('Müll')]);
    await tap(tester, find.text('Angenommen (1)'));
    await tap(tester, find.text(doneText));

    expect(api.calls, ['done Müll']);
    expect(find.text('Lena hat die Aufgabe erledigt'), findsOneWidget);
    expect(find.text(doneText), findsNothing);
  });

  testWidgets('in den Details als erledigt melden', (tester) async {
    final api = await open(tester, [testTask('Müll')]);
    await tap(tester, find.text('Angenommen (1)'));
    await tap(tester, find.text('Müll'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(doneText),
      ),
    );
    expect(api.calls, ['done Müll']);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('Eltern bestätigen alles außer der eigenen Arbeit', (
    tester,
  ) async {
    await open(tester, [
      for (final worker in ['lena', 'max'])
        testTask(
          'Von $worker',
          status: TaskStatus.waitingForReview,
          assigneeId: worker,
          createdBy: 'papa',
        ),
    ]);
    await tap(tester, find.text('Angenommen (2)'));
    expect(find.text('Bestätigen'), findsOneWidget);
    await tap(tester, find.text('Von lena'));
    expect(find.text('Abhaken & überweisen'), findsNothing);
  });

  testWidgets('Kinder können nicht bestätigen', (tester) async {
    await open(tester, [
      testTask(
        'Von Max',
        status: TaskStatus.waitingForReview,
        assigneeId: 'max',
      ),
    ], role: 'passive');
    await tap(tester, find.text('Angenommen (1)'));
    expect(find.text('Bestätigen'), findsNothing);
    await tap(tester, find.text('Von Max'));
    expect(find.text('Abhaken & überweisen'), findsNothing);
  });

  testWidgets('fremde und abgelaufene Aufgaben kann man nicht melden', (
    tester,
  ) async {
    await open(tester, [
      testTask('Von Max', assigneeId: 'max'),
      testTask('Alt', days: -2),
    ]);
    await tap(tester, find.text('Angenommen (1)'));
    expect(find.text('Von Max'), findsOneWidget);
    expect(find.text(doneText), findsNothing);
    await tap(tester, find.text('Abgelaufen (1)'));
    expect(find.text('Alt'), findsOneWidget);
    expect(find.text(doneText), findsNothing);
  });

  testWidgets('Änderungen anderer erscheinen sofort', (tester) async {
    final api = await open(tester, [
      testTask('Müll', status: TaskStatus.open, assigneeId: null),
    ]);
    expect(find.text('Offen (1)'), findsOneWidget);

    // Max nimmt die Aufgabe auf seinem Gerät an, der Server meldet es.
    api.tasks = [testTask('Müll', assigneeId: 'max')];
    api.connections.single.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Offen (0)'), findsOneWidget);
    await tap(tester, find.text('Angenommen (1)'));
    expect(find.textContaining('Max'), findsOneWidget);

    // Bei einem Fehler bleibt der letzte Stand stehen.
    api.failWith = 'Serverfehler';
    api.connections.single.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Müll'), findsOneWidget);
  });

  testWidgets('verbindet sich nach einem Abbruch neu', (tester) async {
    final api = await open(tester, [testTask('Müll')]);
    api.connections.single.addError('weg');
    await tester.pump();
    api.tasks = [];
    await tester.pump(TaskStore.reconnectDelay);
    await tester.pumpAndSettle();
    expect(api.connections, hasLength(2));
    expect(find.text('Angenommen (0)'), findsOneWidget);

    // Ohne die Liste (z. B. abgemeldet) bleibt keine Verbindung offen.
    await tester.pumpWidget(const SizedBox());
    expect(api.connections.last.hasListener, isFalse);
  });

  testWidgets('neue Mitglieder gelten nicht als ehemalige', (tester) async {
    final api = await open(tester, [
      testTask('Müll', status: TaskStatus.open, assigneeId: null),
    ]);
    api
      ..joinedLater = {'neu': 'Nina'}
      ..tasks = [
        testTask('Müll', assigneeId: 'neu'),
        testTask('Alt', assigneeId: 'weg'),
      ];
    api.connections.single.add(null);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Angenommen (2)'));
    expect(find.textContaining('Nina'), findsOneWidget);
    expect(find.textContaining('Ehemaliges Mitglied'), findsOneWidget);

    // Wer wirklich weg ist, wird nicht bei jedem Signal neu gesucht.
    api.connections.single.add(null);
    await tester.pumpAndSettle();
    expect(api.freshNameCalls, 1);
  });
}
