/// 相機預覽穩定器：修復 iOS Safari 在頁面轉場 / 串流重啟後
/// `<video>` 元素尺寸錯亂、畫面停格的問題（camara_QR dcdb5d4 移植）。
///
/// 依目標平台自動切換實作：
/// - Web：`preview_stabilizer_web.dart`
/// - 其他：`preview_stabilizer_stub.dart`（無需處理）
library;

export 'preview_stabilizer_stub.dart'
    if (dart.library.js_interop) 'preview_stabilizer_web.dart';
