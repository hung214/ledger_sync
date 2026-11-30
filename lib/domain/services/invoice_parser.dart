/// 台灣紙本電子發票 QR Code 解析器（camara_QR 方案，PM 2026-11-29——
/// 自 PM 獨立專案移植，掃描/解析層以此為**唯一**實作）。
///
/// 規格來源：財政部《電子發票證明聯一維及二維條碼規格說明》Ver 1.9。
///
/// 左側 QR Code 前 77 碼為固定票頭，第 78 碼起為明細區；
/// 右側 QR Code 以 `**` 開頭，內容為左碼不敷記載的明細接續。
/// 兩者必須合併後才能解析完整消費明細。
///
/// 相較舊 `InvoiceQrParser`（已退役）之強化：
/// - **編碼參數感知**：0＝Big5（Latin-1 亂碼逐品目還原）、2＝Base64
///   （右碼整段與逐品目皆可）、1/3＝UTF-8；
/// - **嚴格三碼一組對齊**（品名:數量:單價）——不再靠「非純數值欄」猜測；
/// - **跨碼斷項**自然合併（左碼尾接右碼頭，含 Base64 變體）；
/// - **右碼重複標頭**（少數加值中心非官方格式）自動跳過。
library;

import 'dart:convert';

import '../entities/invoice.dart';

import 'big5_decoder.dart';

class InvoiceParser {
  InvoiceParser._();

  /// 票頭固定長度（字軌10 + 日期7 + 隨機碼4 + 銷售額8 + 總計額8 +
  /// 買方8 + 賣方8 + 加密驗證24）。
  static const int headerLength = 77;

  /// 發票字軌格式：2 碼大寫英文 + 8 碼數字。
  static final RegExp _invoiceNumberPattern = RegExp(r'^[A-Z]{2}\d{8}$');

  /// Base64 字元集。
  static final RegExp _base64Pattern = RegExp(r'^[A-Za-z0-9+/]+={0,2}$');

