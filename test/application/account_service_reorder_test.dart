import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/application/accounts/account_service.dart';
import 'package:ledger_sync/data/sqlite/app_database.dart';

import '../helpers/db_fixture.dart';

/// 帳戶排序（PM 2026-12-04：帳戶管理長按拖曳——明細頁帳戶 chips 順序同步）。
///
/// 契約：sort_order 連續化＋**未變更者不寫 oplog**（CategoryService.applyOrder
/// 同款）；oplog payload 帶 sort_order（跨裝置同步 applier 已支援）。
void main() {
  late AppDatabase db;

  setUp(() async {
    db = DbFixture.create();
    await DbFixture.seedAccount(db, id: 'a-cash', type: 'cash', name: '現金');
    await DbFixture.seedAccount(db, id: 'a-bank', type: 'bank', name: '銀行');
    await DbFixture.seedAccount(db, id: 'a-card', type: 'credit', name: '示例卡');
  });

  tearDown(() => db.close());

  List<String> orderOf(AppDatabase d) => [
    for (final a in d.allAccounts()) a.id,
  ];

  test('applyOrder：依指定順序連續化 sort_order（1..N）', () {
    final svc = AccountService(db, deviceId: 't');
    svc.applyOrder(['a-card', 'a-cash', 'a-bank']);

    expect(orderOf(db), [
      'a-card',
      'a-cash',
      'a-bank',
    ], reason: 'allAccounts ORDER BY sort_order');
    final sortOrder = {for (final a in db.allAccounts()) a.id: a.sortOrder};
    expect(sortOrder['a-card'], 0);
    expect(sortOrder['a-cash'], 1);
    expect(sortOrder['a-bank'], 2);
  });

  test('applyOrder：未變更者不寫 oplog（拖回原位＝零同步負擔）', () {
    final svc = AccountService(db, deviceId: 't');
    svc.applyOrder(['a-cash', 'a-bank', 'a-card']); // 初始化 sort_order
    final opsBefore =
        db.select("SELECT COUNT(*) c FROM oplog").first['c'] as int;

    svc.applyOrder(['a-cash', 'a-bank', 'a-card']); // 順序不變
    expect(orderOf(db), ['a-cash', 'a-bank', 'a-card']);
    final opsAfterNoChange =
        db.select("SELECT COUNT(*) c FROM oplog").first['c'] as int;
    expect(opsAfterNoChange, opsBefore, reason: '順序未變→零 oplog');

    final opsAfterInit = opsAfterNoChange;
    final maxSeqBefore =
        db.select('SELECT COALESCE(MAX(seq), 0) m FROM oplog').first['m']
            as int;
    svc.applyOrder(['a-bank', 'a-cash', 'a-card']); // 只換了前兩張
    final newOps = db
        .select('SELECT entity_id FROM oplog WHERE seq > ?', [maxSeqBefore])
        .map((r) => r['entity_id'] as String)
        .toSet();
    expect(newOps, {'a-bank', 'a-cash'}, reason: '僅位移者寫 op');
    final cardRow = db.allAccounts().firstWhere((a) => a.id == 'a-card');
    expect(cardRow.sortOrder, 2, reason: '未位移者 sort_order 維持');
    expect(opsAfterInit, 3, reason: '初始化＝全數寫入（null→0,1,2）');
  });

  test('applyOrder 後新增帳戶（sort_order=null）排在尾端', () {
    final svc = AccountService(db, deviceId: 't');
    svc.applyOrder(['a-card', 'a-cash', 'a-bank']);
    svc.create(type: 'cash', name: '零錢包');

    expect(orderOf(db).take(3), ['a-card', 'a-cash', 'a-bank'], reason: '排序生效');
    expect(
      db.allAccounts().last.name,
      '零錢包',
      reason: '新帳戶 sort_order=null → 排在已排序帳戶之後',
    );
  });

  test('oplog payload 帶 sort_order（同步 applier 回填路徑）', () {
    final svc = AccountService(db, deviceId: 't');
    svc.applyOrder(['a-bank', 'a-cash', 'a-card']);
    final payload =
        db
                .select(
                  "SELECT payload FROM oplog WHERE entity = 'accounts' AND entity_id = 'a-bank' "
                  'ORDER BY hlc DESC',
                )
                .first['payload']
            as String;
    expect(payload, contains('sort_order'));
  });
}
