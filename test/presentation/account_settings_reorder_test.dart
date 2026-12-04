import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/application/providers.dart';
import 'package:ledger_sync/presentation/screens/ledger/ledger_page.dart';
import 'package:ledger_sync/presentation/screens/settings/account_settings_page.dart';
import 'package:ledger_sync/presentation/theme/app_theme.dart';

import '../helpers/db_fixture.dart';

/// 帳戶管理**長按拖曳排序**（PM 2026-12-04）：
/// sort_order 持久化 → 明細頁帳戶 chips 順序同步跟隨。
void main() {
  testWidgets('長按拖曳：銀行拖到現金上方 → 列表與明細 chips 同步換序', (tester) async {
    final db = DbFixture.create();
    addTearDown(db.close);
    await DbFixture.seedAccount(db, id: 'a-cash', type: 'cash', name: '現金');
    await DbFixture.seedAccount(db, id: 'a-bank', type: 'bank', name: '銀行');

    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const AccountSettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 初始順序＝新增順序（現金在上）。
    double dyOf(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(dyOf('現金'), lessThan(dyOf('銀行')), reason: '初始：現金在上');

    // **長壓**「銀行」卡 → 拖到「現金」列上（官方 reorderable 測試
    // longPressDrag 同款：按下→等長壓→moveTo→短 pump→up）。目標點取
    // 目標列中心**偏下**——框架以 proxy 頂端（指標上方半列）判斷落點，
    // 指標須進入目標列下半部才會把 gap 推到 index 0。
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('acct-row-銀行'))),
    );
    await tester.pump(const Duration(milliseconds: 600)); // 長壓逾時啟動拖曳
    await gesture.moveTo(
      tester.getCenter(find.byKey(const Key('acct-row-現金'))) +
          const Offset(0, 25),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(dyOf('銀行'), lessThan(dyOf('現金')), reason: '拖曳後：銀行在上');

    // **明細頁帳戶 chips 跟隨**（同一 activeAccountsProvider 派生）。
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const LedgerPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bankDx = tester.getTopLeft(find.textContaining('銀行')).dx;
    final cashDx = tester.getTopLeft(find.textContaining('現金')).dx;
    expect(bankDx, lessThan(cashDx), reason: '明細 chips：銀行在現金左側');
  });
}
