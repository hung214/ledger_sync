import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/application/first_run_bootstrap.dart';
import 'package:ledger_sync/application/providers.dart';
import 'package:ledger_sync/core/clock.dart';
import 'package:ledger_sync/presentation/screens/overview/overview_page.dart';
import 'package:ledger_sync/presentation/theme/app_theme.dart';

import '../helpers/db_fixture.dart';

/// 月份選擇器：**有資料的月份變色**（PM 2026-12-05——一眼看出哪個月
/// 有記錄）。12 月（有交易）＝主色加粗；1 月（無交易）＝淡化。
void main() {
  testWidgets('月份選擇器：有資料的月份主色、無資料淡化', (tester) async {
    Clock.freeze(DateTime(2026, 12, 15));
    addTearDown(Clock.unfreeze);
    final db = DbFixture.create();
    addTearDown(db.close);
    await DbFixture.seedAccount(db, id: 'a-1', type: 'cash', name: '現金');
    // 僅 12 月有交易。
    await DbFixture.seedTx(
      db,
      id: 't-dec',
      kind: 'expense',
      amountMinor: 200,
      accountId: 'a-1',
      occurredAt: DateTime(2026, 12, 5).millisecondsSinceEpoch,
    );
    await FirstRunBootstrap.seedIfNeeded(db);

    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const OverviewPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 長按收支面板內容列 → 月份選擇器。
    final gesture = await tester.startGesture(
      tester.getCenter(find.textContaining('12 月支出')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('12'), findsOneWidget, reason: '選擇器開啟（12 月格）');

    final ctx = tester.element(find.text('12'));
    final primary = Theme.of(ctx).colorScheme.primary;
    final muted = Theme.of(ctx).colorScheme.onSurface.withValues(alpha: 0.45);
    expect(
      tester.widget<Text>(find.text('12')).style?.color,
      primary,
      reason: '12 月有交易 → 主色標示',
    );
    expect(
      tester.widget<Text>(find.text('1')).style?.color,
      muted,
      reason: '1 月無交易 → 淡化',
    );
  });
}
