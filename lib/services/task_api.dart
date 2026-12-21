part of 'api_service.dart';

/// Aufrufe für Aufgaben und Vorlagen. Eigene Datei, damit [ApiService]
/// übersichtlich bleibt.
class TaskApi extends ApiService {
  Future<List<Task>> getTasks(String familyId) async {
    final response = await _call('GET', '/tasks/family/$familyId');
    return _jsonList(response, 'task').map(Task.fromJson).toList();
  }

  /// Wie [_call], aber mit der Fehlermeldung des Servers.
  Future<http.Response> _taskCall(
    String method,
    String path, [
    Object? body,
  ]) async {
    final response = await _call(method, path, body: body, ok: null);
    if (!const {200, 201, 204}.contains(response.statusCode)) {
      throw ApiException(
        _serverMessage(response) ??
            'Aktion fehlgeschlagen (Status: ${response.statusCode}).',
        response.statusCode,
      );
    }
    return response;
  }

  Future<Task> createTask(Task task) async =>
      Task.fromJson(_jsonMap(await _taskCall('POST', '/tasks', task.toJson())));

  Future<Task> updateTask(Task task) async => Task.fromJson(
    _jsonMap(await _taskCall('PUT', '/tasks/${task.id}', task.toJson())),
  );

  Future<void> deleteTask(String id) => _taskCall('DELETE', '/tasks/$id');

  /// [action]: approve, end, reopen oder restore.
  Future<Task> taskAction(String id, String action) async =>
      Task.fromJson(_jsonMap(await _taskCall('POST', '/tasks/$id/$action')));

  Future<List<TaskTemplate>> getTaskTemplates(String familyId) async {
    final response = await _call('GET', '/task-templates/family/$familyId');
    return _jsonList(
      response,
      'task template',
    ).map(TaskTemplate.fromJson).toList();
  }

  Future<TaskTemplate> createTaskTemplate(Task task) async =>
      TaskTemplate.fromJson(
        _jsonMap(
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
}

/// Anzeigbarer Text zu einem Fehler aus dem [ApiService].
String errorText(Object error) =>
    error is ApiException ? error.message : 'Keine Verbindung zum Server.';
