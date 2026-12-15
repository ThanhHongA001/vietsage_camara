import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'ai_models.dart';

class AiSettingsStore {
  AiSettingsStore._();

  static final AiSettingsStore instance = AiSettingsStore._();

  static const String _keyAiSettings = 'vs_cam_ai_settings_v1';

  Future<AiSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyAiSettings);
    if (raw == null || raw.trim().isEmpty) {
      return const AiSettings();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AiSettings.fromJson(decoded);
      }
    } catch (_) {}
    return const AiSettings();
  }

  Future<void> save(AiSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAiSettings, jsonEncode(settings.toJson()));
  }
}
