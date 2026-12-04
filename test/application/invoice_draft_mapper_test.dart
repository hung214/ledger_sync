import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/application/scan/invoice_draft_mapper.dart';

import '../helpers/invoice_qr_fixtures.dart';

/// 發票 QR → 草稿適配層測試（camara_QR 方案整合層，PM 2026-11-29）：
/// 分類（相機 latch 判別）、嚴格驗證（誤吞防護）、官方左碼定位、草稿適配。
void main() {
  group('classify（相機 latch 分類）', () {
    test('官方左碼（含延伸區）→ left', () {
      final (kind, code) = InvoiceDraftMapper.classify(
        InvoiceQrFixtures.officialLeftWithItems,
      );
      expect(kind, InvoiceCodeKind.left);
      expect(code, InvoiceQrFixtures.officialLeftWithItems);
    });

    test('** 起始 → right', () {
      final (kind, code) = InvoiceDraftMapper.classify(
        InvoiceQrFixtures.officialRightQr,
      );
      expect(kind, InvoiceCodeKind.right);
      expect(code, InvoiceQrFixtures.officialRightQr);
    });

    test('非發票碼（網址/一維內容）→ none', () {
      expect(
        InvoiceDraftMapper.classify('https://example.com/x').$1,
        InvoiceCodeKind.none,
      );
      expect(
        InvoiceDraftMapper.classify('AB123456781140115').$1,
        InvoiceCodeKind.none,
        reason: '不足 77 碼',
      );
      expect(InvoiceDraftMapper.classify('').$1, InvoiceCodeKind.none);
    });

    test('字軌起但金額非十六進位 → none（誤吞防護——不硬湊）', () {
      const unknown =
          'GR306424081151107141'
          'ZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZ'
          'ZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZ'
          'ZZZZZZZZZZZZZZZZZZ';
      expect(InvoiceDraftMapper.classify(unknown).$1, InvoiceCodeKind.none);
    });
  });

  group('isValidOfficialLeft（嚴格驗證）', () {
    test('官方左碼 ✓', () {
      expect(
        InvoiceDraftMapper.isValidOfficialLeft(
          InvoiceQrFixtures.officialLeftQr77,
        ),
        isTrue,
      );
    });

    test('總計 < 銷售額（hex 解讀）→ ✗（誤吞防護）', () {
      // 77 碼、其餘欄位合規，唯總計(0x10=16) < 銷售額(0xF0=240) → 拒絕。
      const bad =
          'AB12345678' // 字軌
          '1151018' // 民國日期
          '1234' // 隨機碼
          '12345678' // [21,29) 佔位
          '000000F0' // 銷售額 hex
          '00000010' // 總計 hex（< 銷售額）
          'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'; // [45,77) Base64 填充
      expect(bad.length, 77);
      expect(
        InvoiceDraftMapper.isValidOfficialLeft(bad),
        isFalse,
        reason: '總計 0x10 < 銷售額 0xF0 → 拒絕',
      );
    });

    test('加密驗證欄非 Base64 字元集 → ✗', () {
      const bad =
          'ZJ712922041090312361200000055000000590000000042308086'
          '!!!!@@@@####\$%%%^^^^&&&';
      expect(InvoiceDraftMapper.isValidOfficialLeft(bad), isFalse);
    });

    test('日期不合法（13 月）→ ✗', () {
      const bad =
          'ZJ712922041091312361200000055000000590000000042308086'
          'N30oerT4xBGYFS89rT0n+Q==';
      expect(InvoiceDraftMapper.isValidOfficialLeft(bad), isFalse);
    });

    test('延伸區不以 : 起始 → ✗', () {
      final bad =
          '${InvoiceQrFixtures.officialLeftQr77}**********:1:1:1:mask:1:45';
      expect(InvoiceDraftMapper.isValidOfficialLeft(bad), isFalse);
    });
  });

  group('extractOfficialLeft（照片匯入定位）', () {
    test('前導雜訊（2 字）→ 仍定位', () {
      const junk = '\u0001\u0002';
      expect(
        InvoiceDraftMapper.extractOfficialLeft(
          '$junk${InvoiceQrFixtures.officialLeftQr77}',
        ),
        InvoiceQrFixtures.officialLeftQr77,
      );
    });

    test('前導雜訊超量級（5 字）→ null', () {
      expect(
        InvoiceDraftMapper.extractOfficialLeft(
          'https${InvoiceQrFixtures.officialLeftQr77}',
        ),
        isNull,
      );
    });

    test('非發票碼 → null', () {
      expect(
        InvoiceDraftMapper.extractOfficialLeft(
          'https://example.com/promo?utm=x',
        ),
        isNull,
      );
    });
  });

  group('fromCodes（草稿適配）', () {
    test('總額/日期/統編/發票號對映；商家留空（官方 QR 無商家）', () {
      final d = InvoiceDraftMapper.fromCodes(
        InvoiceQrFixtures.officialLeftWithItems,
        InvoiceQrFixtures.officialRightQr,
      )!;
      expect(d.invoiceNo, 'ZJ71292204');
      expect(d.sellerTaxId, '42308086');
      expect(d.totalMinor.value, 89);
      expect(d.totalMinor.confidence, 1.0);
      expect(d.date.value, DateTime(2020, 3, 12));
      expect(d.merchant.value, isNull);
      expect(d.isFallback, isFalse);
    });

    test('明細行：數量/單價/金額（小數數量四捨五入）', () {
      final d = InvoiceDraftMapper.fromCodes(
        '${InvoiceQrFixtures.officialLeftQr77}:**********:1:1:1:香蕉:1.5:40:',
        null,
      )!;
      expect(d.lineItems, hasLength(1));
      expect(d.lineItems.first.name, '香蕉');
      expect(d.lineItems.first.quantity, 2, reason: '1.5 → round 2');
      expect(d.lineItems.first.unitPrice, 40);
      expect(d.lineItems.first.amount, 60, reason: '1.5×40=60');
    });

    test('無效左碼 → null（呼叫端回退）', () {
      expect(InvoiceDraftMapper.fromCodes('short', null), isNull);
    });
  });
}
