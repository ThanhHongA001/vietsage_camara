import 'dart:typed_data';
import 'dart:ui';

enum AiProcessingMode {
  offline,
  cloud,
  hybrid;

  String get displayLabel {
    switch (this) {
      case AiProcessingMode.offline:
        return 'Offline (Trên máy)';
      case AiProcessingMode.cloud:
        return 'Cloud AI (Gemini)';
      case AiProcessingMode.hybrid:
        return 'Kết hợp (Thông minh)';
    }
  }

  String get shortLabel {
    switch (this) {
      case AiProcessingMode.offline:
        return 'Offline';
      case AiProcessingMode.cloud:
        return 'Cloud AI';
      case AiProcessingMode.hybrid:
        return 'Kết hợp';
    }
  }

  static AiProcessingMode fromName(String? value) {
    for (final mode in AiProcessingMode.values) {
      if (mode.name == value) return mode;
    }
    return AiProcessingMode.offline;
  }
}

enum DetectionCapability {
  motion,
  objects,
  faces,
  textAndPlate,
  barcode,
  sceneAnalysis;

  String get displayLabel {
    switch (this) {
      case DetectionCapability.motion:
        return 'Chuyển động';
      case DetectionCapability.objects:
        return 'Người & Vật thể';
      case DetectionCapability.faces:
        return 'Khuôn mặt';
      case DetectionCapability.textAndPlate:
        return 'Chữ & Biển số';
      case DetectionCapability.barcode:
        return 'QR / Barcode';
      case DetectionCapability.sceneAnalysis:
        return 'AI Ngữ cảnh';
    }
  }
}

enum AlertSeverity {
  normal,
  attention,
  danger;

  String get displayLabel {
    switch (this) {
      case AlertSeverity.normal:
        return 'Bình thường';
      case AlertSeverity.attention:
        return 'Cần chú ý';
      case AlertSeverity.danger:
        return 'Cảnh báo';
    }
  }

  static AlertSeverity fromString(String? value) {
    switch ((value ?? '').trim().toLowerCase()) {
      case 'danger':
      case 'high':
      case 'critical':
      case 'alert':
        return AlertSeverity.danger;
      case 'attention':
      case 'warning':
      case 'medium':
        return AlertSeverity.attention;
      default:
        return AlertSeverity.normal;
    }
  }
}

enum OverlayBoxKind {
  object,
  knownFace,
  unknownFace,
  text,
  plate,
  barcode,
}

class DetectionBox {
  const DetectionBox({
    required this.normalizedRect,
    required this.label,
    required this.kind,
    this.confidence,
    this.extra,
  });

  /// Toa do chuan hoa 0.0..1.0 theo kich thuoc khung hinh goc.
  final Rect normalizedRect;
  final String label;
  final OverlayBoxKind kind;
  final double? confidence;
  final String? extra;

  String get displayText {
    if (confidence != null && confidence! > 0) {
      return '$label ${(confidence! * 100).round()}%';
    }
    return label;
  }
}

class DetectedFaceSummary {
  const DetectedFaceSummary({
    required this.normalizedRect,
    this.cropBytes,
    this.matchedName,
    this.matchScore,
    this.smilingProbability,
    this.trackingId,
  });

  final Rect normalizedRect;
  final Uint8List? cropBytes;
  final String? matchedName;
  final double? matchScore;
  final double? smilingProbability;
  final int? trackingId;

  bool get isKnown => matchedName != null && matchedName!.trim().isNotEmpty;
}

class CloudSceneAnalysis {
  const CloudSceneAnalysis({
    required this.summary,
    this.objects = const [],
    this.licensePlates = const [],
    this.severity = AlertSeverity.normal,
    this.alertReason = '',
    this.rawResponse = '',
  });

  final String summary;
  final List<String> objects;
  final List<String> licensePlates;
  final AlertSeverity severity;
  final String alertReason;
  final String rawResponse;
}

