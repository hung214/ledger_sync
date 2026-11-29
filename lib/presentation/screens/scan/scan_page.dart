import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/scan/scan_state.dart';
import 'import_page.dart';
import 'invoice_camera_scan_page.dart';

/// 掃描入口路由（FR-S6）：**全平台統一電子發票掃描**（camara_QR 方案，
/// PM 2026-11-29）——web PWA／Android／iOS／macOS 皆走 mobile_scanner
/// 即時相機掃描頁；無相機裝置（Windows／部分桌面）→ 相簿/檔案匯入。
Future<void> openScanFlow(BuildContext context, WidgetRef ref) {
  final hasCamera = ref.read(cameraAvailableProvider);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          hasCamera ? const InvoiceCameraScanPage() : const ImportPage(),
    ),
  );
}
