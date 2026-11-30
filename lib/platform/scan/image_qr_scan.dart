import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:file_selector/file_selector.dart';
import 'package:mobile_scanner/mobile_scanner.dart' show MobileScannerPlatform;

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

import 'invoice_text_codec.dart';
import 'web_image_barcode_detect.dart';

import '../../application/scan/invoice_draft_mapper.dart';
import '../../application/scan/scan_state.dart';
import '../../domain/entities/transaction_draft.dart';

/// **PC／桌面掃描（無相機）＝從圖片檔匯入**（PM 2026-10-29 決策）。
///
/// 相機即時掃描已統一為 camara_QR 方案（`InvoiceCameraScanPage`，
/// PM 2026-11-29）——本類**僅服務照片匯入**：
///
/// 流程：檔案對話框選圖 → 影像內解 QR（原生引擎優先；web/未支援回退
/// 純 Dart `zxing2`＋既有 `image`）→ `InvoiceDraftMapper` 組草稿 →
/// `ReviewPage` 確認入帳。
///
/// - 台灣電子發票左右各一 QR：先在**整張**找，找不到再切成**左右半／
///   上下半／四象限**逐區嘗試（實務上左右碼位於同一列，切半即可分別解出）。
/// - 找不到可辨識的 QR → 回退 `TransactionDraft.blank`（FR-S2：空白確認卡，
///   使用者可手動補）。
/// - 使用者取消選檔 → 回 null（不建立任何草稿）。
class ImageQrScanner {
  const ImageQrScanner();

