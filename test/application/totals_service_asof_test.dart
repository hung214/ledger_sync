import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/application/accounts/totals_service.dart';
import 'package:ledger_sync/data/sqlite/app_database.dart';

import '../helpers/db_fixture.dart';

/// TotalsService.compute(asOfMs)（PM 2026-12-05：總覽切月——三卡顯示
/// 該月月底時點快照）：交易僅計 occurredAt < asOfMs；**期初餘額永遠
/// 計入**；邊界為嚴格小於（occurredAt == asOfMs 不計）。
void main() {
  late AppDatabase db;
  // 期初 1,000；1 月支出 300；3 月收入 500 → 現值 1,200。
  final janTxMs = DateTime(2026, 1, 10).millisecondsSinceEpoch;
  final marTxMs = DateTime(2026, 3, 10).millisecondsSinceEpoch;
  final febEndMs = DateTime(2026, 2, 1).millisecondsSinceEpoch; // 1 月月底邊界
  final aprEndMs = DateTime(2026, 4, 1).millisecondsSinceEpoch; // 3 月月底邊界

  setUp(() async {
    db = DbFixture.create();
    await DbFixture.seedAccount(db,
        id: 'a-1', type: 'cash', name: '現金', opening: 1000);
    await DbFixture.seedTx(db,
        id: 't-jan',
        kind: 'expense',
        amountMinor: 300,
        accountId: 'a-1',
        occurredAt: janTxMs);
    await DbFixture.seedTx(db,
        id: 't-mar',
        kind: 'income',
        amountMinor: 500,
        accountId: 'a-1',
        occurredAt: marTxMs);
  });

  tearDown(() => db.close());

  test('不傳 asOfMs＝現行行為（全部交易）→ 1,200', () {
    expect(TotalsService(db).compute().assetsMinor, 1200);
  });

  test('asOfMs＝2/1（1 月月底）→ 1 月支出計入、3 月收入排除 → 700', () {
    expect(TotalsService(db).compute(asOfMs: febEndMs).assetsMinor, 700);
  });

  test('asOfMs＝4/1（3 月月底）→ 全部計入 → 1,200', () {
    expect(TotalsService(db).compute(asOfMs: aprEndMs).assetsMinor, 1200);
  });

  test('邊界嚴格小於：occurredAt == asOfMs 不計', () {
    // asOfMs 恰等於 1 月交易日時點 → 該筆「發生於邊界當下」不計入。
    expect(TotalsService(db).compute(asOfMs: janTxMs).assetsMinor, 1000,
        reason: '期初餘額不受交易過濾影響（永遠計入）');
  });
}
