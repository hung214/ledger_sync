/// 非 Web 平台的 stub：native 相簿匯入走既有引擎管線
/// （`MobileScannerPlatform.analyzeImage`——Vision/ML Kit）。
library;

import 'image_qr_scanner_types.dart';

Future<PickedInvoiceImage?> pickAndDecodeInvoiceImage({
  ImagePickSource source = ImagePickSource.gallery,
}) async => null;
