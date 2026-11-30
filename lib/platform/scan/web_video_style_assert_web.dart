/// web 相機預覽樣式重斷言（舊管線 T87——PM 2026-11-25「鏡頭畫面變小；
/// 第二次掃描又更小」之解法移植）。
///
/// 機制：相機重取談判解析度不同／路由往返平台視圖重掛＝`<video>` 內聯
/// 樣式漂移（object-fit:cover 掉回預設 contain）→畫面變小＋左右黑邊。
/// 每 1 秒重斷言（舊管線看門狗節奏）＝任何路徑掉樣式 1 秒內自癒。
library;

import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// 重斷言頁面上所有 `<video>` 之滿版樣式（100%×100%＋object-fit:cover）。
///
/// 本 App 同時僅一個相機 `<video>`（mobile_scanner web 平台視圖內）——
/// 全域查詢即涵蓋。
void assertFullBleedVideoStyles() {
  try {
    final videos = web.document.querySelectorAll('video');
    for (var i = 0; i < videos.length; i++) {
      final v = videos.item(i);
      if (v == null) continue;
      final video = v as web.HTMLVideoElement;
      video.style
        ..width = '100%'
        ..height = '100%'
        ..setProperty('object-fit', 'cover')
        ..setProperty('object-position', 'center');
      // 元素搬移（平台視圖重掛）後 iOS WebKit 可能暫停——自動續播。
      if (video.paused) {
        video.play().toDart.ignore();
      }
    }
  } catch (_) {
    // DOM 不可用（測試/非預期）——靜默。
  }
}
