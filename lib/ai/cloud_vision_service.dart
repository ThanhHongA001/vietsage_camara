import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'ai_models.dart';

/// Phan tich khung hinh camera bang Google Gemini Vision API hoac Custom AI Endpoint.
class CloudVisionService {
  CloudVisionService({http.Client? httpClient})
      : _client = httpClient ?? http.Client();

  final http.Client _client;

  Future<CloudSceneAnalysis> analyzeFrame({
    required Uint8List jpegBytes,
    required AiSettings settings,
    required String cameraName,
    List<String> offlineHints = const [],
  }) async {
    final customUrl = settings.customAiEndpoint.trim();
    if (customUrl.isNotEmpty) {
      return _callCustomEndpoint(
        endpoint: customUrl,
        jpegBytes: jpegBytes,
        cameraName: cameraName,
        offlineHints: offlineHints,
      );
    }

    final apiKey = settings.geminiApiKey.trim();
    if (apiKey.isEmpty) {
      throw const CloudVisionException(
        'Chưa nhập Gemini API Key hoặc Custom AI Endpoint trong Cài đặt AI.',
      );
    }

    return _callGeminiVision(
      apiKey: apiKey,
      model: settings.geminiModel.trim().isEmpty
          ? 'gemini-2.5-flash'
          : settings.geminiModel.trim(),
      jpegBytes: jpegBytes,
      cameraName: cameraName,
      offlineHints: offlineHints,
    );
  }

  Future<CloudSceneAnalysis> _callGeminiVision({
    required String apiKey,
    required String model,
    required Uint8List jpegBytes,
    required String cameraName,
    required List<String> offlineHints,
  }) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
    );

    final hintsText = offlineHints.isNotEmpty
        ? 'Gợi ý phát hiện sơ bộ trên thiết bị: ${offlineHints.join(', ')}.'
        : '';

    final prompt = '''
Bạn là hệ thống phân tích camera an ninh gia đình cho "$cameraName". $hintsText
Hãy quan sát ảnh và trả về DUY NHẤT một đối tượng JSON hợp lệ (không thêm markdown) theo cấu trúc:
{
  "summary": "Mô tả ngắn gọn bằng tiếng Việt (1-2 câu) những gì đang diễn ra trong khung hình",
  "objects": ["danh sách người, phương tiện, thú cưng, đồ vật nổi bật"],
  "licensePlates": ["biển số xe đọc được nếu có"],
  "alertLevel": "normal | attention | danger",
  "alertReason": "Lý do cảnh báo bằng tiếng Việt nếu có bất thường (người lạ, cạy cửa, cháy khói, té ngã...), để trống nếu bình thường"
}
''';

    final body = {
      'contents': [
        {
          'parts': [
            {'text': prompt},
            {
              'inline_data': {
                'mime_type': 'image/jpeg',
                'data': base64Encode(jpegBytes),
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.2,
        'responseMimeType': 'application/json',
      },
    };

    try {
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        String errMsg = 'Gemini API lỗi HTTP ${response.statusCode}';
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['error'] is Map) {
            errMsg = decoded['error']['message']?.toString() ?? errMsg;
          }
        } catch (_) {}
        throw CloudVisionException(errMsg);
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final candidates = decoded['candidates'];
      if (candidates is! List || candidates.isEmpty) {
        throw const CloudVisionException('Gemini không trả về nội dung phân tích.');
      }
      final parts = candidates.first['content']?['parts'];
      final rawText = (parts is List && parts.isNotEmpty)
          ? (parts.first['text'] ?? '').toString()
          : '';

      return parseAnalysisJson(rawText);
    } on CloudVisionException {
      rethrow;
    } on TimeoutException {
      throw const CloudVisionException('Kết nối Cloud AI bị quá thời gian.');
    } catch (e) {
      throw CloudVisionException('Lỗi gọi Gemini Vision: $e');
    }
  }

  Future<CloudSceneAnalysis> _callCustomEndpoint({
    required String endpoint,
    required Uint8List jpegBytes,
    required String cameraName,
    required List<String> offlineHints,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse(endpoint),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'cameraName': cameraName,
              'imageBase64': base64Encode(jpegBytes),
              'offlineHints': offlineHints,
              'timestamp': DateTime.now().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CloudVisionException(
          'Custom AI server trả về HTTP ${response.statusCode}',
        );
      }
      return parseAnalysisJson(response.body);
    } on CloudVisionException {
      rethrow;
    } on TimeoutException {
      throw const CloudVisionException('Custom AI server quá thời gian phản hồi.');
    } catch (e) {
      throw CloudVisionException('Lỗi gọi Custom AI server: $e');
    }
  }

  static CloudSceneAnalysis parseAnalysisJson(String rawText) {
    var cleaned = rawText.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }

    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is Map<String, dynamic>) {
        final payload = decoded['data'] is Map<String, dynamic>
            ? decoded['data'] as Map<String, dynamic>
            : decoded;
        final objects = (payload['objects'] is List)
            ? (payload['objects'] as List)
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList()
            : const <String>[];
        final plates = (payload['licensePlates'] is List)
            ? (payload['licensePlates'] as List)
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList()
            : const <String>[];

        return CloudSceneAnalysis(
          summary: (payload['summary'] ?? payload['description'] ?? cleaned)
              .toString()
              .trim(),
          objects: objects,
          licensePlates: plates,
          severity: AlertSeverity.fromString(
            (payload['alertLevel'] ?? payload['severity'])?.toString(),
          ),
          alertReason: (payload['alertReason'] ?? '').toString().trim(),
          rawResponse: rawText,
        );
      }
    } catch (_) {
      // Fallback sang van ban thuan neu server khong tra JSON
    }

    return CloudSceneAnalysis(
      summary: cleaned.isNotEmpty ? cleaned : 'Đã phân tích xong khung hình.',
      rawResponse: rawText,
    );
  }

  void dispose() {
    _client.close();
  }
}

class CloudVisionException implements Exception {
  const CloudVisionException(this.message);
  final String message;

  @override
  String toString() => message;
}
