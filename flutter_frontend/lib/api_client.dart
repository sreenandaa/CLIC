import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

typedef JsonMap = Map<String, dynamic>;

enum EventReviewAction { approve, returnForChanges, reject }

abstract interface class CampusTokenStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureCampusTokenStorage implements CampusTokenStorage {
  SecureCampusTokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

abstract interface class CampusApiClient {
  Future<JsonMap> login(String email, String password);
  Future<JsonMap?> restoreSession();
  Future<void> logout();
  Future<List<JsonMap>> listEvents();
  Future<List<JsonMap>> listCategories();
  Future<List<JsonMap>> listVenues();
  Future<List<JsonMap>> listChapters();
  Future<JsonMap> createEvent(JsonMap payload);
  Future<JsonMap> updateEvent(int id, JsonMap payload);
  Future<void> deleteEvent(int id);
  Future<JsonMap> reviewEvent(
    int id,
    EventReviewAction action, {
    String memo = '',
  });
  Future<JsonMap> publishEvent(int id, {required bool fastTrack});
  Future<JsonMap> setFeatured(int id, bool featured);
  Future<List<JsonMap>> listAccounts();
  Future<JsonMap> createAccount(JsonMap payload);
  Future<List<JsonMap>> listAccessLogs();
  Future<JsonMap> getWorkflowSettings();
  Future<JsonMap> updateWorkflowSettings(JsonMap payload);
}

class CampusApiException implements Exception {
  const CampusApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

class HttpCampusApiClient implements CampusApiClient {
  HttpCampusApiClient({
    Uri? baseUri,
    http.Client? client,
    CampusTokenStorage? storage,
  }) : _baseUri = baseUri ?? Uri.parse(_defaultBaseUrl),
       _client = client ?? http.Client(),
       _storage = storage ?? SecureCampusTokenStorage();

  static const String _defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://clic-backend.onrender.com/api',
  );
  static const String _accessKey = 'clic.access_token';
  static const String _refreshKey = 'clic.refresh_token';

  final Uri _baseUri;
  final http.Client _client;
  final CampusTokenStorage _storage;

  Uri _uri(String path) {
    final base = _baseUri.toString().endsWith('/')
        ? _baseUri
        : _baseUri.replace(path: '${_baseUri.path}/');
    return base.resolve(path);
  }

  @override
  Future<JsonMap> login(String email, String password) async {
    final response = await _request(
      'POST',
      'token/',
      body: {'email': email, 'password': password},
      authenticated: false,
    );
    final tokens = _asObject(response);
    final access = tokens['access'];
    final refresh = tokens['refresh'];
    if (access is! String || refresh is! String) {
      throw const FormatException('Login response did not contain JWT tokens.');
    }
    await _storage.write(_accessKey, access);
    await _storage.write(_refreshKey, refresh);
    try {
      return await _currentUser();
    } catch (_) {
      await _clearTokens();
      rethrow;
    }
  }

  @override
  Future<JsonMap?> restoreSession() async {
    final refresh = await _storage.read(_refreshKey);
    if (refresh == null || refresh.isEmpty) return null;
    try {
      return await _currentUser();
    } on CampusApiException catch (error) {
      if (error.statusCode != 401) rethrow;
      await _clearTokens();
      return null;
    }
  }

  Future<JsonMap> _currentUser() async =>
      _asObject(await _request('GET', 'me/'));

  @override
  Future<void> logout() async {
    final refresh = await _storage.read(_refreshKey);
    if (refresh == null || refresh.isEmpty) {
      await _clearTokens();
      return;
    }
    try {
      await _request('POST', 'logout/', body: {'refresh': refresh});
    } finally {
      await _clearTokens();
    }
  }

  @override
  Future<List<JsonMap>> listEvents() async =>
      _asObjectList(await _request('GET', 'events/'));

  @override
  Future<List<JsonMap>> listCategories() async =>
      _asObjectList(await _request('GET', 'categories/'));

  @override
  Future<List<JsonMap>> listVenues() async =>
      _asObjectList(await _request('GET', 'venues/'));

  @override
  Future<List<JsonMap>> listChapters() async =>
      _asObjectList(await _request('GET', 'chapters/'));

  @override
  Future<JsonMap> createEvent(JsonMap payload) async =>
      _asObject(await _request('POST', 'events/', body: payload));

  @override
  Future<JsonMap> updateEvent(int id, JsonMap payload) async =>
      _asObject(await _request('PATCH', 'events/$id/', body: payload));

