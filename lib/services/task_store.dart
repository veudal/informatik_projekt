import 'package:flutter/foundation.dart';

import '../models/task.dart';
import 'api_service.dart';

/// Aufgaben und Vorlagen der Familie, geladen aus dem Backend.
///
/// Aufgabenliste, Verlauf und Kalender teilen sich diese Daten. Alle Methoden
/// werfen bei Fehlern eine Exception mit einer anzeigbaren Meldung.
class TaskStore extends ChangeNotifier {
  TaskStore._();

  static final TaskStore instance = TaskStore._();

  TaskApi _api = TaskApi();

  List<Task> _tasks = [];
  List<TaskTemplate> _templates = [];
  Map<String, String> _members = {};
  String? _familyId;
  bool _isLoading = false;
  String? _error;

  /// Letzte Anfrage; die nächste wartet darauf. So kann z. B. "Rückgängig"
  /// das Löschen nicht überholen.
  Future<void>? _queue;

  List<Task> get tasks => List.unmodifiable(_tasks);
  List<TaskTemplate> get templates => List.unmodifiable(_templates);

  /// User-ID -> Name der Familienmitglieder.
  Map<String, String> get members => Map.unmodifiable(_members);

  /// Name zu [assigneeId]; null = für jeden offen.
  String nameOf(String? assigneeId) => assigneeId == null
      ? 'Jeder'
      : _members[assigneeId] ?? 'Ehemaliges Mitglied';

  bool get isLoading => _isLoading;
  String? get error => _error;

  /// So viele abgeschlossene Aufgaben stehen unter "Erledigt",
  /// ältere nur noch im Verlauf.
  static const maxRecentFinished = 5;

  /// Abgeschlossene Aufgaben, zuletzt abgeschlossene zuerst.
  List<Task> get _finished => _tasks.where((t) => t.isFinished).toList()
    ..sort(
      (a, b) => (b.completedAt ?? b.dueAt).compareTo(a.completedAt ?? a.dueAt),
    );

  List<Task> get recentFinished => _finished.take(maxRecentFinished).toList();
  List<Task> get history => _finished.skip(maxRecentFinished).toList();

  Future<T> _enqueue<T>(Future<T> Function() request) {
    final previous = _queue;
    final result = previous == null
        ? request()
        : previous.then((_) => request());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Frischer Zustand für Tests, ohne echtes Backend.
  @visibleForTesting
  void resetForTest(TaskApi api) {
    clear();
    _api = api;
    _queue = null;
  }

  /// Vergisst alle Daten, z. B. bevor ein anderer Benutzer seine lädt.
  void clear() {
    _tasks = [];
    _templates = [];
    _members = {};
    _familyId = null;
    _error = null;
  }

  /// Lädt alles neu. Fehler stehen danach in [error].
  Future<void> load() {
    _isLoading = true;
    return _enqueue(() async {
      try {
        final family = await _api.getFamily();
        if (family?.id != _familyId) clear();
        if (family != null) {
          final (tasks, templates, members) = await (
            _api.getTasks(family.id),
            _api.getTaskTemplates(family.id),
            _api.getFamilyMemberNames(family.id),
          ).wait;
          _familyId = family.id;
          _tasks = tasks;
          _templates = templates;
          _members = members;
        }
        _error = null;
      } catch (_) {
        _error = 'Aufgaben konnten nicht geladen werden.';
      } finally {
        _isLoading = false;
        notifyListeners();
      }
    });
  }

  void _put(Task task) {
    final index = _tasks.indexWhere((t) => t.id == task.id);
    index == -1 ? _tasks.add(task) : _tasks[index] = task;
    notifyListeners();
  }

  void _remove(String id) {
    _tasks.removeWhere((t) => t.id == id);
    notifyListeners();
  }

  /// Legt eine neue Aufgabe an (leere ID) oder speichert eine geänderte.
  /// Eine als erledigt gemeldete geht dabei an das Kind zurück.
  Future<void> save(Task task) => _enqueue(
    () async => _put(
      task.id.isEmpty
          ? await _api.createTask(task)
          : await _api.updateTask(task),
    ),
  );

  /// Verschwindet sofort aus der Liste und kommt bei einem Fehler zurück.
  Future<void> delete(Task task) {
    _remove(task.id);
    return _enqueue(() async {
      try {
        await _api.deleteTask(task.id);
        _remove(task.id);
      } catch (_) {
        // Als Kopie: Die Liste erkennt sie als neuen Eintrag, denn die
        // weggewischte Karte darf nicht wieder auftauchen.
        _put(task.copyWith());
        rethrow;
      }
    });
  }

  /// Macht [delete] rückgängig.
  Future<void> restore(Task task) =>
      _enqueue(() async => _put(await _api.taskAction(task.id, 'restore')));

  /// Beendet eine abgelaufene Aufgabe: Sie steht dann unter "Erledigt".
  Future<void> end(Task task) {
    _put(task.copyWith(archived: true, completedAt: DateTime.now()));
    return _enqueue(() async {
      try {
        _put(await _api.taskAction(task.id, 'end'));
      } catch (_) {
        // Als Kopie: Die Liste erkennt sie als neuen Eintrag, denn die
        // weggewischte Karte darf nicht wieder auftauchen.
        _put(task.copyWith());
        rethrow;
      }
    });
  }

  /// Macht [end] rückgängig.
  Future<void> reopen(Task task) =>
      _enqueue(() async => _put(await _api.taskAction(task.id, 'reopen')));

  /// Eltern bestätigen die Aufgabe, der Server überweist die Belohnung.
  Future<void> approve(Task task) async {
    await _enqueue(() async => _put(await _api.taskAction(task.id, 'approve')));
    // Bei wiederkehrenden Aufgaben hat der Server den nächsten Termin angelegt.
    if (task.repeat != TaskRepeat.once) await load();
  }

  Future<TaskTemplate> addTemplate(Task task) => _enqueue(() async {
    final template = await _api.createTaskTemplate(task);
    _templates.add(template);
    notifyListeners();
    return template;
  });

  Future<void> removeTemplate(String id) => _enqueue(() async {
    await _api.deleteTaskTemplate(id);
    _templates.removeWhere((t) => t.id == id);
    notifyListeners();
  });

  /// Vorlage mit diesem Titel, falls es schon eine gibt.
  TaskTemplate? templateFor(String title) => _templates
      .where((t) => t.title.trim().toLowerCase() == title.trim().toLowerCase())
      .firstOrNull;
}
