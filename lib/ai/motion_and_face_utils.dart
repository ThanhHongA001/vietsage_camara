import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:image/image.dart' as img;

/// Phat hien chuyen dong cuc nhe bang so sanh khung hinh thu nho 64x36 grayscale.
class MotionDetector {
  static const int _gridW = 64;
  static const int _gridH = 36;
  static const int _pixelDiffThreshold = 24;

  Uint8List? _previousLuma;

  void reset() {
    _previousLuma = null;
  }

  /// Tra ve % diem anh thay doi (0.0 .. 100.0).
  double computeMotionPercent(img.Image decodedFrame) {
    final small = img.copyResize(
      decodedFrame,
      width: _gridW,
      height: _gridH,
      interpolation: img.Interpolation.nearest,
    );

    final current = Uint8List(_gridW * _gridH);
    var idx = 0;
    for (var y = 0; y < _gridH; y++) {
      for (var x = 0; x < _gridW; x++) {
        final p = small.getPixel(x, y);
        final luma =
            ((0.299 * p.r) + (0.587 * p.g) + (0.114 * p.b)).round().clamp(0, 255);
        current[idx++] = luma;
      }
    }

    final prev = _previousLuma;
    _previousLuma = current;
    if (prev == null || prev.length != current.length) {
      return 0.0;
    }

    var changed = 0;
    for (var i = 0; i < current.length; i++) {
      if ((current[i] - prev[i]).abs() >= _pixelDiffThreshold) {
        changed++;
      }
    }
    return (changed * 100.0) / current.length;
  }
}

/// Tien ich cat anh khuon mat va tao dac trung so khop nhanh offline.
class FaceDescriptorUtils {
  FaceDescriptorUtils._();

  static Uint8List? cropFaceJpeg(
    img.Image source,
    Rect pixelRect, {
    int maxSize = 160,
  }) {
    final marginX = pixelRect.width * 0.15;
    final marginY = pixelRect.height * 0.15;
    final left = (pixelRect.left - marginX).floor().clamp(0, source.width - 1);
    final top = (pixelRect.top - marginY).floor().clamp(0, source.height - 1);
    final right = (pixelRect.right + marginX).ceil().clamp(left + 1, source.width);
    final bottom =
        (pixelRect.bottom + marginY).ceil().clamp(top + 1, source.height);

    final width = right - left;
    final height = bottom - top;
    if (width < 8 || height < 8) return null;

    var cropped = img.copyCrop(
      source,
      x: left,
      y: top,
      width: width,
      height: height,
    );
    if (cropped.width > maxSize || cropped.height > maxSize) {
      cropped = img.copyResize(
        cropped,
        width: cropped.width >= cropped.height ? maxSize : null,
        height: cropped.height > cropped.width ? maxSize : null,
      );
    }
    return Uint8List.fromList(img.encodeJpg(cropped, quality: 82));
  }

  /// Tao vector dac trung 80 chieu (luoi do sang 8x8 chuan hoa + bieu do mau 16 bins)
  /// giup so khop co ban offline tren thiet bi ma khong can tai model nang.
  static List<double> extractSignatureFromImage(img.Image faceImage) {
    final resized = img.copyResize(
      faceImage,
      width: 8,
      height: 8,
      interpolation: img.Interpolation.average,
    );

    final lumaVals = List<double>.filled(64, 0);
    var sum = 0.0;
    var i = 0;
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        final p = resized.getPixel(x, y);
        final v = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        lumaVals[i++] = v;
        sum += v;
      }
    }
    final mean = sum / 64.0;
    var variance = 0.0;
    for (final v in lumaVals) {
      final d = v - mean;
      variance += d * d;
    }
    final std = math.sqrt(variance / 64.0);
    final safeStd = std < 1e-3 ? 1.0 : std;

    final vector = <double>[
      for (final v in lumaVals) (v - mean) / safeStd,
    ];

    // 16-bin RGB coarse signature (r/g/b ratios)
    final colorHist = List<double>.filled(16, 0);
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        final p = resized.getPixel(x, y);
        final rBin = (p.r.toInt() >> 6).clamp(0, 3);
        final gBin = (p.g.toInt() >> 6).clamp(0, 3);
        colorHist[rBin * 4 + gBin] += 1.0;
      }
    }
    for (final c in colorHist) {
      vector.add(c / 64.0);
    }

    // L2 normalize
    var normSq = 0.0;
    for (final v in vector) {
      normSq += v * v;
    }
    final norm = math.sqrt(normSq);
    if (norm < 1e-6) return vector;
    return [for (final v in vector) v / norm];
  }

  static List<double>? extractSignatureFromBytes(Uint8List jpegBytes) {
    final decoded = img.decodeImage(jpegBytes);
    if (decoded == null) return null;
    return extractSignatureFromImage(decoded);
  }

  static double cosineSimilarity(List<double> a, List<double> b) {
    if (a.isEmpty || a.length != b.length) return 0.0;
    var dot = 0.0;
    var magA = 0.0;
    var magB = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      magA += a[i] * a[i];
      magB += b[i] * b[i];
    }
    final denom = math.sqrt(magA) * math.sqrt(magB);
    if (denom < 1e-6) return 0.0;
    return (dot / denom).clamp(-1.0, 1.0);
  }
}

/// Trich xuat bien so xe Viet Nam tu chuoi OCR (ca bien 1 dong va 2 dong).
class VietnamLicensePlateParser {
  VietnamLicensePlateParser._();

  // Vi du: 30A-123.45, 51G 12345, 29B1-456.78, 43C-1234, 80B-999.99
  static final RegExp _plateRegex = RegExp(
    r'\b([1-9][0-9][A-Z]{1,2}[0-9]?)[\s\-\.]*([0-9]{3,5}(?:\.[0-9]{2})?)\b',
  );

  static List<String> extractPlates(String rawText) {
    if (rawText.trim().isEmpty) return const [];

    // Chuan hoa xuong dong thanh khoang trang de bat ca bien 2 dong (xe may / o to vuong).
    final normalized = rawText
        .toUpperCase()
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ');

    final results = <String>{};
    for (final match in _plateRegex.allMatches(normalized)) {
      final prefix = match.group(1)!;
      final digits = match.group(2)!.replaceAll('.', '');
      if (digits.length < 4 || digits.length > 5) continue;

      final formattedDigits = digits.length == 5
          ? '${digits.substring(0, 3)}.${digits.substring(3)}'
          : digits;
      results.add('$prefix-$formattedDigits');
    }
    return results.toList();
  }
}
