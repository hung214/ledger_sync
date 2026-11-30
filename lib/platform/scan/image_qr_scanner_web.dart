/// Web 平台的圖片 QR 掃描實作（camara_QR bd2d8fe 移植，PM 2026-11-30）。
///
/// 流程：`<input type="file">` 選取圖片 → Blob → createImageBitmap →
/// 等比縮小繪製到 canvas（最長邊 1800px，兼顧速度與辨識率）→
/// 以 zxing-wasm（IIFE build，`window.ZXingWASM`）解碼；
/// 載入失敗時退回瀏覽器原生 BarcodeDetector（Safari 17+）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// 與 mobile_scanner web 實作相同版本的 zxing-wasm IIFE build。
const String _zxingScriptUrl =
    'https://cdn.jsdelivr.net/npm/zxing-wasm@3.1.6/dist/iife/reader/index.js';

const String _zxingScriptId = 'invoice-qr-zxing-wasm-image';

/// 解碼後的圖片與 QR 值清單。
class PickedInvoiceImage {
  const PickedInvoiceImage({
    required this.bytes,
    required this.qrValues,
    required this.jpegBytes,
  });

  /// 原圖位元組（HEIC/JPEG——**勿直接用於 Image.memory**：iPhone 的 HEIC
  /// 在 Redmi/Chrome 無解碼器＝確認清單建構期炸掉當機，PM 2026-11-30）。
  final Uint8List bytes;

  /// 圖片中所有 QR Code 的原始字串。
  final List<String> qrValues;

  /// canvas 重編碼之 JPEG（1800px 內——**全平台可渲染**，附件/photoBytes 用）。
  final Uint8List? jpegBytes;
}

@JS('ZXingWASM')
external _ZxingModule get _zxingModule;

/// `window.ZXingWASM` 全域物件（由 IIFE build 注入）。
@JS()
extension type _ZxingModule._(JSObject _) implements JSObject {
  external JSPromise<JSArray<_ZxingResult>> readBarcodes(
    web.ImageData data,
    _ZxingOptions options,
  );
}

@JS()
extension type _ZxingResult._(JSObject _) implements JSObject {
  external String? get text;

  external bool get isValid;
}

@JS()
extension type _ZxingOptions._(JSObject _) implements JSObject {
  external factory _ZxingOptions({
    bool tryHarder,
    bool tryRotate,
    bool tryInvert,
  });
}

/// 瀏覽器原生 BarcodeDetector（W3C Shape Detection API，Safari 17+）。
@JS('BarcodeDetector')
extension type _BarcodeDetector._(JSObject _) implements JSObject {
  external factory _BarcodeDetector();

  external JSPromise<JSArray<_NativeBarcode>> detect(JSAny? source);
}

@JS()
extension type _NativeBarcode._(JSObject _) implements JSObject {
  external String get rawValue;
}

/// 開啟相簿選擇器並解碼圖片中的 QR Code。
///
/// 使用者取消選擇時回傳 null；未偵測到任何 QR Code 時回傳空清單。
Future<PickedInvoiceImage?> pickAndDecodeInvoiceImage() async {
  final bytes = await _pickImageBytes();
  if (bytes == null) return null;
  final canvas = await _drawScaledCanvas(bytes);
  final values = await decodeQrCodesFromCanvas(canvas);
  return PickedInvoiceImage(
    bytes: bytes,
    qrValues: values,
    jpegBytes: _canvasToJpegBytes(canvas),
  );
}

/// 解碼指定圖片位元組中的所有 QR Code。
Future<List<String>> decodeQrCodesFromCanvas(
  web.HTMLCanvasElement canvas,
) async {
  try {
    return await _decodeWithZxing(canvas);
  } catch (_) {
    // zxing-wasm 載入失敗（如離線）時，退回原生 API。
    return _decodeWithNativeBarcodeDetector(canvas);
  }
}

/// canvas → JPEG 位元組（toDataURL 同步編碼——1800px 內，全平台可渲染）。
Uint8List? _canvasToJpegBytes(web.HTMLCanvasElement canvas) {
  try {
    final dataUrl = canvas.toDataUrl('image/jpeg', 0.8);
    final b64 = dataUrl.split(',').last;
    return base64Decode(b64);
  } catch (_) {
    return null;
  }
}

// ── 檔案選擇 ───────────────────────────────────────────────────────────

