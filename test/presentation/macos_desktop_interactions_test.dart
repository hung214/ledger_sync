import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/application/first_run_bootstrap.dart';
import 'package:ledger_sync/application/providers.dart';
import 'package:ledger_sync/presentation/screens/overview/overview_page.dart';
import 'package:ledger_sync/presentation/screens/settings/account_settings_page.dart';
import 'package:ledger_sync/presentation/theme/app_theme.dart';

import '../helpers/db_fixture.dart';

/// **macOS 桌面互動**（PM 2026-12-05 回報：①月份選擇年份一直不對、無法調整
/// 月份 ②帳戶無法重新排序）——以 TargetPlatform.macOS＋**滑鼠**重現。
///
/// 修復：①`_year` 原為 late final 卻被 ◀▶/下拉重新賦值＝執行期
/// LateInitializationError → 改可變＋◀▶夾限 ②帳戶排序拖曳啟動器平台
/// 分流——桌面＝按住即拖（滑鼠），觸控平台＝長按。
void main() {
  Future<ProviderContainer> seedAndPump(
    WidgetTester tester,
    Widget page,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final db = DbFixture.create();
    addTearDown(db.close);
    await DbFixture.seedAccount(db, id: 'a-cash', type: 'cash', name: '現金');
    await DbFixture.seedAccount(db, id: 'a-bank', type: 'bank', name: '銀行');
    await FirstRunBootstrap.seedIfNeeded(db);
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: buildAppTheme(Brightness.light), home: page),
    ));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('macOS：滑鼠長按收支面板 → 月份選擇器開啟', (tester) async {
    try {
      await seedAndPump(tester, const OverviewPage());

      final gesture = await tester.startGesture(
          tester.getCenter(find.textContaining('12 月支出')),
          kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('12'), findsOneWidget, reason: '月份選擇器（12 月格）應開啟');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('macOS：月份選擇器 ◀ → 回退到有資料的年份（late final 地雷修復）',
      (tester) async {
    try {
      final container = await seedAndPump(tester, const OverviewPage());
      // 補一筆 2025-11 交易——年份過濾下，◀ 只回退到「有資料的年份」。
      await DbFixture.seedTx(container.read(dbProvider),
          id: 't-25',
          kind: 'expense',
          amountMinor: 100,
          accountId: 'a-cash',
          occurredAt: DateTime(2025, 11, 10).millisecondsSinceEpoch);

      final gesture = await tester.startGesture(
          tester.getCenter(find.textContaining('12 月支出')),
          kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('2026 年'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();

      expect(tester.takeException(), isNull,
          reason: '原碼 _year 為 late final 卻被 ◀▶/下拉重新賦值＝'
              '執行期 LateInitializationError（PM 回報「年份一直不對、無法調整月份」）');
      expect(find.text('2025 年'), findsOneWidget, reason: '年份應可回退（2025 有資料）');

      // ◀ 再按 → 2025 為最舊（無更早資料年份）→ 停用不動、無例外。
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('2025 年'), findsOneWidget, reason: '邊界：維持 2025');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('macOS：帳戶管理滑鼠按住拖曳 → 排序生效（桌面即時拖曳）', (tester) async {
    try {
      await seedAndPump(tester, const AccountSettingsPage());

      // 桌面＝按住即拖（ImmediateMultiDrag）——不需長按等待。
      final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('acct-row-銀行'))),
          kind: PointerDeviceKind.mouse);
      await tester.pump();
      await gesture.moveTo(
          tester.getCenter(find.byKey(const Key('acct-row-現金'))) +
              const Offset(0, 25));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.up();
      await tester.pumpAndSettle();

      final bankDy = tester.getTopLeft(find.text('銀行')).dy;
      final cashDy = tester.getTopLeft(find.text('現金')).dy;
      expect(bankDy, lessThan(cashDy),
          reason: '滑鼠按住拖曳後：銀行在上（PM 回報 mac 無法排序）');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
