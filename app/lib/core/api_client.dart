import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.status]);
  final String message;
  final int? status;

  @override
  String toString() => message;
}

/// Thin JSON client that attaches the JWT bearer token to every request.
class ApiClient {
  ApiClient._();
  static final instance = ApiClient._();

  final _http = http.Client();
  String? token;
  void Function()? onUnauthorized;

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body: body);
  Future<dynamic> patch(String path, [Object? body]) => _send('PATCH', path, body: body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path,
      {Object? body, Map<String, String>? query}) async {
    var uri = Uri.parse('${AppConfig.apiUrl}$path');
    if (query != null && query.isNotEmpty) uri = uri.replace(queryParameters: query);

    final request = http.Request(method, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) request.body = jsonEncode(body);

    final http.Response res;
    try {
      // Generous timeout: free-tier hosts can take ~50s to wake from sleep.
      final streamed = await _http.send(request).timeout(const Duration(seconds: 75));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('The server took too long to respond.');
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your connection.');
    }

    final data = res.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    if (res.statusCode == 401 && token != null) onUnauthorized?.call();
    throw ApiException(_errorMessage(data), res.statusCode);
  }

  static String _errorMessage(dynamic data) {
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String) return detail;
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        final first = detail.first as Map;
        final loc = first['loc'];
        final field = loc is List && loc.isNotEmpty ? '${loc.last}'.replaceAll('_', ' ') : null;
        final msg = '${first['msg'] ?? 'Invalid value'}'.replaceFirst('Value error, ', '');
        return field == null ? msg : '$field: $msg';
      }
    }
    return 'Something went wrong. Please try again.';
  }
}

final api = ApiClient.instance;