Future<Uint8List?> _pickImageBytes() {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*';

  final completer = Completer<Uint8List?>();

  input.addEventListener(
    'change',
    ((web.Event _) {
      final file = input.files?.item(0);
      if (file == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      unawaited(
        file.arrayBuffer().toDart.then((buffer) {
          if (!completer.isCompleted) {
            completer.complete(buffer.toDart.asUint8List());
          }
        }),
      );
    }).toJS,
  );
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS,
  );

  web.document.body!.appendChild(input);
  input.click();
  return completer.future.whenComplete(() {
    input.remove();
  });
}

// ── 圖片繪製 ───────────────────────────────────────────────────────────

Future<web.HTMLCanvasElement> _drawScaledCanvas(Uint8List bytes) async {
  final blob = web.Blob(
    <web.BlobPart>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: _sniffImageMime(bytes)),
  );
  final bitmap = await web.window.createImageBitmap(blob).toDart;

  const maxDimension = 1800;
  final longest = math.max(bitmap.width, bitmap.height);
  final scale = longest > maxDimension ? maxDimension / longest : 1.0;
  final width = (bitmap.width * scale).round();
  final height = (bitmap.height * scale).round();

  final canvas = web.HTMLCanvasElement()
    ..width = width
    ..height = height;
  final context = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  context.drawImage(bitmap, 0, 0, width, height);
  bitmap.close();
  return canvas;
}

/// 依位元組特徵判斷圖片格式（createImageBitmap 依賴正確的 MIME）。
String _sniffImageMime(Uint8List bytes) {
  if (bytes.length < 12) return 'image/jpeg';
  if (bytes[0] == 0xFF && bytes[1] == 0xD8) return 'image/jpeg';
  if (bytes[0] == 0x89 && bytes[1] == 0x50) return 'image/png';
  if (bytes[0] == 0x47 && bytes[1] == 0x49) return 'image/gif';
  if (bytes[0] == 0x42 && bytes[1] == 0x4D) return 'image/bmp';
  if (bytes[0] == 0x52 && bytes[8] == 0x57) return 'image/webp'; // RIFF....WEBP
  if (bytes[4] == 0x66 && bytes[5] == 0x74) return 'image/heic'; // ....ftyp
  return 'image/jpeg';
}

// ── 解碼引擎 ───────────────────────────────────────────────────────────

Future<List<String>> _decodeWithZxing(web.HTMLCanvasElement canvas) async {
  await _ensureZxingWasmLoaded();

  final context = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  final imageData = context.getImageData(0, 0, canvas.width, canvas.height);
  final results = await _zxingModule
      .readBarcodes(
        imageData,
        _ZxingOptions(tryHarder: true, tryRotate: true, tryInvert: false),
      )
      .toDart;

  return <String>[
    for (final result in results.toDart)
      if (result.isValid && (result.text ?? '').isNotEmpty) result.text!,
  ];
}

bool _hasNativeBarcodeDetector() =>
    globalContext.getProperty('BarcodeDetector'.toJS).isUndefinedOrNull ==
    false;

Future<List<String>> _decodeWithNativeBarcodeDetector(
  web.HTMLCanvasElement canvas,
) async {
  if (!_hasNativeBarcodeDetector()) {
    throw Exception('此瀏覽器不支援圖片 QR 解碼（原生 API 與 zxing-wasm 皆不可用）');
  }
  final detections = await _BarcodeDetector().detect(canvas).toDart;
  return <String>[
    for (final detection in detections.toDart)
      if (detection.rawValue.isNotEmpty) detection.rawValue,
  ];
}

Future<void> _ensureZxingWasmLoaded() async {
  if (globalContext.getProperty('ZXingWASM'.toJS).isUndefinedOrNull == false) {
    return; // 已載入（可能由掃描器的 fallback 載入）
  }
  if (web.document.querySelector('script#$_zxingScriptId') != null) {
    return; // 載入中，等下一輪
  }

  final completer = Completer<void>();
  final script = web.HTMLScriptElement()
    ..id = _zxingScriptId
    ..async = true
    ..crossOrigin = 'anonymous'
    ..src = _zxingScriptUrl
    ..onload = ((web.Event _) {
      if (!completer.isCompleted) completer.complete();
    }).toJS
    ..onerror = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('zxing-wasm 腳本載入失敗'));
      }
    }).toJS;

  web.document.head!.appendChild(script);
  await completer.future.timeout(const Duration(seconds: 20));
}
