import 'dart:async';

import 'package:flutter/services.dart';

/// 觸覺回饋 native（PM 2026-12-05：對齊 PWA——web 有 navigator.vibrate，
/// 原生補 HapticFeedback.mediumImpact＝掃描成功的明確觸感；零新依賴，
/// iOS/Android 生效、macOS/Windows 平台通道靜默忽略）。
void vibrateSuccess() {
  // 平台通道呼叫 fire-and-forget——不阻塞掃描主流程。
  unawaited(HapticFeedback.mediumImpact());
}
