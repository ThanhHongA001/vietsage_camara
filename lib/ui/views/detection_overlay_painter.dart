import 'package:flutter/material.dart';

import '../../ai/ai_models.dart';

class DetectionOverlayPainter extends CustomPainter {
  const DetectionOverlayPainter({
    required this.boxes,
    required this.frameWidth,
    required this.frameHeight,
  });

  final List<DetectionBox> boxes;
  final int frameWidth;
  final int frameHeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (boxes.isEmpty || size.isEmpty) return;

    final contentRect = _computeContainedRect(
      container: size,
      contentWidth: frameWidth > 0 ? frameWidth.toDouble() : size.width,
      contentHeight: frameHeight > 0 ? frameHeight.toDouble() : size.height,
    );

    for (final box in boxes) {
      final color = _colorForKind(box.kind);
      final rect = Rect.fromLTRB(
        contentRect.left + box.normalizedRect.left * contentRect.width,
        contentRect.top + box.normalizedRect.top * contentRect.height,
        contentRect.left + box.normalizedRect.right * contentRect.width,
        contentRect.top + box.normalizedRect.bottom * contentRect.height,
      );

      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
      final strokePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;

      final fillPaint = Paint()
        ..color = color.withValues(alpha: 0.12)
        ..style = PaintingStyle.fill;

      canvas.drawRRect(rrect, fillPaint);
      canvas.drawRRect(rrect, strokePaint);

      final textPainter = TextPainter(
        text: TextSpan(
          text: box.displayText,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: (contentRect.width - 8).clamp(60, 260));

      final tagW = textPainter.width + 10;
      final tagH = textPainter.height + 4;
      final tagLeft = rect.left.clamp(
        contentRect.left,
        (contentRect.right - tagW).clamp(contentRect.left, contentRect.right),
      );
      final preferredTop = rect.top - tagH - 2;
      final tagTop = preferredTop >= contentRect.top
          ? preferredTop
          : (rect.top + 2).clamp(contentRect.top, contentRect.bottom - tagH);

      final tagRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(tagLeft, tagTop, tagW, tagH),
        const Radius.circular(4),
      );

      canvas.drawRRect(tagRect, Paint()..color = color.withValues(alpha: 0.9));
      textPainter.paint(canvas, Offset(tagLeft + 5, tagTop + 2));
    }
  }

  static Rect _computeContainedRect({
    required Size container,
    required double contentWidth,
    required double contentHeight,
  }) {
    if (contentWidth <= 0 || contentHeight <= 0) {
      return Offset.zero & container;
    }
    final containerRatio = container.width / container.height;
    final contentRatio = contentWidth / contentHeight;

    if (contentRatio > containerRatio) {
      final fittedHeight = container.width / contentRatio;
      final dy = (container.height - fittedHeight) / 2;
      return Rect.fromLTWH(0, dy, container.width, fittedHeight);
    } else {
      final fittedWidth = container.height * contentRatio;
      final dx = (container.width - fittedWidth) / 2;
      return Rect.fromLTWH(dx, 0, fittedWidth, container.height);
    }
  }

  static Color _colorForKind(OverlayBoxKind kind) {
    switch (kind) {
      case OverlayBoxKind.object:
        return const Color(0xFF3B82F6);
      case OverlayBoxKind.knownFace:
        return const Color(0xFF22C55E);
      case OverlayBoxKind.unknownFace:
        return const Color(0xFFF97316);
      case OverlayBoxKind.plate:
        return const Color(0xFFEAB308);
      case OverlayBoxKind.text:
        return const Color(0xFF14B8A6);
      case OverlayBoxKind.barcode:
        return const Color(0xFF06B6D4);
    }
  }

  @override
  bool shouldRepaint(covariant DetectionOverlayPainter oldDelegate) {
    return oldDelegate.boxes != boxes ||
        oldDelegate.frameWidth != frameWidth ||
        oldDelegate.frameHeight != frameHeight;
  }
}
