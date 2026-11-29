/// 掃描取景框：左右雙框引導 + 柔光遮罩 + 掃描線 + 成功脈衝動畫。
/// （camara_QR「掃描介面質感升級」移植，PM 2026-11-30）
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 計算左右取景框在畫布上的位置。
class ScanWindowGeometry {
  ScanWindowGeometry({
    required this.leftRect,
    required this.rightRect,
    required this.bracketLength,
    required this.radius,
  });

  final Rect leftRect;
  final Rect rightRect;
  final double bracketLength;
  final Radius radius;

  static ScanWindowGeometry compute(Size size) {
    final horizontalMargin = size.width * 0.06;
    const gap = 18.0;
    final windowWidth = (size.width - horizontalMargin * 2 - gap) / 2;
    final windowHeight = windowWidth; // 發票 QR Code 為正方形
    final top = size.height * 0.22;

    final leftRect = Rect.fromLTWH(
      horizontalMargin,
      top,
      windowWidth,
      windowHeight,
    );
    final rightRect = Rect.fromLTWH(
      horizontalMargin + windowWidth + gap,
      top,
      windowWidth,
      windowHeight,
    );
    return ScanWindowGeometry(
      leftRect: leftRect,
      rightRect: rightRect,
      bracketLength: windowWidth * 0.14,
      radius: const Radius.circular(20),
    );
  }
}

/// 疊加在相機預覽上的取景框繪製。
class ScanOverlayPainter extends CustomPainter {
  ScanOverlayPainter({
    required this.progress,
    required this.leftFound,
    required this.rightFound,
    required this.pulse,
    required this.showScanLine,
  });

  /// 成功讀取時的高亮色（emerald）。
  static const Color accent = Color(0xFF34D399);

  /// 掃描線位置（0~1）。
  final double progress;

  final bool leftFound;
  final bool rightFound;

  /// 成功脈衝動畫（0~1，0 表示無）。
  final double pulse;

  /// 是否顯示掃描線（左右碼都讀到後隱藏）。
  final bool showScanLine;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = ScanWindowGeometry.compute(size);

    // 遮罩：四周半透明暗、取景框鏤空
    final scrimPaint = Paint()..color = const Color(0xA6000000);
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(geometry.leftRect, geometry.radius))
      ..addRRect(RRect.fromRectAndRadius(geometry.rightRect, geometry.radius));
    canvas.drawPath(path, scrimPaint);

    // 底部漸層加深，提升面板與文字的可讀性
    final bottomFade = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, size.height * 0.5),
        Offset(0, size.height),
        const [Color(0x00000000), Color(0x73000000)],
      );
    canvas.drawRect(Offset.zero & size, bottomFade);

    _drawWindow(canvas, geometry, geometry.leftRect, leftFound, '左碼 · 票頭');
    _drawWindow(canvas, geometry, geometry.rightRect, rightFound, '右碼 · 明細');

    if (showScanLine) {
      _drawScanLine(canvas, geometry.leftRect);
      _drawScanLine(canvas, geometry.rightRect);
    }
  }

  void _drawWindow(
    Canvas canvas,
    ScanWindowGeometry geometry,
    Rect rect,
    bool found,
    String label,
  ) {
    final rrect = RRect.fromRectAndRadius(rect, geometry.radius);
    final color = found ? accent : Colors.white;

    if (found) {
      // 淡綠填充
      canvas.drawRRect(rrect, Paint()..color = const Color(0x2634D399));

      // 成功脈衝：向外擴散的圓角環
      if (pulse > 0 && pulse < 1) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.inflate(16 * pulse), geometry.radius),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = accent.withValues(alpha: (1 - pulse) * 0.7),
        );
      }

      _drawCheck(canvas, rect);
    }

    // 柔光外框（glow）
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = color.withValues(alpha: found ? 0.22 : 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
    canvas.drawRRect(rrect, glowPaint);

    // 細邊框
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = color.withValues(alpha: 0.24),
    );

    _drawBrackets(canvas, rect, geometry.bracketLength, color);
    _drawLabel(canvas, rect, label, found);
  }

  /// 四個圓角括號。
  void _drawBrackets(Canvas canvas, Rect rect, double bracket, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final r = bracket;
    final corners = <(Offset, Offset, Offset)>[
      // (基準角, 水平端點, 垂直端點)
      (
        rect.topLeft,
        Offset(rect.left + r, rect.top),
        Offset(rect.left, rect.top + r),
      ),
      (
        rect.topRight,
        Offset(rect.right - r, rect.top),
        Offset(rect.right, rect.top + r),
      ),
      (
        rect.bottomLeft,
        Offset(rect.left + r, rect.bottom),
        Offset(rect.left, rect.bottom - r),
      ),
      (
        rect.bottomRight,
        Offset(rect.right - r, rect.bottom),
        Offset(rect.right, rect.bottom - r),
      ),
    ];
    for (final (_, horizontalEnd, verticalEnd) in corners) {
      final corner = Offset(verticalEnd.dx, horizontalEnd.dy);
      final path = Path()
        ..moveTo(horizontalEnd.dx, horizontalEnd.dy)
        ..lineTo(corner.dx, corner.dy)
        ..lineTo(verticalEnd.dx, verticalEnd.dy);
      canvas.drawPath(path, paint);
    }
  }

  /// 讀取成功時中央的勾勾圖示。
  void _drawCheck(Canvas canvas, Rect rect) {
    final icon = Icons.check_rounded;
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: rect.width * 0.22,
          color: accent,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      rect.center - Offset(painter.width / 2, painter.height / 2),
    );
    painter.dispose();
  }

  /// 取景框下方標籤。
  void _drawLabel(Canvas canvas, Rect rect, String label, bool found) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
          color: found
              ? accent.withValues(alpha: 0.95)
              : Colors.white.withValues(alpha: 0.55),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(rect.center.dx - painter.width / 2, rect.bottom + 10),
    );
    painter.dispose();
  }

  /// 帶光暈的掃描線。
  void _drawScanLine(Canvas canvas, Rect rect) {
    final y = rect.top + rect.height * progress;
    final lineRect = Rect.fromLTWH(rect.left, y - 1.5, rect.width, 3);

    // 光暈
    canvas.drawRect(
      lineRect.inflate(3),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    // 本體（漸層淡出兩端）
    canvas.drawRect(
      lineRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(rect.left, 0),
          Offset(rect.right, 0),
          const [
            Color(0x00FFFFFF),
            Color(0xFFFFFFFF),
            Color(0xFFFFFFFF),
            Color(0x00FFFFFF),
          ],
          const [0.0, 0.2, 0.8, 1.0],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant ScanOverlayPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.leftFound != leftFound ||
      oldDelegate.rightFound != rightFound ||
      oldDelegate.pulse != pulse ||
      oldDelegate.showScanLine != showScanLine;
}
