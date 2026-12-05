# Session 工作交接（session.md）

| 項目 | 內容 |
|---|---|
| 用途 | **休息／中斷工作前**記錄當前進度，下次開工快速恢復；配套規範見 `specs/plan/tasks.md` §0 |
| 原則 | ⓪**發佈前必經「本地預覽＋PM 親眼確認」**（PM 2026-10-23：未經預覽簽認不得 push tag；預覽形式＝UI_DEMO 畫廊/雛型 HTML/實機安裝，三者擇一並截圖或口頭確認）①離開前必填「目前快照＋下一步」②狀態同步回 `tasks.md` §6（🔴/🟢/🔵/✅）③工作變更必先 commit（或明確標註 WIP 原因）④**本地部署驗證**：整體軟體所有測試寫完＋全量綠燈後做**一次**（非每個功能做完就部署；PM 2026-10-20 指示），通過才 push ⑤執行每個任務前列出 TASK/TODOLIST 讓 PM 可見（PM 2026-10-19 指示）⑥**FE integration test 暫停**（PM 2026-10-24：多項 UI 尚在修正，**先不要跑 FE 測試**——待 PM 指示再恢復；檔案保留不刪）⑦**每次發行版必標註本版修改**（PM 2026-10-26）：發版前於 `CHANGELOG.md` 新增該版區段，CI 自動帶入 GitHub Release 說明——詳見 **§1.1**⑧**工作流程：每項修改建新分支＋一次 MR 到 `ios-pwa`**（PM 2026-11-23 指示）：`git checkout -b feat/xxx` → 修改＋commit → `git push origin feat/xxx` → **MR 到 `feature/ios-pwa`**（不可直接合併 main）。全部工作完成並經 PM 確認後，再統一 MR `feature/ios-pwa` → `main`。**禁止直接在 feature/ios-pwa/main 上修改＋推送**。 |

---

## 1. 休息前檢查清單（離開前逐項確認）

- [x] 當前情境的紅/綠燈狀態已記錄（§2 快照表）
- [x] `tasks.md` §6 對應任務狀態已回寫（本次：**M5 收尾完成**——F07-FE 6/6（DBG-007 三項複合缺陷修正）併入 main 39b5a26＋tag v0.4.11；FE 全回歸 **10/10**＋部署驗證通過）
- [x] 工作區已 commit（`git status` 乾淨）；分支已 push
- [x] truth 對齊：techstack v0.3.7；data-spec v0.3.2；dsl v1.5；T-H9 對齊測試（95 綠內）持續把關
- [x] 「下一步」精確到：Google OAuth 生產接線、驗收走查、PM 決策項（§3）
- [x] 若有進行中 Debug：`specs/plan/debug.md` 條目狀態已更新（DBG-001~**014**；DBG-008~014 均結案）
- [ ] **（發版前）`CHANGELOG.md` 已新增本版區段**（§1.1；未填不得發版）

### 1.1 發行說明（Release Notes）規則（PM 2026-10-26；**每次發版都必須標註改了什麼**）

> PM 指示：**「我要你在每次的發行版都要標註這次的發行修改了什麼」**——本節為固定工作規則。

- **唯一來源**：repo 根目錄 **`CHANGELOG.md`**（`## [x.y.z] - YYYY-MM-DD` 區段）。
- **格式**：固定分類 `### 新增 Added`／`### 變更 Changed`／`### 修正 Fixed`／
  `### 移除 Removed`／`### 文件同步 Sync`（無該類可省略）。
- **寫法**：白話（PM／QA 走查看得懂），不寫內部代號；必要時附 `FR-*`／`DBG-*` 供追溯。
- **填入時機**：**發版前**（與 `pubspec.yaml` 版本號一起改）——不可先 tag 再補。
- **自動化**：`tag-on-main.yml`（主徑）與 `release.yml`（後備）在發佈時以
  `body_path: release_notes.md` 把**該版區段**帶入 GitHub Release 說明
  （awk 擷取；**找不到區段** → `::warning::`＋Release 說明為佔位警示，仍會發佈，需事後補）。
- **發版四步**：①`pubspec.yaml` 改版本 ②`CHANGELOG.md` 新增該版區段
  ③PM 本地預覽＋**親口確認**（原則⓪） ④merge `main`＋push（自動建 tag 併四平台發佈）。


## 2. 目前快照（每次休息前更新此表）

