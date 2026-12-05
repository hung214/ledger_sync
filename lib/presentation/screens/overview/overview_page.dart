import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../application/budgets/budget_evaluator.dart';
import '../../../application/lock/lock_fe_state.dart';
import '../../../application/providers.dart';
import '../../../application/scan/scan_state.dart';
import '../../../application/stats/monthly_stats_service.dart';
import '../../../application/accounts/totals_service.dart';
import '../../../core/clock.dart';
import '../../../core/version.dart';
import '../../../data/sqlite/app_database.dart';
import '../../../domain/services/balance_calculator.dart';
import '../../category_display.dart';
import '../../theme/app_theme.dart';
import '../credit_card/credit_card_page.dart';
import '../demo/demo_gallery_page.dart';
import '../ledger/ledger_page.dart';
import '../scan/scan_page.dart';
import '../settings/settings_hub_page.dart';

/// 總覽頁（FR-R1；對照雛型 `specs/plan/ui/01-dashboard.html`）。
///
/// 版面：本月收支（支出/收入/結餘）→ 資產/負債/淨值 → 收入目標 →
/// 預算摘要 → 帳戶 → 最近交易（版本頁尾）。
/// **雙殼辨識**：寬螢幕（≥700px，桌面 Rail 殼）**雙欄**並排；窄螢幕（行動
/// 底部導覽殼）單欄堆疊——同一份元件、密度與欄數依寬度分流。
///
/// 相容性（FE 斷言紅線）：`privacy-toggle`／`scan-entry`／`app-settings`
/// key、帳戶列 `find.text('餘額 N')`（唯一）、帳戶名可點（f04 進信用卡）、
/// 遮蔽時**全部金額** `●●●●`。
///
/// **最近交易（PM 2026-12-04）**：與明細頁**同一顆 [TxTile]**——標題＝分類、
/// 副標兩行（第 1 行＝日期時間、第 2 行＝`帳戶[ · 商家][ · 備註][ · 標籤]`，
/// 時間含日期過長故拆行）、分類 emoji 圓、金額色規同明細
/// （原自製列＝商家/類別擇一標題、無備註，已退役）。
class OverviewPage extends ConsumerStatefulWidget {
  const OverviewPage({super.key});

  @override
  ConsumerState<OverviewPage> createState() => _OverviewPageState();
}

/// 總覽頁（PM 2026-11-30：收支面板**切換月份**——面板左右滑動＝上月/下月，
/// 連點兩下＝月份選擇器）。
class _OverviewPageState extends ConsumerState<OverviewPage> {
  /// 顯示月份（預設＝本月）。
  (int, int) _month = () {
    final now = Clock.now();
    return (now.year, now.month);
  }();

  void _shiftMonth(int delta) {
    final (y, m) = _month;
    final d = DateTime(y, m + delta);
    setState(() => _month = (d.year, d.month));
  }

  /// 雙擊：回到本月（PM 2026-11-30）。
  void _backToCurrentMonth() {
    final now = Clock.now();
    setState(() => _month = (now.year, now.month));
  }

