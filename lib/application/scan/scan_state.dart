import 'package:flutter/foundation.dart';

import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/transaction_draft.dart';
import '../providers.dart';
import 'attachment_store.dart';
import 'blob_store.dart';

/// 掃描管線狀態（F03-FE；SDD §5.4 ReceiptPipeline 呈現面）。
///
/// 注入約定（同 dbProvider）：測試以 fake 回放 override/直呼 notifier
/// （dsl「影像回放注入掃描器」——QR/OCR 引擎為平台層，FE 情境以解析結果
/// 注入驗 UI 流程；行動相機接線 mobile_scanner 屬 acceptance 走查前補）。

/// 掃描結果暫存（連拍：每掃一張 add 一筆；「完成掃描」進確認清單）。
final scanDraftsProvider =
    NotifierProvider<ScanDraftsNotifier, List<ScannedItem>>(
      ScanDraftsNotifier.new,
    );

class ScannedItem {
  const ScannedItem({required this.draft, this.photoBytes, this.ocrBox});

  /// 解析草稿（QR：InvoiceQrParser；OCR：ReceiptFieldExtractor；回退：blank）。
  final TransactionDraft draft;

  /// 掃描影像（附件來源；null＝無原圖——手動輸入）。
  final Uint8List? photoBytes;

  /// OCR 辨識行區域（**正規化 0~1**，top-left 原點——確認卡照片上框出
  /// 辨識位置；T21，PM 2026-11-23。null＝無）。
  final Rect? ocrBox;
}

class ScanDraftsNotifier extends Notifier<List<ScannedItem>> {
  @override
  List<ScannedItem> build() => const [];

  /// 掃到一張（影像回放注入點＝掃描器回呼契約）。
  void add(ScannedItem item) => state = [...state, item];

  /// 開新掃描回合（進掃描頁時清空）。
  void reset() => state = const [];

  /// 移除單張（確認卡存檔後——**只移除該張**，不清其他待掃；
  /// PM 2026-11-22：縮圖可點擊編輯，存檔不清同回合其他項目）。
  void removeItem(ScannedItem item) => state = [
    for (final e in state)
      if (!identical(e, item)) e,
  ];
}

/// 相機可用性（FR-S6：無相機裝置 → 掃描導向相簿/檔案匯入）。
/// **camara_QR 方案（PM 2026-11-29）**：web PWA／iOS／Android／macOS 皆走
/// mobile_scanner 統一掃描頁＝true；Windows 不支援該套件＝false（檔案匯入）。
final cameraAvailableProvider = NotifierProvider<CameraAvailableNotifier, bool>(
  CameraAvailableNotifier.new,
);

class CameraAvailableNotifier extends Notifier<bool> {
  @override
  bool build() =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.macOS;

  void set(bool available) => state = available;
}

/// 附件索引（交易 id 集合；明細 📷 標記用——儲存附件後 refresh）。
final attachmentTxIdsProvider =
    NotifierProvider<AttachmentTxIdsNotifier, Set<String>>(
      AttachmentTxIdsNotifier.new,
    );

class AttachmentTxIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => _collect();

  Set<String> _collect() {
    final db = ref.watch(dbProvider);
    return {
      for (final row in db.allAttachments())
        if (row.deletedAt == null) row.transactionId,
    };
  }

  /// 附件落地後刷新（ReviewPage 儲存呼叫）。
  void refresh() => state = _collect();
}

/// 附件 Blob 儲存（P4 平台分流）：native＝main() 以
/// `newBlobStore(dirPath: blobs 目錄)` override；web＝`newBlobStore()`（IndexedDB）。
final blobStoreProvider = Provider<BlobStore>((ref) {
  throw UnimplementedError('blobStoreProvider 須於 main() 或測試 override 注入');
});

/// 附件儲存服務（FR-S4；BE S5 已驗壓縮/定址契約——FE 為接線）。
final attachmentStoreProvider = Provider(
  (ref) => AttachmentStore(ref.watch(dbProvider), ref.watch(blobStoreProvider)),
);

/// 相簿/檔案匯入管線 seam（FR-S6 桌面路徑）：生產＝檔案選擇器＋OCR 引擎
/// （平台層）；測試 override 回放 T-H6 fixture。回 null＝使用者取消。
final importPipelineProvider = Provider<Future<ScannedItem?> Function()>((ref) {
  throw UnimplementedError('importPipelineProvider 須於生產/測試 override 注入');
});
