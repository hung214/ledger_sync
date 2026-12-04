/// 由圖片（相簿照片或直接拍照）掃描 QR Code 的服務（camara_QR 移植）。
///
/// 在 Web 平台以隱藏的 `<input type="file">` 開啟系統相簿選擇器或
/// 後置鏡頭拍照（`capture="environment"`），將圖片繪製到 canvas 後
/// 交由 zxing-wasm（原生 BarcodeDetector 備援）解碼。
///
/// 依目標平台自動切換實作：
/// - Web：`image_qr_scanner_web.dart`
/// - 其他：`image_qr_scanner_stub.dart`
library;

export 'image_qr_scanner_types.dart';
export 'image_qr_scanner_stub.dart'
    if (dart.library.js_interop) 'image_qr_scanner_web.dart';