  /// 月份選擇器（長按收支面板開啟——年 ◀▶＋12 月格）。
  /// **有資料的月份變色**（PM 2026-12-05：一眼看出哪個月有記錄）——
  /// 開啟前掃一次交易（年,月）集合傳入對話框。
  Future<void> _pickMonth() async {
    final db = ref.read(dbProvider);
    final monthsWithData = <(int, int)>{
      for (final t in db.allTransactions())
        if (t.deletedAt == null)
          (
            DateTime.fromMillisecondsSinceEpoch(t.occurredAt).year,
            DateTime.fromMillisecondsSinceEpoch(t.occurredAt).month,
          ),
    };
    final picked = await showDialog<(int, int)>(
      context: context,
      builder: (dialogContext) =>
          _MonthPickerDialog(initial: _month, monthsWithData: monthsWithData),
    );
    if (picked != null) setState(() => _month = picked);
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final accounts = ref.watch(activeAccountsProvider);
    final txs = ref.watch(ledgerProvider).map(txEntity).toList();
    const calc = BalanceCalculator();
    final db = ref.watch(dbProvider);
    final evaluator = BudgetEvaluator(db);
    // 切換月份（PM 2026-11-30）：收入目標與預算摘要跟著 _month 切換
    // （BudgetEvaluator 本就支援 month 參數——總覽原先未傳）。
    final monthDate = DateTime(_month.$1, _month.$2);
    final goal = evaluator.incomeGoalStatus(month: monthDate);
    final monthly = MonthlyStatsService(db);
    final masked = ref.watch(privacyMaskedProvider);
    final fmt = NumberFormat('#,###');
    final tokens = AppTokens.of(context);
    // FR-A6 合併計算：僅計入 includeInTotals && !archived（TotalsService）。
    // 三卡隨月份切換（PM 2026-12-05）：顯示**該月月底時點**快照——
    // 當月＝現在（Clock.now，與現況相同）；過去/未來月＝次月 1 日 0 點
    // （DateTime(y, m+1) 自動進位年，＝月末後無交易之月底結算值；
    // 未來月含全部既有交易＝顯示現值，語意合理）。期初餘額不受過濾影響。
    final now = Clock.now();
    final asOfMs = (_month.$1 == now.year && _month.$2 == now.month)
        ? now.millisecondsSinceEpoch
        : DateTime(_month.$1, _month.$2 + 1).millisecondsSinceEpoch;
    final totals = TotalsService(db).compute(asOfMs: asOfMs);

    String money(int minor) => masked ? '●●●●' : fmt.format(minor);
    String signed(int minor, {required bool minus}) =>
        masked ? '●●●●' : '${minus ? '−' : '+'}${fmt.format(minor)}';

    final asset = totals.assetsMinor;
    final liability = totals.liabilitiesMinor;
    // 最近交易（PM 2026-12-04）：**與明細頁同一顆 TxTile**——原自製列
    // （標題＝商家/類別擇一、無備註）與明細顯示不一致。ledgerProvider 已
    // 濾刪除＋occurred_at 降冪；索引與明細 tileFor 同款（帳戶名／分類圖示
    // 跟隨主類別／附件 📷）。
    final recentTop = ref.watch(ledgerProvider).take(3).toList();
    final accountById = {for (final a in accounts) a.id: a};
    final catById = {
      for (final c in db.categoriesByKind('expense')) c.id: c,
      for (final c in db.categoriesByKind('income')) c.id: c,
    };
    String? iconOf(String? categoryId) {
      final c = categoryId == null ? null : catById[categoryId];
      return c == null ? null : categoryEmojiOf(c, byId: catById);
    }

    final attachmentTxIds = ref.watch(attachmentTxIdsProvider);
    TxTile recentTileFor(TxRow r) => TxTile(
      tx: r,
      accountName: accountById[r.accountId]?.name ?? '',
      toAccount: r.toAccountId == null ? null : accountById[r.toAccountId!],
      categoryName: r.kind == 'repayment'
          ? '信用卡繳款' // T80：還款固定標籤（不建真分類）。
          : r.categoryId == null
          ? '未分類'
          : (db.categoryName(r.categoryId!) ?? '未分類'),
      categoryId: r.categoryId,
      categoryIcon: iconOf(r.categoryId),
      note: r.note,
      hasAttachment: attachmentTxIds.contains(r.id),
      tableLayout: false,
      showFullDate: true, // 總覽無分日標題——列上顯示完整日期時間。
      timeOnOwnLine: true, // PM 2026-12-04：時間含日期過長——與帳戶拆兩行。
      masked: masked, // FR-X3：遮蔽紅線（原總覽列金額 ●●●●）延續。
      contentPadding: EdgeInsets.zero, // 與區塊卡內帳戶列對齊。
    );

    final primary = <Widget>[
      if (accounts.isEmpty)
        const _Section(
          child: Column(
            children: [
              Icon(Icons.account_balance_wallet_outlined, size: 36),
              SizedBox(height: 8),
              Text('尚無帳戶——建立帳戶後這裡會顯示餘額'),
            ],
          ),
        ),
      _Section(
        title: '${_month.$1} 年 ${_month.$2} 月收支',
        trailing: const Icon(Icons.unfold_more, size: 16),
        child: GestureDetector(
          // **左右滑動切月**（PM 2026-11-30）：向左＝上月、向右＝下月；
          // **連點兩下**＝月份選擇器。
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            // 向左滑＝下個月、向右滑＝上個月（PM 2026-11-30 調整）。
            if (v < -120) _shiftMonth(1);
            if (v > 120) _shiftMonth(-1);
          },
          onDoubleTap: _backToCurrentMonth,
          onLongPress: _pickMonth,
          behavior: HitTestBehavior.opaque,
          child: Column(
            children: [
              // 標籤帶月份前綴——避免與明細語意斷言（F02「儲值不顯示『支出』」）
              // 之全域文字比對衝突（IndexedStack 會同時建入所有分頁）。
              _MoneyRow(
                label: '${_month.$2} 月支出',
                value: signed(
                  monthly.expenseMinorFor(_month.$1, _month.$2),
                  minus: true,
                ),
                color: tokens.danger,
              ),
              const SizedBox(height: 6),
              _MoneyRow(
                label: '${_month.$2} 月收入',
                value: signed(
                  monthly.incomeMinorFor(_month.$1, _month.$2),
                  minus: false,
                ),
                color: tokens.success,
              ),
              const SizedBox(height: 6),
              _MoneyRow(
                label: '結餘',
                value: money(
                  monthly.incomeMinorFor(_month.$1, _month.$2) -
                      monthly.expenseMinorFor(_month.$1, _month.$2),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '← 右滑上月 · 左滑下月 · 雙擊回本月 · 長按選月份 →',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: Theme.of(context).colorScheme.outline),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      // PM 2026-11-27：三卡（資產/負債/淨值）並排；任一卡**實際渲染折行** →
      // 三卡改**獨立一行**。偵測＝渲染後量測 RenderParagraph 高度
      // （跨裝置／系統字級／字型差異皆以實際渲染為準，不需字元數預估）。
      _StatRow(
        asset: money(asset),
        liability: money(liability),
        net: money(asset - liability),
      ),
      const SizedBox(height: 8),
      _Section(
        title: '收入目標',
        trailing: goal == null
            ? null
            : _Badge(
                goal.achieved
                    ? '已達成 ${goal.ratePercent}%'
                    : '進行中 ${goal.ratePercent}%',
              ),
        child: goal == null
            ? Text('未設定——於預算頁設定後顯示進度', style: TextStyle(color: tokens.subText))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 單一 Text 保留「{已達成} / 目標 {目標}」精確格式
                  // （F05-FE 以 find.text 嚴格比對；勿拆成兩個 Text）。
                  Text(
                    '${money(goal.achievedMinor)} / 目標 ${money(goal.goalMinor)}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: tokens.success,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: goal.goalMinor <= 0
                          ? 0
                          : (goal.achievedMinor / goal.goalMinor).clamp(
                              0.0,
                              1.0,
                            ),
                      minHeight: 8,
                      color: tokens.success,
                      backgroundColor: tokens.track,
                    ),
                  ),
                ],
              ),
      ),
    ];

    final secondary = <Widget>[
      if (db.allBudgets().where((b) => b.categoryId != null).isNotEmpty)
        _Section(
          title: '預算摘要',
          child: Column(
            children: [
              for (final b in db.allBudgets())
                if (b.categoryId != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: _BudgetSummaryItem(
                      // 雛型 01-dashboard：名稱＋用量/額度（%）＋進度條＋
                      // ⚠ 門檻警示（≥80% 琥珀／超支紅——AC-05）。
                      name: db.categoryName(b.categoryId!) ?? '分類預算',
                      usageMinor:
                          evaluator
                              .categoryUsage(b.categoryId!, month: monthDate)
                              ?.totalMinor ??
                          0,
                      amountMinor: b.amountMinor,
                    ),
                  ),
            ],
          ),
        ),
      _Section(
        title: '帳戶',
        child: Column(
          children: [
            for (final row in accounts)
              ListTile(
                key: Key('account-${row.id}'),
                contentPadding: EdgeInsets.zero,
                onTap: row.type == 'credit'
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CreditCardPage(cardAccountId: row.id),
                        ),
                      )
                    : null,
                leading: Icon(_accountIcon(row.type)),
                title: Text(row.name),
                subtitle: row.type == 'credit'
                    ? const Text('點擊檢視帳單')
                    // FR-A2：不計入合併統計之帳戶標示（總覽合計已排除）。
                    : (!row.includeInTotals
                          ? const Text('不計入合併', key: Key('acct-excluded-badge'))
                          : null),
                trailing: Text(
                  // F02-FE S2：餘額千分位；F08-FE S5：隱私遮蔽（●●●●）。
                  // **T79 修復**（PM 2026-11-24）：信用卡列＝**負債語意**——
                  // 顯示「應付 N」（creditUnpaidTotal，還款即扣減→平帳），
                  // 與明細頁一致；原先誤用 assetBalance（repayment 信用卡端
                  // 不計→繳款後恆顯示 −消費額，帳戶不平）。
                  row.type == 'credit'
                      ? '應付 ${money(calc.creditUnpaidTotal(card: accountEntity(row), txs: txs))}'
                      : '餘額 ${money(calc.assetBalance(account: accountEntity(row), txs: txs))}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
          ],
        ),
      ),
      _Section(
        title: '最近交易',
        child: recentTop.isEmpty
            ? Text('尚無交易——點「+」快記第一筆', style: TextStyle(color: tokens.subText))
            : Column(
                children: [
                  for (var i = 0; i < recentTop.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    recentTileFor(recentTop[i]),
                  ],
                ],
              ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('總覽'),
        actions: [
          // 隱私遮蔽開關（FR-X3；F08-FE S5）。
          IconButton(
            key: const Key('privacy-toggle'),
            tooltip: '遮蔽金額',
            onPressed: () => ref.read(privacyMaskedProvider.notifier).toggle(),
            icon: Icon(
              ref.watch(privacyMaskedProvider)
                  ? Icons.visibility_off
                  : Icons.visibility,
            ),
          ),
          // 掃描入口（FR-S6：獨立於快記大鈕；F03 S1）。
          IconButton(
            key: const Key('scan-entry'),
            tooltip: '掃描',
            onPressed: () => openScanFlow(context, ref),
            icon: const Icon(Icons.document_scanner_outlined),
          ),
          // 設定入口（M7 恢復——PM 2026-10-21 決策含雲端同步）。
          IconButton(
            key: const Key('app-settings'),
            tooltip: '設定',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsHubPage()),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: 'UI Demo（設計參考）',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DemoGalleryPage()),
            ),
            icon: const Icon(Icons.palette_outlined),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // 桌面板（Rail 殼／寬視窗）雙欄；行動版單欄堆疊（雙殼辨識）。
          final wide = constraints.maxWidth >= 700;
          final footer = Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 8),
            child: Center(
              child: Text(
                'LedgerSync V$appVersion',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          );
          if (!wide) {
            return ListView(
              padding: const EdgeInsets.all(12),
              children: [...primary, ...secondary, footer],
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Column(children: primary)),
                  const SizedBox(width: 16),
                  Expanded(child: Column(children: secondary)),
                ],
              ),
              footer,
            ],
          );
        },
      ),
    );
  }
}

