part of 'api_service.dart';

/// Aufrufe für Aufgaben und Vorlagen. Eigene Datei, damit [ApiService]
/// übersichtlich bleibt.
class TaskApi extends ApiService {
  Future<List<Task>> getTasks(String familyId) async {
    final response = await get('/tasks/family/$familyId');
    return jsonList(response, 'task').map(Task.fromJson).toList();
  }

  /// Offene Verbindung zum Server: Jedes Ereignis bedeutet, dass sich etwas
  /// an den Aufgaben geändert hat (das erste kommt direkt beim Verbinden).
  /// Endet mit einem Fehler, wenn die Verbindung abbricht.
  Stream<void> taskChanges(String familyId) {
    final client = http.Client();
    late final StreamController<void> controller;
    StreamSubscription<String>? lines;

    Future<void> connect() async {
      try {
        final request = http.Request(
          'GET',
          Uri.parse('${ApiServiceBase.baseUrl}/tasks/family/$familyId/events'),
        )..headers.addAll(await buildAuthHeaders() ?? {});
        final response = await client.send(request);
        if (response.statusCode != HttpStatus.ok) {
          throw ApiException('Keine Live-Verbindung', response.statusCode);
        }
        if (controller.isClosed || !controller.hasListener) return;
        lines = response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            // Der Server meldet sich alle 25 Sekunden; sonst ist sie tot.
            .timeout(const Duration(seconds: 60))
            .listen(
              (line) {
                if (line.startsWith('data:')) controller.add(null);
              },
              onError: controller.addError,
              onDone: controller.close,
              cancelOnError: true,
            );
      } catch (e) {
        if (controller.hasListener) controller.addError(e);
      }
    }

    controller = StreamController<void>(
      onListen: connect,
      onCancel: () {
        lines?.cancel();
        client.close();
      },
    );
    return controller.stream;
  }

  /// Wie [_call], aber mit der Fehlermeldung des Servers.
  Future<http.Response> _taskCall(
    String method,
    String path, [
    Object? body,
  ]) async {
    final response = await _call(method, path, body: body, ok: null);
    if (!const {HttpStatus.ok, HttpStatus.created, HttpStatus.noContent}.contains(response.statusCode)) {
      throw ApiException(
        serverMessage(response) ??
            'Aktion fehlgeschlagen (Status: ${response.statusCode}).',
        response.statusCode,
      );
    }
    return response;
  }

  Future<Task> createTask(Task task) async =>
      Task.fromJson(jsonMap(await _taskCall('POST', '/tasks', task.toJson())));

  Future<Task> updateTask(Task task) async => Task.fromJson(
    jsonMap(await _taskCall('PUT', '/tasks/${task.id}', task.toJson())),
  );

  Future<void> deleteTask(String id) => _taskCall('DELETE', '/tasks/$id');

  /// [action]: accept, done, approve, end, reopen oder restore.
  Future<Task> taskAction(String id, String action) async =>
      Task.fromJson(jsonMap(await _taskCall('POST', '/tasks/$id/$action')));

  Future<List<TaskTemplate>> getTaskTemplates(String familyId) async {
    final response = await _call('GET', '/task-templates/family/$familyId');
    return jsonList(
      response,
      'task template',
    ).map(TaskTemplate.fromJson).toList();
  }

  Future<TaskTemplate> createTaskTemplate(Task task) async =>
      TaskTemplate.fromJson(
        jsonMap(
          await _taskCall('POST', '/task-templates', {
            'title': task.title,
            'description': task.description,
            'rewardCents': task.rewardCents,
            'recurrence': task.repeat.json,
          }),
        ),
      );

  Future<void> deleteTaskTemplate(String id) =>
      _taskCall('DELETE', '/task-templates/$id');

  // Auth request; logs out on 401. ok: null = caller checks status.
  Future<http.Response> _call(
    String method,
    String path, {
    Object? body,
    Set<int>? ok = const {HttpStatus.ok},
    String error = 'HTTP Error',
  }) async {
    return await switch (method) {
      'POST' => post(path, body: body, ok: ok, error: error),
      'PUT' => put(path, body: body, ok: ok, error: error),
      'DELETE' => delete(path, ok: ok, error: error),
      _ => get(path, ok: ok, error: error),
    };
  }
}

/// Anzeigbarer Text zu einem Fehler aus dem [ApiService].
String errorText(Object error) =>
    error is ApiException ? error.message : 'Keine Verbindung zum Server.';
