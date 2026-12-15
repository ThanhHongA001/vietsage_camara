import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum RecordingSegmentType {
  continuous,
  manualRecord,
  motion,
  aiEvent;

  String get displayLabel {
    switch (this) {
      case RecordingSegmentType.continuous:
        return 'Ghi liên tục';
      case RecordingSegmentType.manualRecord:
        return 'Video đã ghi';
      case RecordingSegmentType.motion:
        return 'Chuyển động';
      case RecordingSegmentType.aiEvent:
        return 'Sự kiện AI';
    }
  }

  static RecordingSegmentType fromName(String? value) {
    for (final item in RecordingSegmentType.values) {
      if (item.name == value) return item;
    }
    return RecordingSegmentType.manualRecord;
  }
}

class CameraRecordingSegment {
  const CameraRecordingSegment({
    required this.id,
    required this.cameraId,
    required this.startTime,
    required this.endTime,
    required this.type,
    this.filePath = '',
    this.streamUrl = '',
    this.label = '',
  });

  final String id;
  final String cameraId;
  final DateTime startTime;
  final DateTime endTime;
  final RecordingSegmentType type;
  final String filePath;
  final String streamUrl;
  final String label;

  bool get isPlayable =>
      (filePath.isNotEmpty && File(filePath).existsSync()) ||
      streamUrl.trim().isNotEmpty;

  String get playbackSource =>
      filePath.isNotEmpty && File(filePath).existsSync() ? filePath : streamUrl;

  Duration get duration => endTime.difference(startTime);

  bool containsTime(DateTime t) =>
      !t.isBefore(startTime) && !t.isAfter(endTime);

  factory CameraRecordingSegment.fromJson(Map<String, dynamic> json) {
    final start = DateTime.tryParse((json['startTime'] ?? '').toString()) ??
        DateTime.now();
    final end = DateTime.tryParse((json['endTime'] ?? '').toString()) ??
        start.add(const Duration(seconds: 30));
    return CameraRecordingSegment(
      id: (json['id'] ?? '').toString(),
      cameraId: (json['cameraId'] ?? '').toString(),
      startTime: start,
      endTime: end.isBefore(start) ? start : end,
      type: RecordingSegmentType.fromName(json['type']?.toString()),
      filePath: (json['filePath'] ?? '').toString(),
      streamUrl: (json['streamUrl'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'cameraId': cameraId,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'type': type.name,
        'filePath': filePath,
        'streamUrl': streamUrl,
        'label': label,
      };
}

class CameraRecordingStore {
  CameraRecordingStore._();

  static final CameraRecordingStore instance = CameraRecordingStore._();
  static const String _keyRecordings = 'vs_cam_recordings_v1';
  static const int _maxSegments = 200;

  Future<String> allocateRecordingPath(String cameraId) async {
    final dir = await getApplicationDocumentsDirectory();
    final safeId = cameraId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
    final recDir = Directory(
      '${dir.path}${Platform.pathSeparator}recordings${Platform.pathSeparator}$safeId',
    );
    if (!await recDir.exists()) {
      await recDir.create(recursive: true);
    }
    final ts = DateTime.now().millisecondsSinceEpoch;
    return '${recDir.path}${Platform.pathSeparator}rec_$ts.mkv';
  }

  Future<List<CameraRecordingSegment>> loadSegments({
    required String cameraId,
    DateTime? date,
  }) async {
    final all = await _loadAll();
    return all.where((seg) {
      if (seg.cameraId != cameraId) return false;
      if (date == null) return true;
      return seg.startTime.year == date.year &&
          seg.startTime.month == date.month &&
          seg.startTime.day == date.day;
    }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  Future<void> addSegment(CameraRecordingSegment segment) async {
    final all = await _loadAll();
    final updated = [segment, ...all].take(_maxSegments).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyRecordings,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<CameraRecordingSegment>> _loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyRecordings);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(CameraRecordingSegment.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
