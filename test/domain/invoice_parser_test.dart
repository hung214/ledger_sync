import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/domain/services/invoice_parser.dart';

/// 台灣電子發票 QR 解析器測試（camara_QR 方案移植——PM 2026-11-29）。
///
/// 財政部規格書 Ver 1.9 官方範例：票頭 77 碼完全相同。
/// 票頭：AB11223344 / 1020523 / 9999 / 銷售額 0x144=324 / 總計 0x154=340 /
///       買方 00000000 / 賣方 01234567
void main() {
  const header77 =
      'AB112233441020523999900000144000001540000000001234567'
      'ydXZt4LAN1UHN/j1juVcRA==';

  group('InvoiceParser：官方範例', () {
    test('UTF-8 編碼範例（左碼尾端冒號 + 右碼直接接續品名）', () {
      final result = InvoiceParser.parse(
        left: '$header77:**********:3:3:1:乾電池:1:105:',
        right: '**口罩:1:210:牛奶:1:25',
      );

      expect(result.isSuccess, isTrue);
      final invoice = result.invoice!;

      expect(invoice.invoiceNumber, 'AB11223344');
      expect(invoice.invoiceDateRaw, '1020523');
      expect(invoice.invoiceDateFormatted, '2013/05/23');
      expect(invoice.randomCode, '9999');
      expect(invoice.salesAmount, 324);
      expect(invoice.totalAmount, 340);
      expect(invoice.taxAmount, 16);
      expect(invoice.buyerTaxId, '00000000');
      expect(invoice.sellerTaxId, '01234567');
      expect(invoice.selfUseArea, '**********');
      expect(invoice.itemCountInQr, 3);
      expect(invoice.itemTotalCount, 3);
      expect(invoice.encodingType, 1);
      expect(invoice.encodingLabel, 'UTF-8');
      expect(invoice.isComplete, isTrue);

      expect(invoice.items.length, 3);
      expect(invoice.items[0].name, '乾電池');
      expect(invoice.items[0].quantity, 1);
      expect(invoice.items[0].unitPrice, 105);
      expect(invoice.items[1].name, '口罩');
      expect(invoice.items[1].unitPrice, 210);
      expect(invoice.items[2].name, '牛奶');
      expect(invoice.items[2].unitPrice, 25);
      expect(invoice.itemsSum, 340);
      expect(invoice.warnings, isEmpty);
    });

    test('Base64 編碼範例（右碼整段為 Base64，需先解碼再合併）', () {
      final result = InvoiceParser.parse(
        left: '$header77:**********:3:3:2:5Lm+6Zu75rGg',
        right: '**OjE6MTA1OuWPo+e9qToxOjIxMDrniZvlpbY6MToyNQ==',
      );

      expect(result.isSuccess, isTrue);
      final invoice = result.invoice!;
      expect(invoice.encodingType, 2);

      final names = invoice.items.map((item) => item.name).toList();
      expect(names, ['乾電池', '口罩', '牛奶']);
      expect(invoice.items[0].quantity, 1);
      expect(invoice.items[0].unitPrice, 105);
      expect(invoice.items[1].unitPrice, 210);
      expect(invoice.items[2].unitPrice, 25);
      expect(invoice.itemsSum, 340);
    });
  });

  group('InvoiceParser：邊界情況', () {
    test('僅左碼：可解析票頭與左碼內明細，isComplete 為 false', () {
      final result = InvoiceParser.parse(
        left: '$header77:**********:3:3:1:乾電池:1:105:',
      );

      expect(result.isSuccess, isTrue);
      final invoice = result.invoice!;
      expect(invoice.isComplete, isFalse);
      expect(invoice.isLeftOnly, isTrue);
      expect(invoice.items, hasLength(1));
      expect(invoice.items[0].name, '乾電池');
      // 明細不完整的提醒
      expect(
        invoice.warnings.any((warning) => warning.contains('1/3 筆品目')),
        isTrue,
      );
    });

    test('右碼僅含 ** 起始符（無接續明細）視為完整', () {
      final result = InvoiceParser.parse(
        left: '$header77:**********:1:1:1:可樂:2:170:',
        right: '**',
      );
      expect(result.isSuccess, isTrue);
      expect(result.invoice!.isComplete, isTrue);
      expect(result.invoice!.items, hasLength(1));
    });

    test('右碼缺少 ** 前綴時仍相容（掃描器已去除）', () {
      final result = InvoiceParser.parse(
        left: '$header77:**********:3:3:1:乾電池:1:105:',
        right: '口罩:1:210:牛奶:1:25',
      );
      expect(result.isSuccess, isTrue);
      expect(result.invoice!.items, hasLength(3));
    });

    test('右碼含重複標頭的非官方格式：自動跳過並提醒', () {
      final result = InvoiceParser.parse(
        left: '$header77:**********:3:3:1:乾電池:1:105:',
        right: '**:2:3:1:口罩:1:210:牛奶:1:25',
      );
      expect(result.isSuccess, isTrue);
      expect(result.invoice!.items, hasLength(3));
      expect(result.invoice!.warnings.any((w) => w.contains('重複標頭')), isTrue);
    });

    test('自用區為自訂內容時正常解析', () {
      final result = InvoiceParser.parse(
        left: '$header77:PROMO12345:2:2:1:外套:1:900:圍巾:1:150:',
      );
      expect(result.isSuccess, isTrue);
      expect(result.invoice!.selfUseArea, 'PROMO12345');
      expect(result.invoice!.items.map((item) => item.name), ['外套', '圍巾']);
    });

    test('無自用區的變體標頭', () {
      final result = InvoiceParser.parse(
        left: '$header77:2:2:1:外套:1:900:圍巾:1:150:',
      );
      expect(result.isSuccess, isTrue);
      expect(result.invoice!.selfUseArea, isEmpty);
      expect(result.invoice!.items.map((item) => item.name), ['外套', '圍巾']);
    });

    test('左碼長度不足 77 碼 → 解析失敗', () {
      final result = InvoiceParser.parse(left: 'AB123456781140115');
      expect(result.isSuccess, isFalse);
      expect(result.error, contains('長度不足'));
    });

    test('掃到非發票 QR（前 10 碼非字軌）→ 解析失敗', () {
      final result = InvoiceParser.parse(
        left: 'https://example.com/promo?code=ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890&utm=invoice-qr-test',
      );
      expect(result.isSuccess, isFalse);
      expect(result.error, contains('非電子發票'));
    });

    test('商品含小數數量', () {
      final result = InvoiceParser.parse(
        left: '$header77:**********:1:1:1:香蕉:1.5:40:',
      );
      expect(result.invoice!.items[0].quantity, 1.5);
      expect(result.invoice!.items[0].amount, 60);
    });

    test('銷售額為 00000000（無法分離稅項）不影響解析', () {
      final header =
          'AB1122334411401159999'
          '00000000000001F400000000'
          '01234567ydXZt4LAN1UHN/j1juVcRA==';
      final result = InvoiceParser.parse(
        left: '$header:**********:1:1:1:便當:1:125:',
      );
      expect(result.isSuccess, isTrue);
      expect(result.invoice!.salesAmount, 0);
      expect(result.invoice!.totalAmount, 0x1F4);
    });
  });
}