| 欄位 | 內容 |
|---|---|
| 更新時間 | **2026-12-05（MR 合併收鏈＋全版本同步 PWA 批）**：**PR #9~#13 全部合併**（feat/scan-final→scan-camara-qr→overview-recent-tx-ledger-tile→account-reorder→fix/tx-edit-quick-add-category——合併前我方**預解五分支 session.md 衝突**：ios-pwa 側 docs 快照為分支側子集，逐支驗證零損失取分支側；f16 CI 紅修復＝scan-final 舊種子 due_date 寫死 2026-11-30→時鐘跨過徽章變「逾期」→改固定遠期 2027（67538be））。**PWA 部署鏈 0.6.5→0.6.9**（gh-pages）：**0.6.5** 總覽最近交易改用明細同款 TxTile（標題＝分類、副標＝時間·帳戶·商家·備註·標籤、分類 emoji 圓）；**0.6.6** 時間與帳戶拆兩行（時間含日期過長）；**0.6.7** 帳戶管理長按拖曳排序（sort_order 落地——明細 chips/總覽/快記全跟隨；onReorderItem 新 API）；**0.6.8** 重補齊；**0.6.9** 編輯交易分類彈窗「＋新增主類別/子類別」修復（CategoryAddRequested 被忽略＝按鈕無反應→快記同款即建即選）。**⚠️ 0.6.7 部署事故**：只帶最新一批→**擠掉 0.6.5/0.6.6 已上線改動**（PM 回報「本來改過的效果不見了」）；修復＝0.6.8 累疊三批重建＋建立 deploy-staging 累積分支慣例（主線合併完成後**退役**——部署改從 feature/ios-pwa 直接建構）。**⚠️ 建構教訓**：`flutter build web` 預設入口 lib/main.dart（含 dart:io）＝**1.17MB 空殼**（App 主體被 tree-shake、dart-define 失效）——**PWA 必須 `-t lib/main_web_app.dart`**（web 正式入口，wasm＋IndexedDB 開 DB）。**收尾批 chore/post-merge-cleanup（MR 待 PM）**：①統計頁恢復 0.6.4 核准版（合併鏈帶入被否決的 0.6.5~0.6.8 圖表迭代——退回月趨勢＋分類圓餅；實驗留 git 歷史供重做參照）②CI 提速（analyze/test 拆並行 job＋pub-cache 快取＋concurrency 同分支重複推送自動取消舊跑）。**全版本同步 PWA 批（PM 2026-12-05「所有 APP 版本同步 PWA 設計，以 PWA 為主」）**：盤點＝UI 單一程式庫（web/native 同頁同元件、寬度分流相同、入口注入一致），差異集中在平台 shim；TODOLIST 於 session-todo.md；**P4 點選對焦移除（PM）、字體統一取消（PM：各平台維持系統字體）**；**P1 掃描成功震動 native 補齊**（feat/native-scan-haptic——scan_haptics_native 原為 no-op→HapticFeedback.mediumImpact，零新依賴；317 綠）；**P2 native 相簿掃描修復**（fix/native-photo-import——真 bug：native Android 開系統檔案選擇器＝另一 Activity→App hidden/paused→生命週期停軌→返回後 resumed 被 _handling 擋、finally 只處理 web（30n 未涵蓋 native）＝相機凍結；修復＝finally 補 native 重啟（_resumeCameraAfterPhoto 同套重試）＋widget 測試（309 綠）；P2-1 照片統一 JPEG 重編碼**依調查取消**——純 Dart 解不了 HEIC（既有硬邊界）＋native 解碼器（iOS ImageIO/Android ImageDecoder）可解＝無一致性問題）；**P3 四平台版本號驗證 ✓**（release/tag workflow 皆注入 --dart-define=APP_VERSION）。**待 PM**：①合併 3 條 MR（chore/post-merge-cleanup、feat/native-scan-haptic、fix/native-photo-import；docs/pwa-sync-todolist 可選）②實機驗收（掃描震動/相簿掃描後相機/附件渲染/四平台版本號頁尾）③驗收走查後**統一 MR feature/ios-pwa→main 發版**（發版四步＋CHANGELOG；發行說明註記 Windows 附件 HEIC 需 HEIF 延伸）。**教訓**：①部署來源必須**累疊全部已上線功能**（比對前一版部署內容清單）②web 建構必帶 -t lib/main_web_app.dart ③widget 拖曳測試＝官方 longPressDrag 模式（moveTo 絕對位置＋目標列**下半部**——框架以 proxy 頂端判定落點）④ReorderableListView 用新 API onReorderItem（onReorder 已棄用）。**（2026-11-27 ～ 2026-12-01 快照：已遷出 → `session-archive.md`） |