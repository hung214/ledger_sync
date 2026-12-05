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

  testWidgets('年份過濾：只列有資料的年份（2025/2026），無資料年份不顯示', (tester) async {
    Clock.freeze(DateTime(2026, 12, 15));
    addTearDown(Clock.unfreeze);
    final db = DbFixture.create();
    addTearDown(db.close);
    await DbFixture.seedAccount(db, id: 'a-1', type: 'cash', name: '現金');
    // 2025-12 與 2026-12 各有交易。
    await DbFixture.seedTx(
      db,
      id: 't-25',
      kind: 'expense',
      amountMinor: 100,
      accountId: 'a-1',
      occurredAt: DateTime(2025, 12, 5).millisecondsSinceEpoch,
    );
    await DbFixture.seedTx(
      db,
      id: 't-26',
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

    final gesture = await tester.startGesture(
      tester.getCenter(find.textContaining('12 月支出')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('2026 年'), findsOneWidget, reason: '選擇器開啟（初始＝當月年份）');

    // ◀ → 2025（有資料的年份，可選）。
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('2025 年'), findsOneWidget, reason: '◀ 回退到有資料的 2025');

    // ◀ 再按 → 邊界（2025 為最舊）→ 無例外、維持 2025。
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('2025 年'), findsOneWidget);

    // 展開年份下拉 → 只列 2025/2026；2024、2027 不顯示。
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    expect(
      find.text('2025 年'),
      findsWidgets,
      reason: '選單含 2025（按鈕選中值＋選單項＝2 個 match）',
    );
    expect(find.text('2026 年'), findsOneWidget, reason: '選單含 2026');
    expect(find.text('2024 年'), findsNothing, reason: '無資料年份不顯示');
    expect(find.text('2027 年'), findsNothing, reason: '無資料年份不顯示');
  });

  testWidgets('年份過濾：系統年份即使無資料也保留（PM 例：2027-01 尚未輸入）', (tester) async {
    Clock.freeze(DateTime(2027, 1, 15));
    addTearDown(Clock.unfreeze);
    final db = DbFixture.create();
    addTearDown(db.close);
    await DbFixture.seedAccount(db, id: 'a-1', type: 'cash', name: '現金');
    // 僅 2025-12 有交易；2027（系統年）尚無資料。
    await DbFixture.seedTx(
      db,
      id: 't-25',
      kind: 'expense',
      amountMinor: 100,
      accountId: 'a-1',
      occurredAt: DateTime(2025, 12, 5).millisecondsSinceEpoch,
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

    final gesture = await tester.startGesture(
      tester.getCenter(find.textContaining('1 月支出')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('2027 年'), findsOneWidget, reason: '系統年份（2027）即使無資料也保留可選');
    // 展開下拉：2025（有資料）＋2027（系統年）——2026（無資料且非系統年）不顯示。
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    expect(find.text('2027 年'), findsWidgets, reason: '系統年（按鈕選中值＋選單項）');
    expect(find.text('2025 年'), findsOneWidget, reason: '選單含 2025（有資料）');
    expect(find.text('2026 年'), findsNothing, reason: '無資料且非系統年 → 不顯示');
  });
}
