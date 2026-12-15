import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_models.dart';

class DetectionEventModel {
  const DetectionEventModel({
    required this.id,
    required this.cameraId,
    required this.cameraName,
    required this.timestamp,
    required this.severity,
    required this.summary,
    required this.tags,
    this.thumbnailPath = '',
    this.alertReason = '',
    this.usedCloud = false,
  });

  final String id;
  final String cameraId;
  final String cameraName;
  final DateTime timestamp;
  final AlertSeverity severity;
  final String summary;
  final List<String> tags;
  final String thumbnailPath;
  final String alertReason;
  final bool usedCloud;

  factory DetectionEventModel.fromJson(Map<String, dynamic> json) {
    return DetectionEventModel(
      id: (json['id'] ?? '').toString(),
      cameraId: (json['cameraId'] ?? '').toString(),
      cameraName: (json['cameraName'] ?? '').toString(),
      timestamp: DateTime.tryParse((json['timestamp'] ?? '').toString()) ??
          DateTime.now(),
      severity: AlertSeverity.fromString(json['severity']?.toString()),
      summary: (json['summary'] ?? '').toString(),
      tags: (json['tags'] is List)
          ? (json['tags'] as List).map((e) => e.toString()).toList()
          : const [],
      thumbnailPath: (json['thumbnailPath'] ?? '').toString(),
      alertReason: (json['alertReason'] ?? '').toString(),
      usedCloud: json['usedCloud'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'cameraId': cameraId,
        'cameraName': cameraName,
        'timestamp': timestamp.toIso8601String(),
        'severity': severity.name,
        'summary': summary,
        'tags': tags,
        'thumbnailPath': thumbnailPath,
        'alertReason': alertReason,
        'usedCloud': usedCloud,
      };
}

class DetectionEventStore {
  DetectionEventStore._();

  static final DetectionEventStore instance = DetectionEventStore._();
  static const String _keyEvents = 'vs_cam_detection_events_v1';
  static const int _maxEvents = 80;

  Future<List<DetectionEventModel>> loadEvents({String? cameraId}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyEvents);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final all = decoded
          .whereType<Map<String, dynamic>>()
          .map(DetectionEventModel.fromJson)
          .toList();
      if (cameraId != null && cameraId.isNotEmpty) {
        return all.where((e) => e.cameraId == cameraId).toList();
      }
      return all;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveAll(List<DetectionEventModel> events) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyEvents,
      jsonEncode(events.map((e) => e.toJson()).toList()),
    );
  }

  Future<DetectionEventModel> recordEvent({
    required String cameraId,
    required String cameraName,
    required FrameDetectionResult result,
    Uint8List? frameBytes,
  }) async {
    final id = 'evt_${DateTime.now().millisecondsSinceEpoch}';
    var thumbPath = '';

    if (frameBytes != null && frameBytes.isNotEmpty) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final eventsDir =
            Directory('${dir.path}${Platform.pathSeparator}ai_events');
        if (!await eventsDir.exists()) {
          await eventsDir.create(recursive: true);
        }
        final decoded = img.decodeImage(frameBytes);
        final thumbBytes = decoded != null
            ? Uint8List.fromList(
                img.encodeJpg(
                  decoded.width > 480
                      ? img.copyResize(decoded, width: 480)
                      : decoded,
                  quality: 74,
                ),
              )
            : frameBytes;
        thumbPath = '${eventsDir.path}${Platform.pathSeparator}$id.jpg';
        await File(thumbPath).writeAsBytes(thumbBytes, flush: true);
      } catch (_) {}
    }

    final event = DetectionEventModel(
      id: id,
      cameraId: cameraId,
      cameraName: cameraName,
      timestamp: result.timestamp,
      severity: result.highestSeverity,
      summary: result.headlineSummary,
      tags: result.buildTags(),
      thumbnailPath: thumbPath,
      alertReason: result.cloudAnalysis?.alertReason ?? '',
      usedCloud: result.usedCloud,
    );

    final existing = await loadEvents();
    final updated = [event, ...existing];
    if (updated.length > _maxEvents) {
      for (final old in updated.sublist(_maxEvents)) {
        if (old.thumbnailPath.isNotEmpty) {
          final file = File(old.thumbnailPath);
          if (await file.exists()) {
            await file.delete().catchError((_) => file);
          }
        }
      }
    }
    await _saveAll(updated.take(_maxEvents).toList());
    return event;
  }

  Future<void> deleteEvent(String id) async {
    final existing = await loadEvents();
    for (final e in existing) {
      if (e.id == id && e.thumbnailPath.isNotEmpty) {
        final file = File(e.thumbnailPath);
        if (await file.exists()) {
          await file.delete().catchError((_) => file);
        }
      }
    }
    await _saveAll(existing.where((e) => e.id != id).toList());
  }

  Future<void> clearAll() async {
    final existing = await loadEvents();
    for (final e in existing) {
      if (e.thumbnailPath.isNotEmpty) {
        final file = File(e.thumbnailPath);
        if (await file.exists()) {
          await file.delete().catchError((_) => file);
        }
      }
    }
    await _saveAll(const []);
  }
}
