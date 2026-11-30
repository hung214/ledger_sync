/// 非 Web 平台 no-op（native 走 `MobileScannerPlatform.analyzeImage`）。
library;

import 'dart:typed_data';

Future<List<String>> detectImageBarcodes(Uint8List bytes) async => const [];
