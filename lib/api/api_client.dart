import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'error/api_exception.dart';

class ApiClient {
  ApiClient({
    String? baseUrl,
    http.Client? httpClient,
    this.accessToken,
  })  : baseUrl = ApiConfig.normalizeBaseUrl(baseUrl),
        _client = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  String? accessToken;

  Map<String, String> _buildHeaders([Map<String, String>? extra]) {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (accessToken != null && accessToken!.isNotEmpty)
        'Authorization': 'Bearer $accessToken',
    };
    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$baseUrl$normalizedPath').replace(
      queryParameters: queryParameters,
    );
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParameters,
    Map<String, String>? headers,
  }) async {
    return _send(
      () => _client.get(
        _buildUri(path, queryParameters),
        headers: _buildHeaders(headers),
      ),
    );
  }

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
  }) async {
    return _send(
      () => _client.post(
        _buildUri(path),
        headers: _buildHeaders(headers),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    try {
      final response = await request().timeout(ApiConfig.requestTimeout);
      final dynamic decoded =
          response.body.isNotEmpty ? jsonDecode(response.body) : null;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }

      final message = decoded is Map<String, dynamic> &&
              decoded['message'] != null
          ? decoded['message'].toString()
          : 'Yêu cầu thất bại (HTTP ${response.statusCode})';

      throw ApiException(
        message,
        statusCode: response.statusCode,
        errorCode: decoded is Map<String, dynamic>
            ? decoded['code']?.toString()
            : null,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Kết nối tới máy chủ quá thời gian quy định.');
    } on SocketException {
      throw const ApiException('Không có kết nối mạng. Vui lòng thử lại.');
    } on FormatException {
      throw const ApiException('Dữ liệu phản hồi từ máy chủ không hợp lệ.');
    }
  }

  void dispose() {
    _client.close();
  }
}