  @override
  Future<void> deleteEvent(int id) async {
    await _request('DELETE', 'events/$id/');
  }

  @override
  Future<JsonMap> reviewEvent(
    int id,
    EventReviewAction action, {
    String memo = '',
  }) async {
    final endpoint = switch (action) {
      EventReviewAction.approve => 'approve/',
      EventReviewAction.returnForChanges => 'return_for_changes/',
      EventReviewAction.reject => 'reject/',
    };
    return _asObject(
      await _request('POST', 'events/$id/$endpoint', body: {'memo': memo}),
    );
  }

  @override
  Future<JsonMap> publishEvent(int id, {required bool fastTrack}) async =>
      _asObject(
        await _request(
          'POST',
          'events/$id/${fastTrack ? 'fast_track' : 'publish'}/',
          body: const {},
        ),
      );

  @override
  Future<JsonMap> setFeatured(int id, bool featured) async => _asObject(
    await _request('POST', 'events/$id/feature/', body: {'featured': featured}),
  );

  @override
  Future<List<JsonMap>> listAccounts() async =>
      _asObjectList(await _request('GET', 'admin-users/'));

  @override
  Future<JsonMap> createAccount(JsonMap payload) async =>
      _asObject(await _request('POST', 'admin-users/', body: payload));

  @override
  Future<List<JsonMap>> listAccessLogs() async =>
      _asObjectList(await _request('GET', 'access-logs/'));

  @override
  Future<JsonMap> getWorkflowSettings() async =>
      _asObject(await _request('GET', 'workflow-settings/'));

  @override
  Future<JsonMap> updateWorkflowSettings(JsonMap payload) async =>
      _asObject(await _request('PATCH', 'workflow-settings/', body: payload));

  Future<http.Response> _request(
    String method,
    String path, {
    JsonMap? body,
    bool authenticated = true,
    bool allowRefresh = true,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (authenticated) {
      final access = await _storage.read(_accessKey);
      if (access != null) headers['Authorization'] = 'Bearer $access';
    }
    final response = await _client
        .send(
          http.Request(method, _uri(path))
            ..headers.addAll(headers)
            ..body = body == null ? '' : jsonEncode(body),
        )
        .then(http.Response.fromStream);

    if (authenticated &&
        allowRefresh &&
        response.statusCode == 401 &&
        await _refreshAccessToken()) {
      return _request(
        method,
        path,
        body: body,
        authenticated: authenticated,
        allowRefresh: false,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CampusApiException(response.statusCode, _errorMessage(response));
    }
    return response;
  }

  Future<bool> _refreshAccessToken() async {
    final refresh = await _storage.read(_refreshKey);
    if (refresh == null || refresh.isEmpty) return false;
    late final http.Response response;
    try {
      response = await _request(
        'POST',
        'token/refresh/',
        body: {'refresh': refresh},
        authenticated: false,
        allowRefresh: false,
      );
    } on CampusApiException catch (error) {
      if (error.statusCode != 401) rethrow;
      await _clearTokens();
      return false;
    }
    final tokens = _asObject(response);
    final access = tokens['access'];
    if (access is! String) {
      throw const FormatException(
        'Token refresh response has no access token.',
      );
    }
    await _storage.write(_accessKey, access);
    final rotatedRefresh = tokens['refresh'];
    if (rotatedRefresh is String) {
      await _storage.write(_refreshKey, rotatedRefresh);
    }
    return true;
  }

  Future<void> _clearTokens() async {
    await _storage.delete(_accessKey);
    await _storage.delete(_refreshKey);
  }

  JsonMap _asObject(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object from the API.');
    }
    return decoded;
  }

  List<JsonMap> _asObjectList(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is! List<dynamic> ||
        decoded.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('Expected a JSON list from the API.');
    }
    return decoded.cast<JsonMap>();
  }

  String _errorMessage(http.Response response) {
    if (response.body.isEmpty) {
      return 'Request failed (${response.statusCode}).';
    }
    final contentType = response.headers['content-type']?.toLowerCase() ?? '';
    if (contentType.contains('text/html') ||
        response.body.trimLeft().toLowerCase().startsWith('<!doctype html') ||
        response.body.trimLeft().toLowerCase().startsWith('<html')) {
      return 'Server error (${response.statusCode}). Please try again later.';
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String) return detail;
        return decoded.entries
            .map((entry) => '${entry.key}: ${entry.value}')
            .join('\n');
      }
    } on FormatException {
      return response.body;
    }
    return response.body;
  }
}