/// 區塊卡（標題＋內容；對照雛型卡片樣式）。
/// 預算摘要項（T74，PM 2026-11-24——對照雛型 01-dashboard）：
/// 名稱（粗體）＋「用量 / 額度（%）」＋進度條（8px）＋⚠ 門檻警示行。
/// 色階 AC-05：<80% 主色、≥80% 琥珀、≥100% 紅；門檻行 ≥80% 顯示。
class _BudgetSummaryItem extends StatelessWidget {
  const _BudgetSummaryItem({
    required this.name,
    required this.usageMinor,
    required this.amountMinor,
  });

  final String name;
  final int usageMinor;
  final int amountMinor;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final fmt = NumberFormat('#,###');
    final pct = amountMinor <= 0 ? 0.0 : usageMinor * 100 / amountMinor;
    final over = usageMinor > amountMinor;
    final warn = pct >= 80;
    final accent = over
        ? tokens.danger
        : (warn ? tokens.warning : AppTokens.brandSeed);
    // 百分比：整數值顯示整數（50%），含小數顯示一位（87.5%）。
    final pctText = pct % 1 == 0
        ? pct.toStringAsFixed(0)
        : pct.toStringAsFixed(1);
    return Column(
      key: Key('budget-progress-$name'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              // **金額單位＝台幣元**（TWD zero-decimal——amountMinor 即元，
              // PM 2026-11-24 指正；**不可 ~/ 100**，那是分→元語意）。
              '${fmt.format(usageMinor)} / '
              '${fmt.format(amountMinor)}（$pctText%）',
              style: TextStyle(fontSize: 12, color: accent),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: LinearProgressIndicator(
              value: pct <= 0 ? 0 : min(pct / 100, 1.0),
              color: accent,
              backgroundColor: tokens.track,
            ),
          ),
        ),
        if (warn) ...[
          const SizedBox(height: 6),
          Text(
            over ? '⚠ 已超出預算' : '⚠ 已達 80% 警告門檻（N-1 已發送一次）',
            style: const TextStyle(fontSize: 11, color: Color(0xFF98A5A4)),
          ),
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({this.title, this.trailing, required this.child});

  final String? title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title!,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: tokens.subText,
                    ),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 10),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: tokens.subText)),
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: color ?? Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    this.danger = false,
    this.valueKey,
  });

  final String label;
  final String value;
  final bool danger;

  /// 渲染後實測折行用（_StatRow 量測此 Text 的實際高度）。
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: tokens.subText)),
            const SizedBox(height: 4),
            Text(
              value,
              key: valueKey,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: danger
                    ? tokens.danger
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 資產／負債／淨值三卡（PM 2026-11-27）：**渲染後實測折行** → 自動改三行。
///
/// 偵測方式：先以 Row（三等寬）渲染，post-frame 量測各金額 Text 的
/// RenderParagraph 高度——超過單行（>30px）＝折行（擠壓）→ 改 Column
/// 獨立一行。以**實際渲染**為準：跨裝置／系統字級／字型差異不會漏判
/// （字元數／TextPainter 預估在 iOS web 曾低估）。金額變動時重新評估。
class _StatRow extends StatefulWidget {
  const _StatRow({
    required this.asset,
    required this.liability,
    required this.net,
  });

  final String asset;
  final String liability;
  final String net;

  @override
  State<_StatRow> createState() => _StatRowState();
}

class _StatRowState extends State<_StatRow> {
  final List<GlobalKey> _valueKeys = [
    GlobalKey(debugLabel: 'stat-asset-value'),
    GlobalKey(debugLabel: 'stat-liability-value'),
    GlobalKey(debugLabel: 'stat-net-value'),
  ];

  bool _stacked = false;
  Timer? _settleTimer;

  void _recheck() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _stacked) return;
      var wrapped = false;
      for (final k in _valueKeys) {
        final ro = k.currentContext?.findRenderObject();
        if (ro is RenderBox && ro.hasSize && ro.size.height > 30) {
          wrapped = true; // 金額折成兩行＝擠壓（單行 18px ≈ 24px 高）
        }
      }
      if (wrapped && mounted) setState(() => _stacked = true);
    });
  }

  @override
  void initState() {
    super.initState();
    _recheck();
    // web 字型晚載：首排量測可能用 fallback 字距——600ms 後（字型已載入）
    // 重置並重測一次（自癒，PM 2026-11-27 與明細 chips 同款字型競態防護）。
    _settleTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() => _stacked = false);
      _recheck();
    });
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _StatRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset ||
        oldWidget.liability != widget.liability ||
        oldWidget.net != widget.net) {
      _stacked = false; // 金額變動 → 重新評估
      _recheck();
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget card(int i, String label, String value, {bool danger = false}) =>
        _StatCard(
          label: label,
          value: value,
          danger: danger,
          valueKey: _valueKeys[i],
        );
    final cards = [
      card(0, '資產', widget.asset),
      card(1, '負債', widget.liability, danger: true),
      card(2, '淨值', widget.net),
    ];
    if (_stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in cards) ...[c, const SizedBox(height: 8)],
        ],
      );
    }
    // 未堆疊：排好後 post-frame 實測（折行 → 下一幀改堆疊）。
    _recheck();
    return Row(
      children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 8),
        Expanded(child: cards[1]),
        const SizedBox(width: 8),
        Expanded(child: cards[2]),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: tokens.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: tokens.success,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 帳戶類型圖示（UI 打磨；AccountType 對映——一眼辨識帳戶性質）。
