import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/api_config.dart';
import '../api/camera_local_store.dart';

enum UserRole {
  hotelOwner,
  staff;

  String get displayLabel {
    switch (this) {
      case UserRole.hotelOwner:
        return 'Chủ khách sạn';
      case UserRole.staff:
        return 'Nhân viên';
    }
  }

  static UserRole fromRaw(String? value, {String? email}) {
    final normalizedEmail = (email ?? '').trim().toLowerCase();
    if (normalizedEmail == AuthStore.ownerAccountEmail) {
      return UserRole.hotelOwner;
    }
    switch ((value ?? '').trim().toLowerCase()) {
      case 'owner':
      case 'hotel_owner':
      case 'hotelowner':
      case 'tenant':
      case 'admin':
        return UserRole.hotelOwner;
      default:
        return UserRole.staff;
    }
  }
}

class AuthSession {
  const AuthSession({
    required this.email,
    required this.displayName,
    required this.role,
    this.hotelId = '',
    this.accessToken = '',
    this.serverUrl = ApiConfig.defaultBaseUrl,
  });

  final String email;
  final String displayName;
  final UserRole role;
  final String hotelId;
  final String accessToken;
  final String serverUrl;

  /// Chi tai khoan Chu khach san (tenant@vietsage.vn hoac role hotelOwner) moi duoc dung Camera.
  bool get canAccessCamera =>
      role == UserRole.hotelOwner ||
      email.trim().toLowerCase() == AuthStore.ownerAccountEmail;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final email = (json['email'] ?? '').toString();
    return AuthSession(
      email: email,
      displayName: (json['displayName'] ?? email).toString(),
      role: UserRole.fromRaw(json['role']?.toString(), email: email),
      hotelId: (json['hotelId'] ?? '').toString(),
      accessToken: (json['accessToken'] ?? '').toString(),
      serverUrl:
          ApiConfig.normalizeBaseUrl(json['serverUrl']?.toString()),
    );
  }

  Map<String, dynamic> toJson() => {
        'email': email,
        'displayName': displayName,
        'role': role.name,
        'hotelId': hotelId,
        'accessToken': accessToken,
        'serverUrl': serverUrl,
      };
}

class AuthStore {
  AuthStore._();

  static final AuthStore instance = AuthStore._();

  static const String ownerAccountEmail = 'tenant@vietsage.vn';
  static const String _keySession = 'vs_cam_auth_session_v1';

  Future<AuthSession?> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keySession);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final session = AuthSession.fromJson(decoded);
        if (session.email.trim().isNotEmpty) return session;
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveSession(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySession, jsonEncode(session.toJson()));

    // Dong bo thong tin server/token sang CameraLocalStore neu co
    final currentServer = await CameraLocalStore.instance.loadServerSettings();
    await CameraLocalStore.instance.saveServerSettings(
      ServerSettings(
        baseUrl: session.serverUrl.isNotEmpty
            ? session.serverUrl
            : currentServer.baseUrl,
        accessToken: session.accessToken.isNotEmpty
            ? session.accessToken
            : currentServer.accessToken,
        hotelId: session.hotelId.isNotEmpty
            ? session.hotelId
            : currentServer.hotelId,
      ),
    );
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keySession);
  }

  /// Dang nhap: thu goi API VietSage neu co bat server, neu khong (hoac offline)
  /// xac thuc cuc bo theo phan quyen chu khach san `tenant@vietsage.vn`.
  Future<AuthSession> login({
    required String email,
    required String password,
    String serverUrl = ApiConfig.defaultBaseUrl,
    bool tryRemoteApi = false,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final normalizedServer = ApiConfig.normalizeBaseUrl(serverUrl);

    if (tryRemoteApi && normalizedServer.isNotEmpty) {
      final client = ApiClient(baseUrl: normalizedServer);
      try {
        final data = await client.post(
          '/api/auth/login',
          body: {'email': cleanEmail, 'password': password},
        );
        if (data is Map<String, dynamic>) {
          final payload = data['data'] is Map<String, dynamic>
              ? data['data'] as Map<String, dynamic>
              : data;
          final user = payload['user'] is Map<String, dynamic>
              ? payload['user'] as Map<String, dynamic>
              : payload;
          final token = (payload['accessToken'] ??
                  payload['access_token'] ??
                  payload['token'] ??
                  '')
              .toString();
          final roleRaw =
              (user['role'] ?? user['accountType'] ?? user['type'])?.toString();
          final session = AuthSession(
            email: cleanEmail,
            displayName: (user['name'] ?? user['fullName'] ?? cleanEmail)
                .toString(),
            role: UserRole.fromRaw(roleRaw, email: cleanEmail),
            hotelId: (user['hotelId'] ?? user['hotel_id'] ?? '').toString(),
            accessToken: token,
            serverUrl: normalizedServer,
          );
          await saveSession(session);
          return session;
        }
      } catch (_) {
        // Fallback sang xac thuc cuc bo neu server chua mo endpoint
      } finally {
        client.dispose();
      }
    }

    final isOwner = cleanEmail == ownerAccountEmail;
    final session = AuthSession(
      email: cleanEmail,
      displayName: isOwner ? 'Chủ khách sạn (VietSage)' : cleanEmail,
      role: isOwner ? UserRole.hotelOwner : UserRole.staff,
      serverUrl: normalizedServer,
    );
    await saveSession(session);
    return session;
  }
}
