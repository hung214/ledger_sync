import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/application/first_run_bootstrap.dart';
import 'package:ledger_sync/application/providers.dart';
import 'package:ledger_sync/core/clock.dart';
import 'package:ledger_sync/presentation/screens/overview/overview_page.dart';
import 'package:ledger_sync/presentation/theme/app_theme.dart';

import '../helpers/db_fixture.dart';

/// 總覽切月：**資產/負債/淨值三卡跟隨月份**（PM 2026-12-05）——
/// 顯示該月月底時點快照（當月＝現在）。
void main() {
  testWidgets('切月：三卡由 500（12 月現值）→ 700（11 月底）→ 1,000（10 月底）',
      (tester) async {
    Clock.freeze(DateTime(2026, 12, 15));
    addTearDown(Clock.unfreeze);
    final db = DbFixture.create();
    addTearDown(db.close);
    await DbFixture.seedAccount(db,
        id: 'a-1', type: 'cash', name: '現金', opening: 1000);
    // 上月（11 月）支出 300；本月（12 月）支出 200。
    await DbFixture.seedTx(db,
        id: 't-nov',
        kind: 'expense',
        amountMinor: 300,
        accountId: 'a-1',
        occurredAt: DateTime(2026, 11, 10).millisecondsSinceEpoch);
    await DbFixture.seedTx(db,
        id: 't-dec',
        kind: 'expense',
        amountMinor: 200,
        accountId: 'a-1',
        occurredAt: DateTime(2026, 12, 10).millisecondsSinceEpoch);
    await FirstRunBootstrap.seedIfNeeded(db);

    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
          theme: buildAppTheme(Brightness.light), home: const OverviewPage()),
    ));
    await tester.pumpAndSettle();

    // 12 月（當月）：asOf＝now → 1,000−300−200＝500（資產＝淨值）。
    expect(find.text('500'), findsNWidgets(2), reason: '當月現值');

    // 右滑 → 11 月：asOf＝12/1 0 點 → 12 月支出未發生 → 1,000−300＝700。
    await tester.fling(find.textContaining('12 月支出'), const Offset(400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.textContaining('11 月收支'), findsOneWidget, reason: '面板切到 11 月');
    expect(find.text('700'), findsNWidgets(2), reason: '11 月月底快照');

    // 再右滑 → 10 月：asOf＝11/1 → 兩筆皆未發生 → 期初 1,000。
    // 甩面板「內容列」（標題在 GestureDetector 外＝手勢死區）。
    await tester.fling(find.textContaining('11 月支出'), const Offset(400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('1,000'), findsNWidgets(2), reason: '10 月月底＝期初');
  });
}
