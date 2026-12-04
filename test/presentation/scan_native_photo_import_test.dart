import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_sync/application/first_run_bootstrap.dart';
import 'package:ledger_sync/application/providers.dart';
import 'package:ledger_sync/application/scan/scan_state.dart';
import 'package:ledger_sync/presentation/screens/scan/invoice_camera_scan_page.dart';
import 'package:ledger_sync/presentation/theme/app_theme.dart';

import '../helpers/db_fixture.dart';

/// **native 相簿掃描回來的相機重啟**（PWA 同步 TODOLIST P2——30n 只修了
/// web-Android）：native Android 開系統檔案選擇器＝另一 Activity→App
/// hidden/paused→本頁生命週期停軌；返回後 resumed 被 _handling 擋、
/// finally 原本只處理 web→相機凍結。修復＝finally 補 native 重啟
/// （_resumeCameraAfterPhoto 同套重試）。
///
/// 測試環境（VM＝TargetPlatform.android、無相機平台）：
/// 相機必然未啟動（_cameraStarted=false）→ 匯入流程結束後應走重啟重試；
/// 無平台通道 → 3 次重試全數失敗 → 錯誤訊息「相機重啟失敗」浮現
/// ＝**重啟路徑確實被走到**（修復前：無人重啟、訊息不會出現）。
void main() {
  testWidgets('native 相簿掃描（取消）→ 相機重啟路徑被觸發', (tester) async {
    final db = DbFixture.create();
    addTearDown(db.close);
    await FirstRunBootstrap.seedIfNeeded(db);

    final container = ProviderContainer(
      overrides: [
        dbProvider.overrideWithValue(db),
        // 使用者取消（回 null）——重點在 finally 的相機重啟。
        importPipelineProvider.overrideWithValue(() async => null),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const InvoiceCameraScanPage(),
        ),
      ),
    );
    // 掃描線＝無限 repeat 動畫——pumpAndSettle 永不收斂，用有界 pump。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2000));

    // 相簿入口（頂部列；底部面板另有同款圖示——取第一個）。
    await tester.tap(find.byIcon(Icons.photo_library_rounded));
    // 流程結束（取消）→ finally → 重啟重試 3×800ms（fake time 由 pump 推進）。
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump();

    expect(
      find.textContaining('相機重啟失敗'),
      findsOneWidget,
      reason:
          'P2 修復：native 相簿掃描後必須走到相機重啟路徑'
          '（修復前 finally 只處理 web——訊息不會出現）',
    );
  });
}
