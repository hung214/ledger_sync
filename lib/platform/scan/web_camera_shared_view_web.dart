/// web 相機共享平台視圖（舊管線架構移植——T87 穩定性的真正來源）。
///
/// **為何不用 mobile_scanner 內建平台視圖**：其 viewType 綁 textureId
/// （每次 start 遞增＝新 div＋新 video 元素）；路由往返（確認清單
/// push/pop）重掛平台視圖時元素／樣式漂移＝畫面變小＋左右黑邊
/// （PM 2026-11-30 實測：樣式看門狗不足以治；**僅 iPhone**——iOS WebKit
/// 對被路由轉場影響的平台視圖重掛行為）。
///
/// **舊管線架構**（camera_stream_web.dart `_sharedVideo`／`_sharedViewType`）：
/// - viewType **常數**（session 級）；
/// - view factory **只註冊一次**，回呼動態抓當前 `<video>`（mobile_scanner
///   重建元素後照樣命中新元素）；
/// - video 元素跨頁面實例重用——Flutter 將其搬入本 slot，串流跟著元素走。
library;

import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

/// session 常數 viewType。
const String kSharedCameraViewType = 'invoice-camera-shared';

var _registered = false;

/// 註冊（冪等）共享相機平台視圖，回傳 viewType。
///
/// 回呼**動態查詢**當前 `<video>`（mobile_scanner 重啟重建元素後，
/// 重新掛載即命中新元素——呼叫端以世代 key 觸發重掛）。
String ensureSharedCameraView() {
  if (!_registered) {
    ui_web.platformViewRegistry.registerViewFactory(kSharedCameraViewType, (
      int viewId,
    ) {
      final v = web.document.querySelector('video');
      return v ?? (web.document.createElement('video') as web.HTMLElement);
    });
    _registered = true;
  }
  return kSharedCameraViewType;
}
