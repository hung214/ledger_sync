/// web 補光燈切換（舊管線慣例移植——applyConstraints best-effort）。
///
/// 依目標平台自動切換實作：
/// - Web：`web_torch_web.dart`
/// - 其他：`web_torch_stub.dart`（native 走 mobile_scanner toggleTorch）
library;

export 'web_torch_stub.dart'
    if (dart.library.js_interop) 'web_torch_web.dart';
