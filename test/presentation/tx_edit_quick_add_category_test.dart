import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/application/providers.dart';
import 'package:ledger_sync/presentation/screens/ledger/ledger_page.dart';
import 'package:ledger_sync/presentation/theme/app_theme.dart';

import '../helpers/db_fixture.dart';

/// 編輯交易之分類彈窗「＋新增主類別／子類別」即建即選
/// （PM 2026-12-04 修復：原忽略 CategoryAddRequested＝按鈕無反應）。
void main() {
  testWidgets('編輯交易：新增子分類 → 建立後立即選入分類欄', (tester) async {
    final db = DbFixture.create();
    addTearDown(db.close);
    await DbFixture.seedAccount(db, id: 'a-1', type: 'cash', name: '現金');
    await DbFixture.seedCategory(db, id: 'c-food', kind: 'expense', name: '餐飲');
    await DbFixture.seedTx(
      db,
      id: 't-1',
      kind: 'expense',
      amountMinor: 100,
      accountId: 'a-1',
      category: 'c-food',
      merchant: '早餐店',
      occurredAt: DateTime.now().millisecondsSinceEpoch,
    );

    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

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

    // 開啟編輯視窗（點交易列）→ 分類彈窗。
    await tester.tap(find.textContaining('早餐店'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tx-edit-category')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tx-edit-category')));
    await tester.pumpAndSettle();
    expect(find.text('選擇分類'), findsOneWidget);

    // 選主類別「餐飲」→ 右欄出現「＋ 新增子類別」→ 點擊。
    await tester.tap(find.byKey(const Key('picker-main-餐飲')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('picker-add-sub')));
    await tester.pumpAndSettle();
    expect(
      find.text('新增子分類'),
      findsOneWidget,
      reason: 'PM 回報：原按鈕無反應——修復後應彈出命名對話框',
    );

    // 命名「手搖飲」→ 建立 → 編輯視窗分類欄即選入新子分類。
    await tester.enterText(
      find.byKey(const Key('tx-add-category-name')),
      '手搖飲',
    );
    await tester.tap(find.byKey(const Key('tx-add-category-save')));
    await tester.pumpAndSettle();

    expect(find.text('手搖飲'), findsOneWidget, reason: '建立後立即選入分類欄');
    // DB 端已建立（餐飲之子分類）。
    final row = db.select(
      "SELECT id FROM categories WHERE name = '手搖飲' AND parent_id = 'c-food'",
    );
    expect(row, isNotEmpty, reason: '子分類入庫且掛在餐飲下');
  });
}
