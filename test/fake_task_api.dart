import 'package:informatik_projekt/models/family.dart';
import 'package:informatik_projekt/models/task.dart';
import 'package:informatik_projekt/services/api_service.dart';
import 'package:informatik_projekt/services/exceptions/api_exception.dart';

/// Ersetzt das Backend in den Tests und merkt sich die Aufrufe.
class FakeTaskApi extends TaskApi {
  FakeTaskApi(this.tasks);

  List<Task> tasks;
  final calls = <String>[];
  final saved = <Task>[];

  /// Gesetzt: Alle Änderungen schlagen mit dieser Meldung fehl.
  String? failWith;

  void _call(String call) {
    calls.add(call);
    if (failWith != null) throw ApiException(failWith!, 400);
  }

  @override
  Future<Family?> getFamily() async => Family.fromJson({
    'id': 'f1',
    'name': 'Test',
    'description': '',
    'createdAt': '2026-01-01T00:00:00Z',
  });

  @override
  Future<Map<String, String>> getFamilyMemberNames(String familyId) async => {
    'lena': 'Lena',
  };

  @override
  Future<List<Task>> getTasks(String familyId) async {
    if (failWith != null) throw ApiException(failWith!, 500);
    return [...tasks];
  }

  @override
  Future<List<TaskTemplate>> getTaskTemplates(String familyId) async => [];

  @override
  Future<TaskTemplate> createTaskTemplate(Task task) async {
    _call('template ${task.title}');
    return TaskTemplate(
      id: 'v${calls.length}',
      title: task.title,
      description: task.description,
      rewardCents: task.rewardCents,
      repeat: task.repeat,
    );
  }

  @override
  Future<void> deleteTaskTemplate(String id) async =>
      _call('delete template $id');

  @override
  Future<Task> createTask(Task task) async {
    _call('create');
    saved.add(task);
    return task;
  }

  @override
  Future<Task> updateTask(Task task) async {
    _call('update ${task.id}');
    saved.add(task);
    return task;
  }

  @override
  Future<void> deleteTask(String id) async => _call('delete $id');

  @override
  Future<Task> taskAction(String id, String action) async {
    _call('$action $id');
    final task = tasks.firstWhere((t) => t.id == id);
    return switch (action) {
      'end' => task.copyWith(archived: true, completedAt: DateTime.now()),
      'approve' => task.copyWith(
        status: TaskStatus.done,
        completedAt: DateTime.now(),
      ),
      _ => task,
    };
  }
}

Task testTask(
  String title, {
  int days = 3,
  TaskStatus status = TaskStatus.accepted,
  DateTime? completedAt,
  bool hasTime = false,
}) {
  final now = DateTime.now();
  return Task(
    id: title,
    title: title,
    assigneeId: 'lena',
    rewardCents: 100,
    deadline: DateTime(now.year, now.month, now.day + days, hasTime ? 18 : 0),
    hasTime: hasTime,
    status: status,
    completedAt: completedAt,
  );
}
