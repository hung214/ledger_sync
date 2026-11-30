/// web 相機預覽樣式看門狗（相機顯示自管配套——舊管線 T87 慣例移植）。
///
/// 依目標平台自動切換實作：
/// - Web：`web_video_style_assert_web.dart`（querySelectorAll 重斷言）
/// - 其他：`web_video_style_assert_stub.dart`（no-op）
library;

export 'web_video_style_assert_stub.dart'
    if (dart.library.js_interop) 'web_video_style_assert_web.dart';
