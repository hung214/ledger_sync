/// 掃描取景框：左右兩個 QR Code 引導框 + 掃描線動畫（camara_QR 方案移植）。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 計算左右取景框在畫布上的位置。
class ScanWindowGeometry {
  ScanWindowGeometry({
    required this.leftRect,
    required this.rightRect,
    required this.bracketLength,
  });

  final Rect leftRect;
  final Rect rightRect;
  final double bracketLength;

  static ScanWindowGeometry compute(Size size) {
    final horizontalMargin = size.width * 0.06;
    final gap = 16.0;
    final windowWidth = (size.width - horizontalMargin * 2 - gap) / 2;
    final windowHeight = windowWidth; // 發票 QR Code 為正方形
    final top = size.height * 0.24;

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
      bracketLength: math.min(24, windowWidth * 0.16),
    );
  }
}

/// 疊加在相機預覽上的取景框繪製。
class ScanOverlayPainter extends CustomPainter {
  ScanOverlayPainter({
    required this.progress,
    required this.leftFound,
    required this.rightFound,
  });

  /// 掃描線位置（0~1）。
  final double progress;
  final bool leftFound;
  final bool rightFound;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = ScanWindowGeometry.compute(size);

    // 半透明遮罩 + 挖洞
    final scrimPaint = Paint()..color = const Color(0x99000000);
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(
        RRect.fromRectAndRadius(geometry.leftRect, const Radius.circular(14)),
      )
      ..addRRect(
        RRect.fromRectAndRadius(geometry.rightRect, const Radius.circular(14)),
      );
    canvas.drawPath(path, scrimPaint);

    _drawWindow(canvas, geometry.leftRect, geometry.bracketLength, leftFound);
    _drawWindow(canvas, geometry.rightRect, geometry.bracketLength, rightFound);

    _drawScanLine(canvas, geometry.leftRect, leftFound);
    _drawScanLine(canvas, geometry.rightRect, rightFound);
  }

  void _drawWindow(Canvas canvas, Rect rect, double bracket, bool found) {
    final color = found ? const Color(0xFF4CAF50) : Colors.white;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    // 四個角落的 L 形括號
    final corners = <(Offset, Offset, Offset)>[
      (
        rect.topLeft,
        Offset(rect.left + bracket, rect.top),
        Offset(rect.left, rect.top + bracket),
      ),
      (
        rect.topRight,
        Offset(rect.right - bracket, rect.top),
        Offset(rect.right, rect.top + bracket),
      ),
      (
        rect.bottomLeft,
        Offset(rect.left + bracket, rect.bottom),
        Offset(rect.left, rect.bottom - bracket),
      ),
      (
        rect.bottomRight,
        Offset(rect.right - bracket, rect.bottom),
        Offset(rect.right, rect.bottom - bracket),
      ),
    ];
    for (final (_, horizontalEnd, verticalEnd) in corners) {
      canvas.drawLine(horizontalEnd, verticalEnd, paint);
    }

    if (found) {
      final fill = Paint()..color = const Color(0x264CAF50);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(14)),
        fill,
      );
    }
  }

  void _drawScanLine(Canvas canvas, Rect rect, bool found) {
    final y = rect.top + rect.height * progress;
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
      ).createShader(Rect.fromLTWH(rect.left, y, rect.width, 2))
      ..strokeWidth = 2;
    canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), paint);
  }

  @override
  bool shouldRepaint(covariant ScanOverlayPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.leftFound != leftFound ||
      oldDelegate.rightFound != rightFound;
}