class FrameDetectionResult {
  const FrameDetectionResult({
    required this.timestamp,
    required this.frameWidth,
    required this.frameHeight,
    required this.elapsedMs,
    this.motionScore = 0,
    this.motionTriggered = false,
    this.boxes = const [],
    this.labels = const [],
    this.faces = const [],
    this.recognizedTexts = const [],
    this.licensePlates = const [],
    this.barcodes = const [],
    this.cloudAnalysis,
    this.cloudError,
    this.usedCloud = false,
  });

  final DateTime timestamp;
  final int frameWidth;
  final int frameHeight;
  final int elapsedMs;
  final double motionScore;
  final bool motionTriggered;
  final List<DetectionBox> boxes;
  final List<String> labels;
  final List<DetectedFaceSummary> faces;
  final List<String> recognizedTexts;
  final List<String> licensePlates;
  final List<String> barcodes;
  final CloudSceneAnalysis? cloudAnalysis;
  final String? cloudError;
  final bool usedCloud;

  bool get hasUnknownFace => faces.any((f) => !f.isKnown);

  bool get hasNotableEvent =>
      motionTriggered ||
      faces.isNotEmpty ||
      licensePlates.isNotEmpty ||
      barcodes.isNotEmpty ||
      (cloudAnalysis != null &&
          cloudAnalysis!.severity != AlertSeverity.normal) ||
      boxes.any((b) => b.kind == OverlayBoxKind.object);

  AlertSeverity get highestSeverity {
    if (cloudAnalysis != null &&
        cloudAnalysis!.severity == AlertSeverity.danger) {
      return AlertSeverity.danger;
    }
    if (cloudAnalysis != null &&
        cloudAnalysis!.severity == AlertSeverity.attention) {
      return AlertSeverity.attention;
    }
    if (hasUnknownFace) return AlertSeverity.attention;
    if (motionTriggered && motionScore >= 18) return AlertSeverity.attention;
    return AlertSeverity.normal;
  }

  List<String> buildTags() {
    final tags = <String>[];
    if (motionTriggered) {
      tags.add('Chuyển động ${motionScore.toStringAsFixed(0)}%');
    }
    for (final f in faces) {
      tags.add(f.isKnown ? 'Người quen: ${f.matchedName}' : 'Người lạ');
    }
    for (final p in licensePlates) {
      tags.add('Biển số: $p');
    }
    for (final b in barcodes.take(2)) {
      tags.add('QR: ${b.length > 24 ? '${b.substring(0, 24)}…' : b}');
    }
    for (final l in labels.take(3)) {
      tags.add(l);
    }
    return tags;
  }

  String get headlineSummary {
    if (cloudAnalysis != null && cloudAnalysis!.summary.trim().isNotEmpty) {
      return cloudAnalysis!.summary.trim();
    }
    final parts = <String>[];
    if (faces.isNotEmpty) {
      final known = faces.where((f) => f.isKnown).map((f) => f.matchedName!).toList();
      final unknownCount = faces.where((f) => !f.isKnown).length;
      if (known.isNotEmpty) parts.add('Nhận diện: ${known.join(', ')}');
      if (unknownCount > 0) parts.add('$unknownCount khuôn mặt lạ');
    }
    if (licensePlates.isNotEmpty) {
      parts.add('Biển số: ${licensePlates.join(', ')}');
    }
    if (barcodes.isNotEmpty) {
      parts.add('${barcodes.length} mã QR/Barcode');
    }
    if (labels.isNotEmpty) {
      parts.add(labels.take(3).join(', '));
    }
    if (motionTriggered) {
      parts.add('Chuyển động ${motionScore.toStringAsFixed(1)}%');
    }
    if (parts.isEmpty) {
      return 'Không phát hiện đối tượng nổi bật.';
    }
    return parts.join(' • ');
  }
}

class AiSettings {
  const AiSettings({
    this.mode = AiProcessingMode.offline,
    this.capabilities = defaultCapabilities,
    this.scanIntervalSeconds = 2,
    this.motionThreshold = 6.0,
    this.geminiApiKey = '',
    this.geminiModel = 'gemini-2.5-flash',
    this.customAiEndpoint = '',
    this.cloudCooldownSeconds = 12,
    this.saveEventsAutomatically = true,
  });

