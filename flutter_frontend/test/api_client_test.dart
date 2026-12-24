import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_frontend/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemoryTokenStorage implements CampusTokenStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  test(
    'login exchanges email credentials and loads the staff profile',
    () async {
      final storage = MemoryTokenStorage();
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/token/') {
          expect(jsonDecode(request.body), {
            'email': 'head@example.com',
            'password': 'password',
          });
          return http.Response(
            jsonEncode({'access': 'access-token', 'refresh': 'refresh-token'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        expect(request.url.path, '/api/me/');
        expect(request.headers['authorization'], 'Bearer access-token');
        return http.Response(
          jsonEncode({
            'user_id': 17,
            'name': 'Chapter Head',
            'email': 'head@example.com',
            'role': 'CHAPTER_HEAD',
            'chapter_id': 2,
            'chapter_name': 'IEEE',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final api = HttpCampusApiClient(
        baseUri: Uri.parse('https://api.example/api/'),
        client: client,
        storage: storage,
      );

      final profile = await api.login('head@example.com', 'password');

      expect(profile['role'], 'CHAPTER_HEAD');
      expect(storage.values['clic.access_token'], 'access-token');
      expect(storage.values['clic.refresh_token'], 'refresh-token');
      expect(requests.map((request) => request.url.path), [
        '/api/token/',
        '/api/me/',
      ]);
    },
  );

  test(
    'expired access token refreshes once and retries the API request',
    () async {
      final storage = MemoryTokenStorage()
        ..values['clic.access_token'] = 'expired-access'
        ..values['clic.refresh_token'] = 'old-refresh';
      final client = MockClient((request) async {
        if (request.url.path == '/api/events/' &&
            request.headers['authorization'] == 'Bearer expired-access') {
          return http.Response(
            jsonEncode({'detail': 'Token is invalid or expired'}),
            401,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/token/refresh/') {
          expect(jsonDecode(request.body), {'refresh': 'old-refresh'});
          return http.Response(
            jsonEncode({'access': 'new-access', 'refresh': 'new-refresh'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        expect(request.url.path, '/api/events/');
        expect(request.headers['authorization'], 'Bearer new-access');
        return http.Response('[]', 200);
      });
      final api = HttpCampusApiClient(
        baseUri: Uri.parse('https://api.example/api/'),
        client: client,
        storage: storage,
      );

      expect(await api.listEvents(), isEmpty);
      expect(storage.values['clic.access_token'], 'new-access');
      expect(storage.values['clic.refresh_token'], 'new-refresh');
    },
  );

  test(
    'expired refresh token is cleared and the authorization error surfaces',
    () async {
      final storage = MemoryTokenStorage()
        ..values['clic.access_token'] = 'expired-access'
        ..values['clic.refresh_token'] = 'expired-refresh';
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Token is invalid or expired'}),
          401,
          headers: {'content-type': 'application/json'},
        );
      });
      final api = HttpCampusApiClient(
        baseUri: Uri.parse('https://api.example/api/'),
        client: client,
        storage: storage,
      );

      await expectLater(
        api.listEvents(),
        throwsA(
          isA<CampusApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
      expect(storage.values, isEmpty);
    },
  );

  test(
    'HTML API errors are reported without rendering the response body',
    () async {
      final client = MockClient((request) async {
        return http.Response(
          '<!doctype html><html><title>Server Error</title></html>',
          500,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      });
      final api = HttpCampusApiClient(
        baseUri: Uri.parse('https://api.example/api/'),
        client: client,
        storage: MemoryTokenStorage(),
      );

      await expectLater(
        api.listEvents(),
        throwsA(
          isA<CampusApiException>()
              .having((error) => error.statusCode, 'statusCode', 500)
              .having(
                (error) => error.message,
                'message',
                'Server error (500). Please try again later.',
              ),
        ),
      );
    },
  );
}
