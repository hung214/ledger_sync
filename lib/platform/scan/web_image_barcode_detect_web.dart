/// web 靜態圖片條碼偵測——瀏覽器 BarcodeDetector（相機同款引擎）。
///
/// **為何取代 zxing2**（PM 2026-11-30「改成目前的辨識環境」）：
/// - iPhone 照片＝**HEIC**——純 Dart `image` 套件解不了＝整圖無辨識；
///   `createImageBitmap` 走**瀏覽器原生解碼器**（Safari 原生解 HEIC ✓）
/// - BarcodeDetector＝相機即時掃描同引擎——編碼行為一致（品名還原鏈
///   同一套）、辨識力＝Vision 級（遠勝 zxing2）
///
/// package:web 尚無 Shape Detection 綁定與 createImageBitmap（1.1.2）——
/// 手寫 JS interop（同 big5_decoder_web 之 TextDecoder 模式）。
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// BarcodeDetector 建構器（Shape Detection API；無支援時為 undefined）。
@JS('BarcodeDetector')
external JSObject? get _barcodeDetectorCtor;

extension type _BarcodeDetector._(JSObject _) implements JSObject {
  external factory _BarcodeDetector([_BarcodeDetectorOptions options]);

  external JSPromise<JSArray<_DetectedBarcode>> detect(JSObject source);
}

extension type _BarcodeDetectorOptions._(JSObject _) implements JSObject {
  external factory _BarcodeDetectorOptions({JSArray<JSString>? formats});
}

extension type _DetectedBarcode._(JSObject _) implements JSObject {
  external JSString get rawValue;
}

/// createImageBitmap（package:web 1.1.2 未綁定——手寫）。
extension type _ImageBitmap._(JSObject _) implements JSObject {
  external void close();
}

@JS('createImageBitmap')
external JSPromise<_ImageBitmap> _createImageBitmap(JSObject image);

/// 以瀏覽器 BarcodeDetector 解圖片內 QR 文字。
///
/// 流程：bytes→Blob→createImageBitmap（瀏覽器原生解碼——含 HEIC）→
/// detect→rawValue 清單。無 BarcodeDetector／解碼失敗／無命中→空清單
/// （呼叫端回退既有管線）。
Future<List<String>> detectImageBarcodes(Uint8List bytes) async {
  final ctor = _barcodeDetectorCtor;
  if (ctor == null) return const []; // 無 Shape Detection——回退呼叫端
  _ImageBitmap? bitmap;
  try {
    final detector = _BarcodeDetector(
      _BarcodeDetectorOptions(formats: <JSString>['qr_code'.toJS].toJS),
    );
    final blob = web.Blob([bytes.toJS].toJS);
    bitmap = await _createImageBitmap(blob).toDart;
    final results = await detector.detect(bitmap).toDart;
    return [
      for (final r in results.toDart)
        if ((r.rawValue).toDart.trim().isNotEmpty) (r.rawValue).toDart.trim(),
    ];
  } catch (_) {
    return const []; // 解碼/偵測失敗——回退呼叫端
  } finally {
    try {
      bitmap?.close();
    } catch (_) {}
  }
}