  /// 解析左右兩個 QR Code 內容。
  ///
  /// [left] 為左側 QR Code 完整內容（≥ 77 碼）；
  /// [right] 為右側 QR Code 內容（以 `**` 開頭，可為 null / 空白 / 僅 `**`）。
  /// 僅提供 [left] 時仍可解析票頭與左碼內的明細（[Invoice.isComplete] 為 false）。
  static InvoiceParseResult parse({
    required String left,
    String? right,
    DateTime? scannedAt,
  }) {
    final normalizedLeft = left.trim();
    if (normalizedLeft.length < headerLength) {
      return InvoiceParseResult.failure(
        '左側 QR Code 內容長度不足（${normalizedLeft.length} 碼，規格需 ≥ $headerLength 碼）',
      );
    }

    final warnings = <String>[];

    // ── 1. 票頭 77 碼固定欄位 ──────────────────────────────────────────
    final invoiceNumber = normalizedLeft.substring(0, 10);
    if (!_invoiceNumberPattern.hasMatch(invoiceNumber)) {
      return InvoiceParseResult.failure(
        '發票字軌格式不符（前 10 碼為「$invoiceNumber」），'
        '可能掃到非電子發票的 QR Code',
      );
    }

    final dateRaw = normalizedLeft.substring(10, 17);
    if (int.tryParse(dateRaw) == null) {
      warnings.add('發票日期格式異常（$dateRaw）');
    }

    final randomCode = normalizedLeft.substring(17, 21);
    final salesAmount =
        int.tryParse(normalizedLeft.substring(21, 29), radix: 16) ?? 0;
    final totalAmount =
        int.tryParse(normalizedLeft.substring(29, 37), radix: 16) ?? 0;
    if (normalizedLeft.substring(21, 29).contains(RegExp(r'[^0-9a-fA-F]')) ||
        normalizedLeft.substring(29, 37).contains(RegExp(r'[^0-9a-fA-F]'))) {
      warnings.add('金額欄位非 16 進位格式，金額可能不正確');
    }

    final buyerTaxId = normalizedLeft.substring(37, 45);
    final sellerTaxId = normalizedLeft.substring(45, 53);

    // ── 2. 左碼明細區（第 78 碼起）：:自用區:品目數:總筆數:編碼:品目... ──
    final detail = normalizedLeft.substring(headerLength);
    var fields = detail.split(':');
    // 第 78 碼固定是冒號分隔符，split 後會產生空字串開頭，移除之。
    if (fields.isNotEmpty && fields.first.isEmpty) {
      fields = fields.sublist(1);
    }

    String selfUseArea = '';
    int? itemCountInQr;
    int? itemTotalCount;
    int? encoding;

    if (fields.length >= 3 &&
        _isInt(fields[0]) &&
        _isInt(fields[1]) &&
        _isInt(fields[2])) {
      // 無自用區的變體格式。
      itemCountInQr = int.tryParse(fields[0]);
      itemTotalCount = int.tryParse(fields[1]);
      encoding = int.tryParse(fields[2]);
      fields = fields.sublist(3);
    } else if (fields.length >= 4) {
      selfUseArea = fields[0];
      itemCountInQr = int.tryParse(fields[1]);
      itemTotalCount = int.tryParse(fields[2]);
      encoding = int.tryParse(fields[3]);
      fields = fields.sublist(4);
    } else {
      warnings.add('明細區標頭不完整，僅解析基本資訊');
      fields = const <String>[];
    }

    // ── 3. 右碼處理與合併 ──────────────────────────────────────────────
    final hasRight = right != null && right.trim().isNotEmpty;
    var rightClean = '';
    if (hasRight) {
      final trimmedRight = right.trim();
      rightClean = trimmedRight.startsWith('**')
          ? trimmedRight.substring(2)
          : trimmedRight;
      if (rightClean.isEmpty) {
        // 右碼僅含起始符號 **，代表明細全在左碼。
      } else if (encoding == 2 && !rightClean.startsWith(':')) {
        // Base64 模式：官方範例中右碼整段為 Base64，需先解碼再合併。
        final decoded = _tryBase64Utf8(rightClean);
        if (decoded != null) {
          rightClean = decoded;
        } else {
          warnings.add('右碼 Base64 解碼失敗，明細可能不完整');
        }
      }
    }

    // 左碼尾端若以冒號結尾會殘留空欄位；右碼以冒號開頭會殘留空欄位，
    // 兩者皆為欄位分隔符，合併前各移除一個以保持三碼一組的對齊。
    final tailFields = <String>[...fields];
    if (tailFields.isNotEmpty && tailFields.last.trim().isEmpty) {
      tailFields.removeLast();
    }

    if (rightClean.isNotEmpty) {
      var rightFields = rightClean.split(':');
      if (rightFields.isNotEmpty && rightFields.first.isEmpty) {
        rightFields = rightFields.sublist(1);
      }

      // 相容少數加值中心「右碼重複標頭」的非官方格式：
      // 僅在左碼明細恰為三的倍數（未斷在品目中間）時嘗試偵測。
      if (tailFields.length % 3 == 0) {
        final skip = _repeatedHeaderLength(rightFields);
        if (skip > 0) {
          warnings.add('右碼含重複標頭欄位，已自動跳過（非官方格式）');
          rightFields = rightFields.sublist(skip);
        }
      }

      tailFields.addAll(rightFields);
    }

    // ── 4. 三碼一組解析品目 ────────────────────────────────────────────
    final items = <InvoiceItem>[];
    var nameDecodeFailed = false;
    for (var i = 0; i + 2 < tailFields.length; i += 3) {
      final name = _decodeItemName(tailFields[i], encoding, () {
        nameDecodeFailed = true;
      });
      final quantity = double.tryParse(tailFields[i + 1].trim());
      final unitPrice = double.tryParse(tailFields[i + 2].trim());
      if (quantity == null || unitPrice == null) {
        warnings.add('第 ${items.length + 1} 筆品目「$name」數量或單價格式異常');
      }
      items.add(
        InvoiceItem(
          name: name,
          quantity: quantity ?? 0,
          unitPrice: unitPrice ?? 0,
        ),
      );
    }
    if (nameDecodeFailed) {
      warnings.add('部分品名編碼解碼失敗，可能出現亂碼');
    }
    if (tailFields.length % 3 != 0) {
      warnings.add('明細欄位數非三的倍數，最後一筆品目可能不完整');
    }

    // ── 5. 完整性檢查 ──────────────────────────────────────────────────
    if (itemTotalCount != null && items.length < itemTotalCount) {
      warnings.add('QR Code 僅記載 ${items.length}/$itemTotalCount 筆品目，完整明細請參考紙本');
    }

    final invoice = Invoice(
      invoiceNumber: invoiceNumber,
      invoiceDateRaw: dateRaw,
      randomCode: randomCode,
      salesAmount: salesAmount,
      totalAmount: totalAmount,
      buyerTaxId: buyerTaxId,
      sellerTaxId: sellerTaxId,
      selfUseArea: selfUseArea,
      itemCountInQr: itemCountInQr,
      itemTotalCount: itemTotalCount,
      encodingType: encoding,
      items: items,
      isComplete: hasRight,
      warnings: warnings,
      scannedAt: scannedAt ?? DateTime.now(),
    );

    return InvoiceParseResult.success(invoice);
  }

