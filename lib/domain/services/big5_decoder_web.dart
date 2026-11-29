/// Web 平台的 Big5 還原實作。
///
/// QR Code 讀取器（BarcodeDetector / zxing-wasm）讀出 Big5 位元組時，
/// 通常會以 Latin-1（每 byte 一個碼點 ≤ 0xFF 的字元）方式呈現成亂碼字串。
/// 這裡將字串還原回位元組，再交給瀏覽器內建的 TextDecoder('big5') 解碼。
library;

import 'dart:js_interop';

/// 瀏覽器內建 TextDecoder 的最小 JS interop 包裝。
@JS('TextDecoder')
extension type _TextDecoder._(JSObject _) implements JSObject {
  external factory _TextDecoder(JSString label);

  external JSString decode(JSObject data);
}

/// `Uint8Array.from(arrayLike)`。
@JS('Uint8Array.from')
external JSUint8Array _uint8ArrayFromList(JSArray<JSNumber> values);

/// 嘗試將疑似被 Latin-1 解碼的 Big5 字串還原為可讀中文。
///
/// 條件不符（含非 Latin-1 碼點、解碼失敗）時回傳 null，呼叫端應沿用原字串。
String? tryDecodeBig5(String input) {
  if (input.isEmpty) return null;

  final units = input.codeUnits;
  for (final unit in units) {
    // 含 Unicode 取代符或超出 Latin-1 範圍，代表不是單純的 byte->char 映射。
    if (unit > 0xFF) return null;
  }

  try {
    final bytes = _uint8ArrayFromList(
      <JSNumber>[for (final unit in units) unit.toJS].toJS,
    );
    return _TextDecoder('big5'.toJS).decode(bytes).toDart;
  } catch (_) {
    return null;
  }
}
