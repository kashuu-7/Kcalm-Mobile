import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'token_store.dart';

/// Backend ya network ka error, user ko dikhane layak message ke saath.
class ApiException implements Exception {
  ApiException(this.status, this.message,
      {this.code, this.details, this.retryAfter});

  /// HTTP status. 0 ka matlab server tak pahunche hi nahi (internet/timeout).
  final int status;
  final String message;
  final String? code;
  final Map<String, dynamic>? details;

  /// 429 par: kitne second baad dobara try karna hai.
  final int? retryAfter;

  bool get isNetwork => status == 0;

  @override
  String toString() => 'ApiException($status, $code): $message';
}

/// Backend se baat karne wala client. Access token apne aap lagata hai,
/// 401 par refresh token se naya access token le kar request dobara bhejta hai.
class ApiClient {
  ApiClient(this.tokens, {http.Client? client})
      : _http = client ?? http.Client();

  final TokenStore tokens;
  final http.Client _http;

  /// Refresh token reject ho jaye (session khatam) to ye bulaya jata hai.
  void Function()? onSessionExpired;

  Future<bool>? _refreshing; // ek waqt me ek hi refresh chale

  Future<dynamic> get(String path,
          {Map<String, String>? query, bool auth = true}) =>
      _send('GET', path, query: query, auth: auth);
  Future<dynamic> post(String path, {Object? body, bool auth = true}) =>
      _send('POST', path, body: body, auth: auth);
  Future<dynamic> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);
  Future<dynamic> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool auth = true,
    bool retried = false,
  }) async {
    final res = await _once(method, path, query: query, body: body, auth: auth);
    if (res.statusCode == 401 && auth && !retried && tokens.hasSession) {
      final refreshed = await _refresh();
      if (refreshed) {
        return _send(method, path,
            query: query, body: body, auth: auth, retried: true);
      }
    }
    return _decode(res);
  }

  Future<http.Response> _once(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    required bool auth,
  }) async {
    var uri = Uri.parse('${ApiConfig.baseUrl}$path');
    if (query != null && query.isNotEmpty)
      uri = uri.replace(queryParameters: query);

    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (auth && tokens.access != null)
        'Authorization': 'Bearer ${tokens.access}',
    };
    final payload = body == null ? null : jsonEncode(body);

    try {
      final Future<http.Response> req;
      switch (method) {
        case 'GET':
          req = _http.get(uri, headers: headers);
          break;
        case 'POST':
          req = _http.post(uri, headers: headers, body: payload);
          break;
        case 'PUT':
          req = _http.put(uri, headers: headers, body: payload);
          break;
        case 'PATCH':
          req = _http.patch(uri, headers: headers, body: payload);
          break;
        case 'DELETE':
          req = _http.delete(uri, headers: headers, body: payload);
          break;
        default:
          throw ArgumentError('Unsupported method $method');
      }
      return await req.timeout(ApiConfig.timeout);
    } on TimeoutException {
      throw ApiException(
          0, 'The server is taking too long to respond. Please try again.');
    } on IOException {
      throw ApiException(0,
          "Can't reach the server. Check your internet connection and try again.");
    } on http.ClientException {
      throw ApiException(0,
          "Can't reach the server. Check your internet connection and try again.");
    }
  }

  Future<bool> _refresh() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final rt = tokens.refresh;
    if (rt == null || rt.isEmpty) return false;
    try {
      final res = await _once('POST', '/auth/refresh',
          body: {'refresh_token': rt}, auth: false);
      if (res.statusCode == 200) {
        final j =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        await tokens.save(
          access: j['access_token'] as String,
          refresh: j['refresh_token'] as String,
        );
        return true;
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        // Refresh token ab valid nahi: dobara login karna parega
        await tokens.clear();
        onSessionExpired?.call();
      }
      return false;
    } catch (_) {
      return false; // network masla: tokens rehne do, baad me dobara try hoga
    }
  }

  dynamic _decode(http.Response res) {
    final text = utf8.decode(res.bodyBytes, allowMalformed: true);
    if (kDebugMode) {
      // Debug console me dikhta hai: kaun si request, kya status, server ne kya bheja
      debugPrint(
          'API ${res.request?.method} ${res.request?.url} -> ${res.statusCode} $text');
    }
    dynamic data;
    if (text.isNotEmpty) {
      try {
        data = jsonDecode(text);
      } catch (_) {
        data = null;
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    throw _toException(res, data);
  }

  ApiException _toException(http.Response res, dynamic data) {
    String? code;
    String? message;
    Map<String, dynamic>? details;
    if (data is Map && data['error'] is Map) {
      final e = data['error'] as Map;
      code = e['code']?.toString();
      message = e['message']?.toString();
      if (e['details'] is Map) {
        details = Map<String, dynamic>.from(e['details'] as Map);
      }
    } else if (data is Map && data['detail'] is String) {
      message = data['detail'] as String;
    } else if (data is Map && data['message'] is String) {
      message = data['message'] as String; // proxy / hosting ka apna error
    }
    message ??= res.statusCode >= 500
        ? 'The server had a problem (HTTP ${res.statusCode}). Please try again shortly.'
        : 'Something went wrong (HTTP ${res.statusCode}). Please try again.';
    return ApiException(
      res.statusCode,
      message,
      code: code,
      details: details,
      retryAfter: int.tryParse(res.headers['retry-after'] ?? ''),
    );
  }
}
