import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import 'ai_models.dart';
import 'cloud_vision_service.dart';
import 'known_face_store.dart';
import 'motion_and_face_utils.dart';

/// Bo dieu phoi quet AI cho luong camera:
/// - Offline: Motion Detection + Google ML Kit (Object, Label, Face, OCR/Plate, Barcode)
/// - Cloud AI: Gemini Vision / Custom AI Server
/// - Hybrid: Offline chay lien tuc, tu dong day len Cloud AI khi co su kien + het cooldown.
class CameraAiScanner {
  CameraAiScanner({CloudVisionService? cloudService})
      : _cloudService = cloudService ?? CloudVisionService();

  final CloudVisionService _cloudService;
  final MotionDetector _motionDetector = MotionDetector();

  ObjectDetector? _objectDetector;
  ImageLabeler? _imageLabeler;
  FaceDetector? _faceDetector;
  TextRecognizer? _textRecognizer;
  BarcodeScanner? _barcodeScanner;

  DateTime? _lastCloudCallAt;
  bool _isDisposed = false;

  bool get _supportsMlKit => Platform.isAndroid || Platform.isIOS;

  void resetMotionBaseline() {
    _motionDetector.reset();
  }

  Future<FrameDetectionResult> analyzeFrame({
    required Uint8List frameBytes,
    required AiSettings settings,
    required String cameraName,
    required List<KnownFaceModel> knownFaces,
    bool forceCloud = false,
  }) async {
    final sw = Stopwatch()..start();

    final decoded = img.decodeImage(frameBytes);
    final frameW = decoded?.width ?? 1;
    final frameH = decoded?.height ?? 1;

    // 1) Phat hien chuyen dong offline (chay duoc moi nen tang)
    var motionScore = 0.0;
    var motionTriggered = false;
    if (decoded != null && settings.isEnabled(DetectionCapability.motion)) {
      motionScore = _motionDetector.computeMotionPercent(decoded);
      motionTriggered = motionScore >= settings.motionThreshold;
    }

    final boxes = <DetectionBox>[];
    final labels = <String>[];
    final faces = <DetectedFaceSummary>[];
    final texts = <String>[];
    final plates = <String>{};
    final barcodes = <String>[];

    // 2) Chay ML Kit Offline tren Android / iOS (che do offline hoac hybrid, hoac cloud co bat module)
    final shouldRunOfflineMl = _supportsMlKit &&
        (settings.mode != AiProcessingMode.cloud ||
            settings.isEnabled(DetectionCapability.barcode) ||
            settings.isEnabled(DetectionCapability.faces));

    if (shouldRunOfflineMl && !_isDisposed) {
      File? tempFile;
      try {
        final tempDir = await getTemporaryDirectory();
        tempFile = File(
          '${tempDir.path}${Platform.pathSeparator}vs_ai_frame_${DateTime.now().microsecondsSinceEpoch}.jpg',
        );
        final jpgBytes = decoded != null
            ? Uint8List.fromList(img.encodeJpg(decoded, quality: 85))
            : frameBytes;
        await tempFile.writeAsBytes(jpgBytes, flush: true);

        final inputImage = InputImage.fromFilePath(tempFile.path);

        // 2a. Object detection + Image Labeling
        if (settings.isEnabled(DetectionCapability.objects)) {
          _objectDetector ??= ObjectDetector(
            options: ObjectDetectorOptions(
              mode: DetectionMode.single,
              classifyObjects: true,
              multipleObjects: true,
            ),
          );
          _imageLabeler ??= ImageLabeler(
            options: ImageLabelerOptions(confidenceThreshold: 0.55),
          );

          final detectedObjects =
              await _objectDetector!.processImage(inputImage);
          for (final obj in detectedObjects) {
            final topLabel = obj.labels.isNotEmpty
                ? obj.labels.first.text
                : 'Vật thể';
            final conf =
                obj.labels.isNotEmpty ? obj.labels.first.confidence : null;
            boxes.add(
              DetectionBox(
                normalizedRect: _normalizeRect(obj.boundingBox, frameW, frameH),
                label: topLabel,
                confidence: conf,
                kind: OverlayBoxKind.object,
              ),
            );
          }

          final imageLabels = await _imageLabeler!.processImage(inputImage);
          for (final item in imageLabels.take(5)) {
            labels.add('${item.label} (${(item.confidence * 100).round()}%)');
          }
        }

        // 2b. Face detection + Known face matching
        if (settings.isEnabled(DetectionCapability.faces)) {
          _faceDetector ??= FaceDetector(
            options: FaceDetectorOptions(
              enableClassification: true,
              enableTracking: true,
              performanceMode: FaceDetectorMode.accurate,
            ),
          );

          final detectedFaces = await _faceDetector!.processImage(inputImage);
          for (final face in detectedFaces) {
            final normRect = _normalizeRect(face.boundingBox, frameW, frameH);
            Uint8List? cropBytes;
            String? matchedName;
            double? matchScore;

            if (decoded != null) {
              cropBytes =
                  FaceDescriptorUtils.cropFaceJpeg(decoded, face.boundingBox);
              if (cropBytes != null && knownFaces.isNotEmpty) {
                final sig =
                    FaceDescriptorUtils.extractSignatureFromBytes(cropBytes);
                if (sig != null) {
                  final match =
                      KnownFaceStore.matchSignature(sig, knownFaces);
                  if (match != null) {
                    matchedName = match.face.name;
                    matchScore = match.score;
                  }
                }
              }
            }

            final isKnown = matchedName != null && matchedName.isNotEmpty;
            faces.add(
              DetectedFaceSummary(
                normalizedRect: normRect,
                cropBytes: cropBytes,
                matchedName: matchedName,
                matchScore: matchScore,
                smilingProbability: face.smilingProbability,
                trackingId: face.trackingId,
              ),
            );
            boxes.add(
              DetectionBox(
                normalizedRect: normRect,
                label: isKnown ? matchedName : 'Người lạ',
                confidence: matchScore,
                kind: isKnown
                    ? OverlayBoxKind.knownFace
                    : OverlayBoxKind.unknownFace,
              ),
            );
          }
        }

        // 2c. Text OCR + Bien so xe Viet Nam
        if (settings.isEnabled(DetectionCapability.textAndPlate)) {
          _textRecognizer ??=
              TextRecognizer(script: TextRecognitionScript.latin);

          final recognized = await _textRecognizer!.processImage(inputImage);
          final fullText = recognized.text.trim();
          if (fullText.isNotEmpty) {
            for (final block in recognized.blocks) {
              final blockText = block.text.trim();
              if (blockText.isEmpty) continue;
              texts.add(blockText);

              final blockPlates =
                  VietnamLicensePlateParser.extractPlates(blockText);
              plates.addAll(blockPlates);

              boxes.add(
                DetectionBox(
                  normalizedRect:
                      _normalizeRect(block.boundingBox, frameW, frameH),
                  label: blockPlates.isNotEmpty
                      ? 'Biển số: ${blockPlates.first}'
                      : (blockText.length > 22
                          ? '${blockText.substring(0, 22)}…'
                          : blockText),
                  kind: blockPlates.isNotEmpty
                      ? OverlayBoxKind.plate
                      : OverlayBoxKind.text,
                ),
              );
            }
            // Quet them toan bo van ban de bat bien so tach nhieu block
            plates.addAll(VietnamLicensePlateParser.extractPlates(fullText));
          }
        }

        // 2d. Barcode / QR scanning
        if (settings.isEnabled(DetectionCapability.barcode)) {
          _barcodeScanner ??= BarcodeScanner();
          final scannedCodes = await _barcodeScanner!.processImage(inputImage);
          for (final code in scannedCodes) {
            final value = (code.displayValue ?? code.rawValue ?? '').trim();
            if (value.isEmpty) continue;
            barcodes.add(value);
            boxes.add(
              DetectionBox(
                normalizedRect: _normalizeRect(code.boundingBox, frameW, frameH),
                label: value.length > 24 ? 'QR: ${value.substring(0, 24)}…' : 'QR: $value',
                kind: OverlayBoxKind.barcode,
                extra: value,
              ),
            );
          }
        }
      } finally {
        if (tempFile != null && await tempFile.exists()) {
          await tempFile.delete().catchError((_) => tempFile!);
        }
      }
    }

    // 3) Phan tich Cloud AI (Gemini / Custom Endpoint) theo che do
    CloudSceneAnalysis? cloudAnalysis;
    String? cloudError;
    var usedCloud = false;

    final wantsCloud = settings.isEnabled(DetectionCapability.sceneAnalysis) &&
        (settings.mode == AiProcessingMode.cloud ||
            settings.mode == AiProcessingMode.hybrid);

    final hybridTriggered = motionTriggered ||
        faces.isNotEmpty ||
        plates.isNotEmpty ||
        boxes.any((b) => b.kind == OverlayBoxKind.object);

    final cooldownElapsed = _lastCloudCallAt == null ||
        DateTime.now().difference(_lastCloudCallAt!).inSeconds >=
            settings.cloudCooldownSeconds;

    final shouldCallCloud = wantsCloud &&
        (forceCloud ||
            (cooldownElapsed &&
                (settings.mode == AiProcessingMode.cloud || hybridTriggered)));

    if (shouldCallCloud && !_isDisposed) {
      if (!settings.hasCloudConfig) {
        if (forceCloud || settings.mode == AiProcessingMode.cloud) {
          cloudError =
              'Chưa cấu hình Gemini API Key hoặc Custom AI URL (bấm biểu tượng Cài đặt AI).';
        }
      } else {
        try {
          usedCloud = true;
          _lastCloudCallAt = DateTime.now();

          // Nen nhe anh (max width 960px) de gui Cloud nhanh & tiet kiem bang thong
          Uint8List uploadBytes = frameBytes;
          if (decoded != null) {
            final resized = decoded.width > 960
                ? img.copyResize(decoded, width: 960)
                : decoded;
            uploadBytes = Uint8List.fromList(img.encodeJpg(resized, quality: 78));
          }

          final hints = <String>[
            if (motionTriggered)
              'Chuyển động ${motionScore.toStringAsFixed(0)}%',
            ...labels.take(4),
            for (final f in faces)
              f.isKnown ? 'Người quen: ${f.matchedName}' : 'Khuôn mặt lạ',
            for (final p in plates) 'Biển số: $p',
          ];

          cloudAnalysis = await _cloudService.analyzeFrame(
            jpegBytes: uploadBytes,
            settings: settings,
            cameraName: cameraName,
            offlineHints: hints,
          );
          plates.addAll(cloudAnalysis.licensePlates);
        } on CloudVisionException catch (e) {
          cloudError = e.message;
        } catch (e) {
          cloudError = 'Lỗi Cloud AI: $e';
        }
      }
    }

    sw.stop();

    return FrameDetectionResult(
      timestamp: DateTime.now(),
      frameWidth: frameW,
      frameHeight: frameH,
      elapsedMs: sw.elapsedMilliseconds,
      motionScore: motionScore,
      motionTriggered: motionTriggered,
      boxes: boxes,
      labels: labels,
      faces: faces,
      recognizedTexts: texts,
      licensePlates: plates.toList(),
      barcodes: barcodes,
      cloudAnalysis: cloudAnalysis,
      cloudError: cloudError,
      usedCloud: usedCloud,
    );
  }

  static Rect _normalizeRect(Rect raw, int width, int height) {
    final safeW = width > 0 ? width.toDouble() : 1.0;
    final safeH = height > 0 ? height.toDouble() : 1.0;
    final left = (raw.left / safeW).clamp(0.0, 1.0);
    final top = (raw.top / safeH).clamp(0.0, 1.0);
    final right = (raw.right / safeW).clamp(0.0, 1.0);
    final bottom = (raw.bottom / safeH).clamp(0.0, 1.0);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  Future<void> dispose() async {
    _isDisposed = true;
    await _objectDetector?.close();
    await _imageLabeler?.close();
    await _faceDetector?.close();
    await _textRecognizer?.close();
    await _barcodeScanner?.close();
    _cloudService.dispose();
  }
}