  /// 從多個 QR Code 原始值中挑出（左碼, 右碼）（camara_QR bd2d8fe 移植）。
  ///
  /// 分類規則：以 `**` 開頭為右碼；長度 ≥ 77 碼為左碼（取最長者，
  /// 明細通常越完整越好）。其餘值（例如一般網址 QR）忽略。
  /// 回傳的兩個值皆可能為 null（未找到）。
  static (String?, String?) pickLeftRight(List<String> values) {
    String? left;
    String? right;
    for (final value in values) {
      final text = value.trim();
      if (text.isEmpty) continue;
      if (text.startsWith('**')) {
        right ??= text;
      } else if (text.length >= headerLength) {
        if (left == null || text.length > left.length) left = text;
      }
    }
    return (left, right);
  }

  /// 偵測右碼開頭是否重複了標頭欄位，回傳應跳過的欄位數（0 = 無）。
  ///
  /// 支援兩種形狀：
  /// - `品目數:總筆數:編碼:品名...`（跳 3 欄）
  /// - `自用區:品目數:總筆數:編碼:品名...`（跳 4 欄）
  static int _repeatedHeaderLength(List<String> fields) {
    if (fields.length < 4) return 0;

    final f0IsInt = _isInt(fields[0]);
    final f1IsInt = _isInt(fields[1]);
    final f2IsInt = _isInt(fields[2]);

    if (!f0IsInt && f1IsInt && f2IsInt && _isEncodingDigit(fields[3])) {
      if (fields.length >= 5 && !_isInt(fields[4])) {
        return 4; // 含自用區的完整標頭
      }
      return 0;
    }

    if (f0IsInt && f1IsInt && f2IsInt && !_isInt(fields[3])) {
      return 3; // 無自用區的標頭
    }

    return 0;
  }

  /// 是否為合法的中文編碼參數（單一數字 0-3）。
  static bool _isEncodingDigit(String value) {
    final v = value.trim();
    return v.length == 1 && int.tryParse(v) != null && int.parse(v) <= 3;
  }

  static bool _isInt(String value) => int.tryParse(value.trim()) != null;

  /// 依編碼參數還原品名。
  static String _decodeItemName(
    String raw,
    int? encoding,
    void Function() onFailed,
  ) {
    switch (encoding) {
      case 2:
        // 右碼 Base64 blob 解碼後的品名已是純文字（含非 ASCII 字元），直接採用。
        if (raw.codeUnits.any((unit) => unit > 0x7F)) return raw;
        final decoded = _tryBase64Utf8(raw);
        if (decoded != null) return decoded;
        onFailed();
        return raw;
      case 0:
        final big5 = tryDecodeBig5(raw);
        if (big5 != null) return big5;
        // 碼點超出可還原範圍時保留原字串，不視為失敗（可能本來就是 ASCII）。
        if (raw.codeUnits.any((unit) => unit > 0x7F)) {
          onFailed();
        }
        return raw;
      case 1:
      case 3:
        // **Latin-1 亂碼 → UTF-8 還原**（PM 2026-11-30「中文字會變亂碼」增補）：
        // 部分引擎（BarcodeDetector/zxing）以 Latin-1 呈現 UTF-8 位元組——
        // 純 Dart utf8 嚴格解碼即可還原；正確 UTF-8 字串（含 >0xFF 碼點）
        // 與純 ASCII 原樣通過（不誤傷）。
        return _repairUtf8Mojibake(raw) ?? raw;
      default:
        return _repairUtf8Mojibake(raw) ?? raw;
    }
  }

  /// Latin-1 亂碼 → UTF-8 嚴格還原；不滿足條件（純 ASCII、含 U+FFFD／
  /// 非 Latin-1 碼點＝位元組已丟、嚴格解碼失敗）回 null＝原樣。
  static String? _repairUtf8Mojibake(String raw) {
    final units = raw.codeUnits;
    var hasHighByte = false;
    for (final unit in units) {
      if (unit > 0xFF) return null; // U+FFFD 等——位元組已丟，不可還原
      if (unit > 0x7F) hasHighByte = true;
    }
    if (!hasHighByte) return null; // 純 ASCII——無需還原
    try {
      return utf8.decode(units, allowMalformed: false);
    } on FormatException {
      return null;
    }
  }

  /// 嚴格 Base64 → UTF-8 解碼；字元集或長度不符、解碼失敗皆回傳 null。
  static String? _tryBase64Utf8(String input) {
    final value = input.trim();
    if (value.isEmpty || value.length % 4 != 0) return null;
    if (!_base64Pattern.hasMatch(value)) return null;
    try {
      final bytes = base64.decode(value);
      return utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      return null;
    }
  }
}
