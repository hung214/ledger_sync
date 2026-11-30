/// web 靜態圖片條碼偵測（**相機同款辨識環境**——瀏覽器 BarcodeDetector，
/// PM 2026-11-30「圖片匯入改成目前辨識環境」）。
///
/// 依目標平台自動切換實作：
/// - Web：`web_image_barcode_detect_web.dart`
/// - 其他：`web_image_barcode_detect_stub.dart`（native 走
///   `MobileScannerPlatform.analyzeImage`，見 image_qr_scan）
library;

export 'web_image_barcode_detect_stub.dart'
    if (dart.library.js_interop) 'web_image_barcode_detect_web.dart';
