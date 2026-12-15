import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'api_client.dart';
import 'api_config.dart';
import 'model/camera_model.dart';

class CameraApiHandler {
  CameraApiHandler({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  String get baseUrl => _client.baseUrl;
  String? get accessToken => _client.accessToken;

  /// Lay danh sach camera tu he thong VietSage.
  Future<List<CameraModel>> fetchCameras({String? hotelId}) async {
    final query = <String, String>{};
    if (hotelId != null && hotelId.trim().isNotEmpty) {
      query['hotelId'] = hotelId.trim();
    }

    final data = await _client.get(
      ApiConfig.camerasPath,
      queryParameters: query.isEmpty ? null : query,
    );

    final rawList = data is List
        ? data
        : (data is Map<String, dynamic> && data['data'] is List)
            ? data['data'] as List
            : (data is Map<String, dynamic> && data['cameras'] is List)
                ? data['cameras'] as List
                : const <dynamic>[];

    return rawList
        .whereType<Map<String, dynamic>>()
        .map(CameraModel.fromJson)
        .toList();
  }

  /// Lay link stream moi nhat (kem token bao mat) cho 1 camera.
  Future<CameraStreamPayload> fetchLiveStream(String cameraId) async {
    final data = await _client.get(ApiConfig.cameraStreamPath(cameraId));
    if (data is Map<String, dynamic>) {
      final payload =
          data['data'] is Map<String, dynamic> ? data['data'] as Map<String, dynamic> : data;
      final url = (payload['streamUrl'] ??
              payload['stream_url'] ??
              payload['hlsUrl'] ??
              payload['rtspUrl'] ??
              '')
          .toString();
      final subUrl =
          (payload['subStreamUrl'] ?? payload['sub_stream_url'] ?? '').toString();
      final rawType =
          (payload['streamType'] ?? payload['stream_type'])?.toString();
      final headers = <String, String>{};
      if (payload['headers'] is Map) {
        (payload['headers'] as Map).forEach((k, v) {
          if (k != null && v != null) {
            headers[k.toString()] = v.toString();
          }
        });
      }
      return CameraStreamPayload(
        streamUrl: url,
        subStreamUrl: subUrl,
        streamType: rawType != null
            ? CameraStreamType.fromString(rawType, fallbackUrl: url)
            : null,
        httpHeaders: headers,
      );
    }
    return const CameraStreamPayload(streamUrl: '');
  }

  /// Luu anh chup man hinh khung hinh camera vao thu muc ung dung.
  Future<String> saveSnapshot(Uint8List pngBytes, String cameraName) async {
    final dir = await getApplicationDocumentsDirectory();
    final snapshotsDir = Directory('${dir.path}${Platform.pathSeparator}snapshots');
    if (!await snapshotsDir.exists()) {
      await snapshotsDir.create(recursive: true);
    }

    final safeName = cameraName
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .trim();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final filePath =
        '${snapshotsDir.path}${Platform.pathSeparator}${safeName.isEmpty ? 'camera' : safeName}_$timestamp.png';

    final file = File(filePath);
    await file.writeAsBytes(pngBytes, flush: true);
    return file.path;
  }

  void dispose() {
    _client.dispose();
  }
}
