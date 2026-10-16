import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:simrs_mobile/services/app_env_file.dart';

/// API request logs only for development (`flutter run`). Off for release APK.
bool get apiAccessLogEnabled => isDevelopmentBuild;

/// Returns a plain client in production; a logging wrapper otherwise.
http.Client createApiHttpClient({http.Client? inner}) {
  final base = inner ?? http.Client();
  if (!apiAccessLogEnabled) {
    return base;
  }
  return LoggingHttpClient(base);
}

/// Logs method, URL, status, and truncated body in development only.
class LoggingHttpClient extends http.BaseClient {
  LoggingHttpClient(this._inner);

  final http.Client _inner;

  static const _maxBodyChars = 4000;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final started = DateTime.now();
    final reqBody = _requestBodyPreview(request);
    debugPrint(
      'API → ${request.method} ${request.url}'
      '${reqBody == null ? '' : '\nAPI   body: $reqBody'}',
    );

    try {
      final streamed = await _inner.send(request);
      final bytes = await streamed.stream.toBytes();
      final elapsed = DateTime.now().difference(started).inMilliseconds;
      final bodyText = _decodeBody(bytes, streamed.headers);
      debugPrint(
        'API ← ${streamed.statusCode} ${request.method} ${request.url} '
        '(${elapsed}ms)'
        '${bodyText.isEmpty ? '' : '\nAPI   body: ${_truncate(bodyText)}'}',
      );
      return http.StreamedResponse(
        Stream<List<int>>.fromIterable([bytes]),
        streamed.statusCode,
        contentLength: bytes.length,
        request: streamed.request,
        headers: streamed.headers,
        isRedirect: streamed.isRedirect,
        persistentConnection: streamed.persistentConnection,
        reasonPhrase: streamed.reasonPhrase,
      );
    } catch (error, stack) {
      final elapsed = DateTime.now().difference(started).inMilliseconds;
      debugPrint(
        'API ✕ ${request.method} ${request.url} (${elapsed}ms)\n'
        'API   error: $error',
      );
      if (kDebugMode) {
        debugPrint('$stack');
      }
      rethrow;
    }
  }

  @override
  void close() => _inner.close();

  String? _requestBodyPreview(http.BaseRequest request) {
    if (request is http.Request) {
      final raw = request.body;
      if (raw.isEmpty) {
        return null;
      }
      return _truncate(_redactSecrets(raw));
    }
    if (request is http.MultipartRequest) {
      final fields = {
        for (final entry in request.fields.entries)
          entry.key: _redactValue(entry.key, entry.value),
      };
      final files = [
        for (final file in request.files)
          '${file.field}:${file.filename ?? 'file'}(${file.length}b)',
      ];
      return _truncate(
        jsonEncode({'fields': fields, if (files.isNotEmpty) 'files': files}),
      );
    }
    return null;
  }

  String _decodeBody(List<int> bytes, Map<String, String> headers) {
    if (bytes.isEmpty) {
      return '';
    }
    final contentType = headers['content-type'] ?? '';
    if (contentType.contains('application/json') ||
        contentType.contains('text/') ||
        contentType.isEmpty) {
      try {
        return _redactSecrets(utf8.decode(bytes, allowMalformed: true));
      } on Object {
        return '<${bytes.length} bytes>';
      }
    }
    return '<binary ${bytes.length} bytes>';
  }

  String _redactSecrets(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        return jsonEncode(_redactMap(Map<String, dynamic>.from(decoded)));
      }
    } on Object {
      // Keep as plain text when not JSON.
    }
    return body;
  }

  Map<String, dynamic> _redactMap(Map<String, dynamic> map) {
    final out = <String, dynamic>{};
    for (final entry in map.entries) {
      final key = entry.key;
      final value = entry.value;
      if (value is Map) {
        out[key] = _redactMap(Map<String, dynamic>.from(value));
      } else if (value is List) {
        out[key] = [
          for (final item in value)
            if (item is Map)
              _redactMap(Map<String, dynamic>.from(item))
            else
              item,
        ];
      } else {
        out[key] = _redactValue(key, value);
      }
    }
    return out;
  }

  Object? _redactValue(String key, Object? value) {
    final lower = key.toLowerCase();
    if (lower.contains('password') ||
        lower == 'token' ||
        lower.endsWith('_token') ||
        lower == 'authorization') {
      return '***';
    }
    return value;
  }

  String _truncate(String value) {
    if (value.length <= _maxBodyChars) {
      return value;
    }
    return '${value.substring(0, _maxBodyChars)}…(+${value.length - _maxBodyChars})';
  }
}
