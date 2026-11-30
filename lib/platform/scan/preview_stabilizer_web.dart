/// Web 平台的相機預覽穩定實作（camara_QR dcdb5d4 移植）。
///
/// iOS Safari 已知行為：
/// 1. Flutter Web 的 platform view（含 `<video>`）在頁面轉場被變換後，
///    Safari 可能保留舊的排版狀態，導致預覽尺寸錯亂；
/// 2. `getUserMedia` 串流重啟後，`videoWidth` 要等 metadata 載入才會更新；
/// 3. 頁面進入背景時 Safari 會自動暫停影片，回到前景不會自動恢復播放。
///
/// 本工具會：等 video 拿到實際尺寸 → 必要時恢復播放 →
/// 以寬度微調強制 Safari 重算版面，讓預覽回到正確的 cover 尺寸。
library;

import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// 等待掃描器的 `<video>` 元素就緒並穩定其版面。
Future<void> stabilizeCameraPreview() async {
  for (var attempt = 0; attempt < 30; attempt++) {
    final video = _findVideoElement();
    if (video != null && video.videoWidth > 0) {
      try {
        // Safari 回前景後可能自動暫停，恢復播放。
        if (video.paused) {
          unawaited(video.play().toDart);
        }
        // 寬度微調再還原，強制 Safari 重新排版。
        video.style.width = '100.5%';
        await Future<void>.delayed(const Duration(milliseconds: 16));
        video.style.width = '100%';
      } catch (_) {
        // 樣式操作失敗不影響掃描功能。
      }
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

web.HTMLVideoElement? _findVideoElement() {
  final element = web.document.querySelector('video');
  if (element == null) return null;
  return element as web.HTMLVideoElement;
}
