import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_config.dart';
import 'model/camera_model.dart';

class ServerSettings {
  const ServerSettings({
    this.baseUrl = ApiConfig.defaultBaseUrl,
    this.accessToken = '',
    this.hotelId = '',
  });

  final String baseUrl;
  final String accessToken;
  final String hotelId;

  bool get hasServerAuth => accessToken.trim().isNotEmpty;
}

class CameraLocalStore {
  CameraLocalStore._();

  static final CameraLocalStore instance = CameraLocalStore._();

  static const String _keyBaseUrl = 'vs_cam_base_url';
  static const String _keyToken = 'vs_cam_access_token';
  static const String _keyHotelId = 'vs_cam_hotel_id';
  static const String _keyLocalCameras = 'vs_cam_local_cameras_v1';

  Future<ServerSettings> loadServerSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return ServerSettings(
      baseUrl: prefs.getString(_keyBaseUrl) ?? ApiConfig.defaultBaseUrl,
      accessToken: prefs.getString(_keyToken) ?? '',
      hotelId: prefs.getString(_keyHotelId) ?? '',
    );
  }

  Future<void> saveServerSettings(ServerSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyBaseUrl,
      ApiConfig.normalizeBaseUrl(settings.baseUrl),
    );
    await prefs.setString(_keyToken, settings.accessToken.trim());
    await prefs.setString(_keyHotelId, settings.hotelId.trim());
  }

  Future<List<CameraModel>> loadLocalCameras() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLocalCameras);
    if (raw == null || raw.trim().isEmpty) {
      return const [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((item) => CameraModel.fromJson(item).copyWith(isLocal: true))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveLocalCameras(List<CameraModel> cameras) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(
      cameras.map((c) => c.copyWith(isLocal: true).toJson()).toList(),
    );
    await prefs.setString(_keyLocalCameras, encoded);
  }

  /// Danh sach luong HLS cong khai de test phat video truc tiep ngay lap tuc.
  static List<CameraModel> buildDemoCameras() {
    return const [
      CameraModel(
        id: 'demo_lobby',
        name: 'Cam 01 - Sảnh lễ tân (Demo HLS)',
        location: 'Tầng 1 • Sảnh chính',
        streamUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
        subStreamUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
        streamType: CameraStreamType.hls,
        isOnline: true,
        isLocal: true,
      ),
      CameraModel(
        id: 'demo_parking',
        name: 'Cam 02 - Bãi giữ xe (Demo HLS)',
        location: 'Tầng hầm B1',
        streamUrl:
            'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8',
        subStreamUrl:
            'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8',
        streamType: CameraStreamType.hls,
        isOnline: true,
        isLocal: true,
      ),
    ];
  }
}
