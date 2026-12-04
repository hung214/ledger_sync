/// Big5 解碼輔助：在 Web 平台利用瀏覽器內建 TextDecoder('big5') 還原
/// 被 QR Code 讀取器以 Latin-1 方式解碼的 Big5 位元組。
///
/// 依目標平台自動切換實作（camara_QR 方案，PM 2026-11-29）：
/// - Web：`big5_decoder_web.dart`（TextDecoder）
/// - 其他：`big5_decoder_stub.dart`（不支援，原樣回傳 null）
library;

export 'big5_decoder_stub.dart'
    if (dart.library.js_interop) 'big5_decoder_web.dart';