IconData _accountIcon(String type) => switch (type) {
  'cash' => Icons.payments_outlined,
  'bank' => Icons.account_balance_outlined,
  'credit' => Icons.credit_card,
  'ewallet' => Icons.contactless_outlined,
  _ => Icons.account_balance_wallet_outlined,
};

/// 月份選擇器（雙擊收支面板開啟——年 ◀▶＋12 月格；PM 2026-11-30）。
class _MonthPickerDialog extends StatefulWidget {
  const _MonthPickerDialog({
    required this.initial,
    required this.monthsWithData,
  });

  final (int, int) initial;

  /// 有交易的 (年,月) 集合（月格變色標示——PM 2026-12-05）。
  final Set<(int, int)> monthsWithData;

  @override
  State<_MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<_MonthPickerDialog> {
  late int _year; // 可調整（PM 2026-12-05 修復：原 late final——◀▶/下拉
  // 重新賦值即 LateInitializationError＝年份一直不對、無法調整月份）
  late final int _selectedMonth;

  /// 可選年份（遞增）＝**有資料的年份＋系統今年**（PM 2026-12-05：
  /// 無資料年份不顯示不可選——ex 2025 沒資料就不出現；系統年份即使
  /// 尚無資料也可選——記錄當月需要）。目前檢視中的年份防禦性保留
  /// （滑動可能停在無資料月份）。
  late final List<int> _years;

  @override
  void initState() {
    super.initState();
    _year = widget.initial.$1;
    _selectedMonth = widget.initial.$2;
    final yearsWithData = {for (final (y, _) in widget.monthsWithData) y};
    _years =
        (yearsWithData
              ..add(Clock.now().year)
              ..add(_year))
            .toList()
          ..sort();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: _years.indexOf(_year) > 0
                ? () =>
                      setState(() => _year = _years[_years.indexOf(_year) - 1])
                : null,
          ),
          Expanded(
            child: DropdownButton<int>(
              value: _year,
              isExpanded: true,
              underline: const SizedBox(),
              alignment: Alignment.center,
              items: [
                for (final y in _years)
                  DropdownMenuItem(
                    value: y,
                    child: Text(
                      '$y 年',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
              ],
              onChanged: (y) {
                if (y != null) setState(() => _year = y);
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _years.indexOf(_year) < _years.length - 1
                ? () =>
                      setState(() => _year = _years[_years.indexOf(_year) + 1])
                : null,
          ),
        ],
      ),
      content: SizedBox(
        width: 260,
        child: GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          childAspectRatio: 1.35,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (var m = 1; m <= 12; m++)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  side: BorderSide(
                    color: m == _selectedMonth
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outline
                              .withValues(alpha: 0.4),
                  ),
                  backgroundColor: m == _selectedMonth
                      ? Theme.of(context).colorScheme.primaryContainer
                      : null,
                ),
                onPressed: () => Navigator.of(context).pop((_year, m)),
                child: Text(
                  '$m',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: m == _selectedMonth
                        ? FontWeight.w700
                        : widget.monthsWithData.contains((_year, m))
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: m == _selectedMonth
                        ? Theme.of(context).colorScheme.primary
                        // **有資料的月份＝主色加粗**（PM 2026-12-05：
                        // 一眼看出哪個月有記錄）；無資料＝淡化。
                        : widget.monthsWithData.contains((_year, m))
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurface
                              .withValues(alpha: 0.45),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
      ],
    );
  }
}
