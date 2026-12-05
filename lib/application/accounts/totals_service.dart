import '../../data/sqlite/app_database.dart';
import '../../domain/entities/account.dart';
import '../../domain/services/balance_calculator.dart';
import '../mappers.dart';

/// 總覽合計（SPEC FR-A6；FR-A2 include_in_totals 語意）：
/// **僅計入 `includeInTotals && !archived` 之帳戶**。
class TotalsService {
  TotalsService(this._db, {this.deviceId = 'device-local'});

  final AppDatabase _db;
  final String deviceId;

  static const calc = BalanceCalculator();

  /// 計算合計。[asOfMs]（PM 2026-12-05）＝快照時點（epoch ms）：僅計
  /// `occurredAt < asOfMs` 之交易（該時點前已發生者）；**期初餘額永遠計入**
  /// （開帳金額在 [BalanceCalculator.assetBalance] 以 opening 起算，不受
  /// 交易過濾影響）。不傳＝現行行為（全部交易，即「現在」現值）。
  AccountTotals compute({int? asOfMs}) {
    final all = _db.allTransactions().map(txEntity).toList();
    final txs = asOfMs == null
        ? all
        : all.where((t) => t.occurredAt < asOfMs).toList();
    final accounts = _db
        .allAccounts()
        .where((a) => a.includeInTotals && !a.archived)
        .map(accountEntity)
        .toList();
    final assets = accounts
        .where((a) => a.type != AccountType.credit)
        .fold<int>(0, (s, a) => s + calc.assetBalance(account: a, txs: txs));
    final liabilities = accounts
        .where((a) => a.type == AccountType.credit)
        .fold<int>(0, (s, a) => s + calc.creditUnpaidTotal(card: a, txs: txs));
    return AccountTotals(assetsMinor: assets, liabilitiesMinor: liabilities);
  }
}

class AccountTotals {
  const AccountTotals({required this.assetsMinor, required this.liabilitiesMinor});

  final int assetsMinor;
  final int liabilitiesMinor;

  int get netWorthMinor => assetsMinor - liabilitiesMinor;
}
