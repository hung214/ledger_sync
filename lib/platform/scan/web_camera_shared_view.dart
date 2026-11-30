/// web 相機共享平台視圖（session 單例元素＋常數 viewType——舊管線架構移植）。
///
/// 依目標平台自動切換實作：
/// - Web：`web_camera_shared_view_web.dart`
/// - 其他：`web_camera_shared_view_stub.dart`（native 走 MobileScanner widget）
library;

export 'web_camera_shared_view_stub.dart'
    if (dart.library.js_interop) 'web_camera_shared_view_web.dart';
