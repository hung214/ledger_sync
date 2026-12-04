/// 圖片 QR 掃描的共用型別（camara_QR 244c742 移植）。
library;

import 'dart:typed_data';

/// 圖片來源：相簿挑選或直接開啟相機拍照。
enum ImagePickSource {
  /// 開啟系統相簿／檔案選擇器（iOS 會提供「拍照 / 照片圖庫」選單）。
  gallery,

  /// 直接開啟後置鏡頭拍照（`capture="environment"`）。
  camera,
}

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
