/// 非 Web 平台 no-op（native 走 mobile_scanner controller.toggleTorch）。
Future<bool> toggleWebTorch({required bool on}) async => false;
