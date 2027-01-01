import 'dart:async';
import 'dart:convert';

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
  String? _myId;
  bool _isParent = false;
  bool _isLoading = false;
  String? _error;

  /// Letzte Anfrage; die nächste wartet darauf. So kann z. B. "Rückgängig"
  /// das Löschen nicht überholen.
  Future<void>? _queue;

  /// Laufende Anfragen und ein Zähler aller bisherigen, siehe [refresh].
  int _pending = 0;
  int _version = 0;
  bool _refreshing = false;
  bool _refreshAgain = false;

  /// Live-Verbindung, siehe [watch].
  static const reconnectDelay = Duration(seconds: 10);
  bool _watching = false;
  StreamSubscription<void>? _changes;
  Timer? _reconnect;

  /// Wirklich ausgetreten: Ihre Namen werden nicht immer wieder gesucht.
  final _formerMembers = <String>{};

  List<Task> get tasks => List.unmodifiable(_tasks);
  List<TaskTemplate> get templates => List.unmodifiable(_templates);

  /// User-ID -> Name der Familienmitglieder.
  Map<String, String> get members => Map.unmodifiable(_members);

  /// Name zu [assigneeId]; null = für jeden offen.
  String nameOf(String? assigneeId) => assigneeId == null
      ? 'Jeder'
      : _members[assigneeId] ?? 'Ehemaliges Mitglied';

  /// Ist die Aufgabe dem angemeldeten Benutzer zugewiesen?
  bool isMine(Task task) => _myId != null && task.assigneeId == _myId;

  /// Annehmen kann jeder außer dem Ersteller.
  bool canAccept(Task task, DateTime now) =>
      task.canAccept(now) && !(_myId != null && task.createdBy == _myId);

  /// Bestätigen können alle Eltern, nur nicht ihre eigene Arbeit.
  bool canApprove(Task task) => _isParent && !isMine(task);

  /// Wem die Aufgabe zugewiesen werden kann: allen außer dem Ersteller
  /// (bei einer neuen Aufgabe [task] = null ist das der Benutzer selbst).
  Map<String, String> assignable(Task? task) => {
    for (final m in _members.entries)
      if (m.key != (task?.createdBy ?? _myId)) m.key: m.value,
  };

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
    _version++;
    _pending++;
    final previous = _queue;
    final result = previous == null
        ? request()
        : previous.then((_) => request());
    _queue = result
        .then((_) {}, onError: (_) {})
        .whenComplete(() {
          _pending--;
          if (_pending == 0 && _refreshAgain) refresh();
        });
    return result;
  }

  /// Frischer Zustand für Tests, ohne echtes Backend.
  @visibleForTesting
  void resetForTest(TaskApi api) {
    clear();
    _api = api;
    _queue = null;
    _pending = 0;
  }

  /// Vergisst alle Daten, z. B. bevor ein anderer Benutzer seine lädt.
  void clear() {
    _version++;
    _disconnect();
    _formerMembers.clear();
    _tasks = [];
    _templates = [];
    _members = {};
    _familyId = null;
    _myId = null;
    _isParent = false;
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
          final (tasks, templates, members, me) = await (
            _api.getTasks(family.id),
            _api.getTaskTemplates(family.id),
            _api.getFamilyMemberNames(family.id),
            _api.getMe(),
          ).wait;
          _familyId = family.id;
          _tasks = tasks;
          _templates = templates;
          _members = await _membersFor(family.id, tasks, members);
          _myId = me['id']?.toString();
          _isParent = me['role'] == 'admin';
          if (_changes == null) _connect();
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

  /// Hält eine Verbindung zum Server, der jede Änderung sofort meldet.
  void watch() {
    _watching = true;
    _connect();
  }

  void unwatch() {
    _watching = false;
    _disconnect();
  }

  void _connect() {
    _disconnect();
    final familyId = _familyId;
    // Ohne Familie verbindet sich [load], sobald sie bekannt ist.
    if (!_watching || familyId == null) return;
    _changes = _api
        .taskChanges(familyId)
        .listen(
          (_) => refresh(),
          onError: (_) => _reconnectLater(),
          onDone: _reconnectLater,
          cancelOnError: true,
        );
  }

  void _disconnect() {
    _reconnect?.cancel();
    _changes?.cancel();
    _changes = null;
  }

  /// Verbindung weg: später neu verbinden. Bis das klappt, wird dabei
  /// wenigstens die Liste nachgeladen.
  void _reconnectLater() {
    _disconnect();
    _reconnect = Timer(reconnectDelay, () {
      _connect();
      refresh();
    });
  }

  /// Holt still Änderungen der anderen Familienmitglieder. Bei einem Fehler
  /// bleibt der letzte Stand stehen.
  Future<void> refresh() async {
    // Läuft gerade etwas, wird danach geladen: Kein Signal geht verloren.
    _refreshAgain = true;
    if (_refreshing) return;
    _refreshing = true;
    try {
      while (_refreshAgain && _pending == 0) {
        final familyId = _familyId;
        if (familyId == null) return;
        _refreshAgain = false;
        final version = _version;
        final tasks = await _api.getTasks(familyId);
        final members = await _membersFor(familyId, tasks, _members);
        if (version != _version) {
          // Inzwischen selbst etwas geändert: Die Antwort ist schon veraltet.
          _refreshAgain = true;
          continue;
        }
        if (identical(members, _members) &&
            _fingerprint(tasks) == _fingerprint(_tasks)) {
          continue;
        }
        _tasks = tasks;
        _members = members;
        notifyListeners();
      }
    } catch (_) {
      // Keine Verbindung: Der letzte Stand bleibt stehen.
    } finally {
      _refreshing = false;
    }
  }

  /// [known], oder frisch geladene Namen, wenn eine Aufgabe jemandem gehört,
  /// der noch nicht dabei ist (z. B. gerade erst der Familie beigetreten).
  Future<Map<String, String>> _membersFor(
    String familyId,
    List<Task> tasks,
    Map<String, String> known,
  ) async {
    Set<String> unknown(Map<String, String> names) => {
      for (final t in tasks)
        if (t.assigneeId != null && !names.containsKey(t.assigneeId))
          t.assigneeId!,
    };
    if (unknown(known).difference(_formerMembers).isEmpty) return known;
    final names = await _api.getFamilyMemberNames(familyId, fresh: true);
    _formerMembers.addAll(unknown(names));
    return names;
  }

  /// Gleicher Text = gleicher Stand, unabhängig von der Reihenfolge.
  static String _fingerprint(List<Task> tasks) => (tasks
      .map((t) => '${t.id} ${t.status} ${t.archived} ${jsonEncode(t.toJson())}')
      .toList()
    ..sort()).join('\n');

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

  /// Der angemeldete Benutzer nimmt eine offene Aufgabe an. Das darf jedes
  /// Familienmitglied außer dem Ersteller.
  Future<void> accept(Task task) => _memberAction(task, 'accept');

  /// Die zugewiesene Person meldet die Aufgabe als erledigt. Danach müssen
  /// die Eltern sie bestätigen.
  Future<void> markDone(Task task) => _memberAction(task, 'done');

  Future<void> _memberAction(Task task, String action) async {
    try {
      await _enqueue(() async => _put(await _api.taskAction(task.id, action)));
    } catch (_) {
      // Vielleicht war jemand schneller: aktuellen Stand zeigen.
      await load();
      rethrow;
    }
  }

  /// Ein Elternteil bestätigt die Aufgabe, der Server überweist die Belohnung.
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
