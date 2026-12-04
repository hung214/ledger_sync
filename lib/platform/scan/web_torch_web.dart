/// web 補光燈切換（舊管線 T82 慣例——track.applyConstraints best-effort）。
///
/// 相機串流由 mobile_scanner 管理（不另開 stream）——video 元素已在 DOM
/// （平台視圖內），`srcObject` 即 MediaStream：取第一條 video track 後
/// `applyConstraints(advanced:[{torch:on}])`。
/// 無補光能力（iPhone Safari）/相機未啟動 → 拋錯 → 回 false（靜默）。
library;

import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// 切換 web 補光燈；[on] true＝開。成功回 true（新的開啟狀態），
/// 無能力/失敗回 false（呼叫端維持原狀態）。
Future<bool> toggleWebTorch({required bool on}) async {
  try {
    final video = web.document.querySelector('video');
    if (video == null) return false;
    final stream =
        (video as web.HTMLVideoElement).srcObject as web.MediaStream?;
    if (stream == null) return false;
    final tracks = stream.getVideoTracks().toDart;
    if (tracks.isEmpty) return false;
    final advanced = <web.MediaTrackConstraintSet>[
      web.MediaTrackConstraintSet(torch: on.toJS),
    ].toJS;
    await tracks.first
        .applyConstraints(web.MediaTrackConstraints(advanced: advanced))
        .toDart;
    return true;
  } catch (_) {
    return false; // 無補光能力（iPhone Safari）／相機未啟動——靜默
  }
}