  static const Set<DetectionCapability> defaultCapabilities = {
    DetectionCapability.motion,
    DetectionCapability.objects,
    DetectionCapability.faces,
    DetectionCapability.textAndPlate,
    DetectionCapability.barcode,
    DetectionCapability.sceneAnalysis,
  };

  final AiProcessingMode mode;
  final Set<DetectionCapability> capabilities;
  final int scanIntervalSeconds;
  final double motionThreshold;
  final String geminiApiKey;
  final String geminiModel;
  final String customAiEndpoint;
  final int cloudCooldownSeconds;
  final bool saveEventsAutomatically;

  bool get hasCloudConfig =>
      geminiApiKey.trim().isNotEmpty || customAiEndpoint.trim().isNotEmpty;

  bool isEnabled(DetectionCapability capability) =>
      capabilities.contains(capability);

  AiSettings copyWith({
    AiProcessingMode? mode,
    Set<DetectionCapability>? capabilities,
    int? scanIntervalSeconds,
    double? motionThreshold,
    String? geminiApiKey,
    String? geminiModel,
    String? customAiEndpoint,
    int? cloudCooldownSeconds,
    bool? saveEventsAutomatically,
  }) {
    return AiSettings(
      mode: mode ?? this.mode,
      capabilities: capabilities ?? this.capabilities,
      scanIntervalSeconds: scanIntervalSeconds ?? this.scanIntervalSeconds,
      motionThreshold: motionThreshold ?? this.motionThreshold,
      geminiApiKey: geminiApiKey ?? this.geminiApiKey,
      geminiModel: geminiModel ?? this.geminiModel,
      customAiEndpoint: customAiEndpoint ?? this.customAiEndpoint,
      cloudCooldownSeconds: cloudCooldownSeconds ?? this.cloudCooldownSeconds,
      saveEventsAutomatically:
          saveEventsAutomatically ?? this.saveEventsAutomatically,
    );
  }

  factory AiSettings.fromJson(Map<String, dynamic> json) {
    final rawCaps = json['capabilities'];
    final caps = <DetectionCapability>{};
    if (rawCaps is List) {
      for (final item in rawCaps) {
        final name = item.toString();
        for (final cap in DetectionCapability.values) {
          if (cap.name == name) caps.add(cap);
        }
      }
    }
    return AiSettings(
      mode: AiProcessingMode.fromName(json['mode']?.toString()),
      capabilities: caps.isEmpty ? defaultCapabilities : caps,
      scanIntervalSeconds:
          (json['scanIntervalSeconds'] as num?)?.toInt().clamp(1, 15) ?? 2,
      motionThreshold:
          (json['motionThreshold'] as num?)?.toDouble().clamp(1.0, 50.0) ?? 6.0,
      geminiApiKey: (json['geminiApiKey'] ?? '').toString(),
      geminiModel: (json['geminiModel'] ?? 'gemini-2.5-flash').toString().trim().isEmpty
          ? 'gemini-2.5-flash'
          : json['geminiModel'].toString(),
      customAiEndpoint: (json['customAiEndpoint'] ?? '').toString(),
      cloudCooldownSeconds:
          (json['cloudCooldownSeconds'] as num?)?.toInt().clamp(3, 120) ?? 12,
      saveEventsAutomatically: json['saveEventsAutomatically'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'capabilities': capabilities.map((c) => c.name).toList(),
        'scanIntervalSeconds': scanIntervalSeconds,
        'motionThreshold': motionThreshold,
        'geminiApiKey': geminiApiKey.trim(),
        'geminiModel': geminiModel.trim(),
        'customAiEndpoint': customAiEndpoint.trim(),
        'cloudCooldownSeconds': cloudCooldownSeconds,
        'saveEventsAutomatically': saveEventsAutomatically,
      };
}
