/// 非 Web 平台的 stub：native 相簿匯入走既有引擎管線
/// （`MobileScannerPlatform.analyzeImage`——Vision/ML Kit）。
library;

import 'dart:typed_data';

class PickedInvoiceImage {
  const PickedInvoiceImage({required this.bytes, required this.qrValues});

  final Uint8List bytes;
  final List<String> qrValues;
}

Future<PickedInvoiceImage?> pickAndDecodeInvoiceImage() async => null;
