import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:informatik_projekt/services/api_service.dart';

/// Echter Service, nur ohne gespeicherten Login.
class _LoggedInApi extends TaskApi {
  @override
  Future<Map<String, String>?> buildAuthHeaders([
    bool jsonContentType = false,
  ]) async => {'Authorization': 'Bearer test'};
}

void main() {
  test('Löschen schickt DELETE an den Server', () async {
    final requests = <String>[];
    final client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      return http.Response('', 204);
    });

    await http.runWithClient(() async {
      await _LoggedInApi().deleteTask('1');
      await _LoggedInApi().deleteTaskTemplate('2');
    }, () => client);

    expect(requests, ['DELETE /api/tasks/1', 'DELETE /api/task-templates/2']);
  });
}