  /// 選檔（共用；HEIC 由系統引擎直接支援）。
  Future<XFile?> _pickFile() async {
    return openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: '發票／收據圖片',
          extensions: ['png', 'jpg', 'jpeg', 'webp', 'bmp', 'gif', 'heic'],
        ),
      ],
    );
  }

  /// **原生引擎靜態圖分析**（T22，PM 2026-11-23「2077 基準照」主修法）：
  /// Vision（iOS/macOS）/ML Kit（Android）對照片的辨識力**遠勝 zxing2**——
  /// 實測 8 張真實照片：Vision 全數命中，zxing2 僅 1/7。回傳 rawValue 清單；
  /// 不支援（web/Windows）或失敗 → 空（呼叫端回退 zxing2）。
  Future<List<String>> analyzeImageTexts(String path) async {
    if (kIsWeb) return const [];
    try {
      final capture = await MobileScannerPlatform.instance.analyzeImage(path);
      return [
        for (final b in capture?.barcodes ?? const [])
          if ((b.rawValue ?? '').isNotEmpty) b.rawValue!,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// **電子發票匯入**（PM 2026-11-22：**只走 QR**；紙本發票功能已移除
  /// ——PM 2026-11-29）。原生引擎（Vision/ML Kit）→ zxing2 → 空白卡。
  Future<ScannedItem?> pickAndScan() async {
    final file = await _pickFile();
    if (file == null) return null; // 使用者取消
    final bytes = await file.readAsBytes();
    // ① web：瀏覽器 BarcodeDetector（**相機同款辨識環境**——PM 2026-11-30；
    //    Safari 原生解 HEIC、編碼行為與相機一致、辨識力遠勝 zxing2）。
    final webTexts = await detectImageBarcodes(bytes);
    final webDraft = InvoiceDraftMapper.fromTexts(webTexts);
    if (webDraft != null) {
      return ScannedItem(draft: webDraft, photoBytes: bytes);
    }
    // ② 原生引擎（QR 左右碼）。
    final engineTexts = await analyzeImageTexts(file.path);
    final engineDraft = InvoiceDraftMapper.fromTexts(engineTexts);
    if (engineDraft != null) {
      return ScannedItem(draft: engineDraft, photoBytes: bytes);
    }
    // ② zxing2 後備（web/未支援/引擎無命中）。
    return itemFromImage(bytes);
  }

  /// 由影像位元組建立掃描項（可單獨測試；不經檔案對話框）。
  ScannedItem itemFromImage(Uint8List bytes, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final draft =
        draftFromImage(bytes, now: at) ??
        TransactionDraft.blank(at); // 無法辨識 → 空白確認卡（FR-S2）
    return ScannedItem(draft: draft, photoBytes: bytes);
  }

  /// 解 QR → 草稿；無可辨識發票回 null。
  TransactionDraft? draftFromImage(Uint8List bytes, {DateTime? now}) =>
      InvoiceDraftMapper.fromTexts(decodeQrTexts(bytes));

  /// 解出影像中所有 QR 文字（去重、最多 [_maxCodes] 個）。
  ///
  /// 每區先以原尺寸解碼；失敗且區域過大（最長邊 > [_maxDecodeDim]）時
  /// **降採樣重試**——zxing2 對大圖/長邊區域易失靈（PM 2026-11-22 實測：
  /// 手機直式相機幀 1080×1920、實拍照片 3000×4000 的整張/切半皆解不出，
  /// 降採樣至 ≤800 後全數可解，且解碼更快）。
  static List<String> decodeQrTexts(Uint8List bytes) {
    var decoded = img.decodeImage(bytes);
    if (decoded == null) return const [];
    // 大圖預縮放（T11，PM 2026-11-22 實測：12MP 手機照片 9 區純 Dart
    // 解碼可達數十秒）：>2400 先縮——發票 QR 佔寬 ≥1/5 時仍有
    // ~11px/模組，遠高於可解門檻。
    final maxDim = decoded.width > decoded.height
        ? decoded.width
        : decoded.height;
    if (maxDim > 2400) {
      final scale = 2400 / maxDim;
      decoded = img.copyResize(
        decoded,
        width: (decoded.width * scale).round(),
        height: (decoded.height * scale).round(),
      );
    }
    final found = <String>[];
    for (final region in _regions(decoded)) {
      final text =
          _decodeRegion(region) ??
          _decodeDownscaled(region) ??
          // 檔案匯入（離線，無幀率預算）：透印去除變體全試。
          _decodeShowThrough(region);
      if (text != null && !found.contains(text)) found.add(text);
      if (found.length >= _maxCodes) break;
    }
    return found;
  }

  static const int _maxCodes = 4;

  /// 區域解碼之降採樣後備上限（最長邊）。
  static const int _maxDecodeDim = 800;

  /// **透印去除**（PM 2026-11-22：熱感應收據背面印刷透光干擾 QR——
  /// 正面印刷＝深黑、透印＝中灰。硬閾值二值化只留深色筆畫、洗掉灰階
  /// 透印；先降採樣 ≤[_maxDecodeDim]（細碎透印文字在縮圖中自然均化），
  /// 再以多閾值重試 [100, 70]）。
  static String? _decodeShowThrough(img.Image region) {
    final maxDim = region.width > region.height ? region.width : region.height;
    var src = region;
    if (maxDim > _maxDecodeDim) {
      final scale = _maxDecodeDim / maxDim;
      src = img.copyResize(
        region,
        width: (region.width * scale).round(),
        height: (region.height * scale).round(),
      );
    }
    for (final cutoff in const [100, 70]) {
      final text = _decodeRegion(_binarize(src, cutoff));
      if (text != null) return text;
    }
    return null;
  }

  /// 灰階＋硬閾值二值化（< [cutoff] → 黑，其餘 → 白）。
  static img.Image _binarize(img.Image src, int cutoff) {
    final out = img.Image.from(src);
    for (final p in out) {
      final l = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round();
      final v = l < cutoff ? 0 : 255;
      p
        ..r = v
        ..g = v
        ..b = v;
    }
    return out;
  }

  static String? _decodeDownscaled(img.Image region) {
    final maxDim = region.width > region.height ? region.width : region.height;
    if (maxDim <= _maxDecodeDim) return null;
    final scale = _maxDecodeDim / maxDim;
    final small = img.copyResize(
      region,
      width: (region.width * scale).round(),
      height: (region.height * scale).round(),
    );
    return _decodeRegion(small);
  }

  /// 嘗試區域：整張 → 左／右半 → 上／下半 → 四象限（發票雙 QR 多在左右）。
  static Iterable<img.Image> _regions(img.Image src) sync* {
    final w = src.width;
    final h = src.height;
    img.Image crop(int x, int y, int cw, int ch) =>
        img.copyCrop(src, x: x, y: y, width: cw, height: ch);

    yield src;
    if (w >= 40) {
      yield crop(0, 0, w ~/ 2, h);
      yield crop(w ~/ 2, 0, w - w ~/ 2, h);
    }
    if (h >= 40) {
      yield crop(0, 0, w, h ~/ 2);
      yield crop(0, h ~/ 2, w, h - h ~/ 2);
    }
    if (w >= 40 && h >= 40) {
      yield* [
        crop(0, 0, w ~/ 2, h ~/ 2),
        crop(w ~/ 2, 0, w - w ~/ 2, h ~/ 2),
        crop(0, h ~/ 2, w ~/ 2, h - h ~/ 2),
        crop(w ~/ 2, h ~/ 2, w - w ~/ 2, h - h ~/ 2),
      ];
    }
  }

  /// 單一區域解碼（失敗回 null——回退是正常路徑，不拋錯）。
  static String? _decodeRegion(img.Image image) {
    try {
      final rgba = image.convert(numChannels: 4);
      final pixels = rgba
          .getBytes(order: img.ChannelOrder.abgr)
          .buffer
          .asInt32List();
      final source = RGBLuminanceSource(image.width, image.height, pixels);
      final bitmap = BinaryBitmap(HybridBinarizer(source));
      final r = QRCodeReader().decode(bitmap);
      // **繁中亂碼修復**：zxing2 Byte-mode 預設 ISO-8859-1——中文（UTF-8/
      // Big5）亂碼→以 rawBytes／Latin-1 還原鏈還原（recoverInvoiceText；
      // Big5＝web TextDecoder）。rawBytes＝Int8List（有號）→ & 0xFF 轉無號。
      return recoverInvoiceText(
        r.text,
        rawBytes: r.rawBytes?.map((b) => b & 0xFF).toList(),
      );
    } catch (_) {
      return null;
    }
  }
}
