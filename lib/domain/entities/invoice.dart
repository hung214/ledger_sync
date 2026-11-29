/// 台灣紙本電子發票資料模型（camara_QR 方案，PM 2026-11-29）。
///
/// 依財政部《電子發票證明聯一維及二維條碼規格說明》Ver 1.9 定義。
library;

import 'package:flutter/foundation.dart';

/// 發票明細中的一個品項。
@immutable
class InvoiceItem {
  const InvoiceItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  /// 品名（已依編碼參數解碼為可讀文字）。
  final String name;

  /// 數量。
  final double quantity;

  /// 單價。
  final double unitPrice;

  /// 小計（數量 × 單價）。
  double get amount => quantity * unitPrice;

  @override
  String toString() => '$name x$quantity @$unitPrice';
}

/// 一張解析完成的電子發票。
@immutable
class Invoice {
  const Invoice({
    required this.invoiceNumber,
    required this.invoiceDateRaw,
    required this.randomCode,
    required this.salesAmount,
    required this.totalAmount,
    required this.buyerTaxId,
    required this.sellerTaxId,
    this.selfUseArea = '',
    this.itemCountInQr,
    this.itemTotalCount,
    this.encodingType,
    this.items = const <InvoiceItem>[],
    this.isComplete = false,
    this.warnings = const <String>[],
    required this.scannedAt,
  });

  /// 發票字軌號碼（10 碼，如 AB12345678）。
  final String invoiceNumber;

  /// 發票開立日期原始值（民國年 YYYMMDD，7 碼）。
  final String invoiceDateRaw;

  /// 4 碼隨機碼。
  final String randomCode;

  /// 未稅銷售額（16 進位還原後）。
  final int salesAmount;

  /// 含稅總計額（16 進位還原後）。
  final int totalAmount;

  /// 買方統一編號（00000000 = 一般消費者）。
  final String buyerTaxId;

  /// 賣方統一編號。
  final String sellerTaxId;

  /// 營業人自行使用區（未使用時為 10 個 *）。
  final String selfUseArea;

  /// 二維條碼記載完整品目筆數（左右碼合計）。
  final int? itemCountInQr;

  /// 該張發票交易品目總筆數。
  final int? itemTotalCount;

  /// 中文編碼參數：0 Big5、1 UTF-8、2 Base64、3 境外電商 UTF-8。
  final int? encodingType;

  /// 商品明細。
  final List<InvoiceItem> items;

  /// 左右兩個 QR Code 是否都已讀取。
  final bool isComplete;

  /// 解析過程的提醒事項（明細不完整、編碼異常等）。
  final List<String> warnings;

  /// 掃描時間。
  final DateTime scannedAt;

  /// 是否只有左碼（尚未讀到右碼）。
  bool get isLeftOnly => !isComplete;

  /// 明細金額加總。
  int get itemsSum => items.fold(0, (sum, item) => sum + item.amount.round());

  /// 推估稅額（總計額 - 銷售額）。
  int get taxAmount {
    final tax = totalAmount - salesAmount;
    return tax > 0 ? tax : 0;
  }

  /// 格式化日期，例如 1020523 → 2013/05/23。
  String get invoiceDateFormatted {
    final raw = invoiceDateRaw;
    if (raw.length != 7 || int.tryParse(raw) == null) return raw;
    final year = int.parse(raw.substring(0, 3)) + 1911;
    return '$year/${raw.substring(3, 5)}/${raw.substring(5, 7)}';
  }

  /// 編碼參數的可讀名稱。
  String get encodingLabel {
    switch (encodingType) {
      case 0:
        return 'Big5';
      case 1:
        return 'UTF-8';
      case 2:
        return 'Base64';
      case 3:
        return '境外電商 UTF-8';
      default:
        return '未知';
    }
  }
}

/// 解析結果：成功帶 [Invoice]，失敗帶 [error]。
@immutable
class InvoiceParseResult {
  const InvoiceParseResult.success(this.invoice) : error = null;

  const InvoiceParseResult.failure(this.error) : invoice = null;

  final Invoice? invoice;
  final String? error;

  bool get isSuccess => invoice != null;
}
