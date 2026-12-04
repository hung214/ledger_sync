import '../../domain/entities/invoice.dart';
import '../../domain/entities/invoice_line_item.dart';
import '../../domain/entities/transaction_draft.dart';
import '../../domain/services/invoice_parser.dart';

/// 發票 QR → 交易草稿（**camara_QR 方案整合層**，PM 2026-11-29）。
///
/// 掃描/解析層已統一為 PM 獨立專案之做法（`InvoiceParser`＋mobile_scanner
/// 全平台）——本層負責：
/// - **分類**：相機 latch 之左/右碼判別（右碼＝`**` 起始；左碼＝字軌起＋
///   嚴格驗證——誤吞防護，其他 App 條碼不會被當成發票）；
/// - **定位**：照片匯入多文字中之官方左碼抽取（前導雜訊 ≤4 字容忍）；
/// - **適配**：`Invoice` → `TransactionDraft`（總額/民國日期/賣方統編/
///   發票號/明細行；商家不在 QR 內＝留空手動補）。
/// 相機 latch 分類結果。
enum InvoiceCodeKind { left, right, none }

class InvoiceDraftMapper {
  InvoiceDraftMapper._();

  /// 發票字軌特徵（官方規格 v1.9：2 大寫字母＋8 數字）。
  static final RegExp _invoiceNoPattern = RegExp(r'[A-Z]{2}[0-9]{8}');

  /// 加密驗證欄（24 碼）之 Base64 字元集。
  static final RegExp _base64Field = RegExp(r'^[A-Za-z0-9+/=]+$');

  /// 官方左碼嚴格驗證（財政部 v1.9；**誤吞防護**——金額十六進位、
  /// 總計≥銷售額、加密驗證 Base64 字元集、民國日期合法、延伸區以 `:` 起始）。
  ///
  /// 同時承擔「官方格式 vs 舊內部測資格式」判別（舊格式左碼的 [21,29) 為
  /// 十進位賣方統編、[29,37) 為十進位金額前 8 位——以 hex 解讀後
  /// 總計<銷售額 幾乎必不成立 → 落入舊格式＝拒絕）。
  static bool isValidOfficialLeft(String s) {
    if (s.length < InvoiceParser.headerLength) return false;
    if (s.length > InvoiceParser.headerLength &&
        s.codeUnitAt(InvoiceParser.headerLength) != 0x3A /* ':' */ ) {
      return false;
    }
    final sales = int.tryParse(s.substring(21, 29), radix: 16);
    final total = int.tryParse(s.substring(29, 37), radix: 16);
    if (sales == null || total == null) return false;
    if (total < sales) return false;
    if (!_base64Field.hasMatch(s.substring(53, 77))) return false;
    return _parseRocDate(s.substring(10, 17)) != null;
  }

  /// 自解碼文字中**定位官方發票左碼**。
  ///
  /// 字軌 `[A-Z]{2}[0-9]{8}` 起始（前導雜訊 ≤4 字——Vision Byte-mode 標頭
  /// 殘留量級），自字軌起通過 [isValidOfficialLeft] → 回傳自字軌起之
  /// 子字串（含延伸區，常 90–130 字）。不合規（其他 App 條碼/斷碼）回
  /// null——**不硬湊 77 字**，避免組出錯誤交易。
  static String? extractOfficialLeft(String s) {
    for (final m in _invoiceNoPattern.allMatches(s)) {
      if (m.start > 4) break; // 前導雜訊超過標頭量級——非定位場景
      final candidate = s.substring(m.start);
      if (isValidOfficialLeft(candidate)) return candidate;
    }
    return null;
  }

  /// 相機 latch 分類（PM 版 `_onDetect` 之判別核心）：
  /// 右碼＝`**` 起始；左碼＝官方左碼（嚴格驗證）；其餘＝none（非發票碼，
  /// 畫面顯示「非發票 QR」引導）。
  static (InvoiceCodeKind kind, String code) classify(String raw) {
    final t = raw.trim();
    if (t.startsWith('**')) return (InvoiceCodeKind.right, t);
    final left = extractOfficialLeft(t);
    if (left != null) return (InvoiceCodeKind.left, left);
    return (InvoiceCodeKind.none, t);
  }

  /// 左右碼 → 草稿（[InvoiceParser.parse] → [TransactionDraft] 適配）。
  /// 僅左碼（right=null）仍可解析票頭＋左碼內明細。
  static TransactionDraft? fromCodes(String left, String? right) {
    final result = InvoiceParser.parse(left: left, right: right);
    final invoice = result.invoice;
    if (invoice == null) return null;
    return _toDraft(invoice);
  }

  /// 多文字 → 草稿（照片匯入／測試回放）：定位左碼＋配對第一個右碼。
  static TransactionDraft? fromTexts(List<String> texts) {
    String? left;
    String? right;
    for (final t in texts) {
      final l = extractOfficialLeft(t);
      if (l != null) {
        left ??= l;
        continue;
      }
      if (t.startsWith('**')) right ??= t;
    }
    if (left == null) return null;
    return fromCodes(left, right);
  }

  static TransactionDraft _toDraft(Invoice invoice) {
    final date =
        _parseRocDate(invoice.invoiceDateRaw) ??
        DateTime(
          invoice.scannedAt.year,
          invoice.scannedAt.month,
          invoice.scannedAt.day,
        );
    return TransactionDraft(
      merchant: const DraftField.none(), // 商家名稱不在 QR 內——確認頁手動補
      totalMinor: DraftField(invoice.totalAmount, 1.0),
      date: DraftField(date, 1.0),
      sellerTaxId: invoice.sellerTaxId,
      invoiceNo: invoice.invoiceNumber,
      lineItems: [
        for (final item in invoice.items)
          InvoiceLineItem(
            name: item.name.trim(),
            quantity: item.quantity.round(),
            unitPrice: item.unitPrice.round(),
            amount: item.amount.round(),
          ),
      ],
    );
  }

  /// 民國 YYYMMDD → DateTime（格式/存在性不合法回 null）。
  static DateTime? _parseRocDate(String s) {
    if (s.length != 7) return null;
    final y = int.tryParse(s.substring(0, 3));
    final m = int.tryParse(s.substring(3, 5));
    final d = int.tryParse(s.substring(5, 7));
    if (y == null || m == null || d == null) return null;
    if (y < 100 || m < 1 || m > 12 || d < 1 || d > 31) return null;
    final date = DateTime(y + 1911, m, d);
    if (date.year != y + 1911 || date.month != m || date.day != d) return null;
    return date;
  }
}
