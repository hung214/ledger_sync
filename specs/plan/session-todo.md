> 規則：每次收到 PM 回饋 → 先把 TODO 落到本檔 → 做完打勾 → 全數完成後保留紀錄。
> 未完成項目跨輪保留。發版前本檔應全數打勾。
>
> **分支現況（2026-12-05）**：
> - `feature/ios-pwa`（主線）：PR #9~#13 全數合併（掃描＋總覽最近交易
>   ＋帳戶排序＋編輯交易修復）；收尾 MR（統計頁恢復＋CI 提速）待 PM
> - 部署來源改為 `feature/ios-pwa` 直接建構（deploy-staging 退役）

## 私有化遷移批（PM 2026-12-05 定案 B-free：ledgerSyncDev 私人開發＋ledger_sync 公開發佈）

- [x] 私人 repo `ledgerSyncDev` 建立＋Fine-grained PAT（`ledger-sync-release`，
  僅 hung214/ledger_sync 的 Contents 讀寫）→ secret `RELEASES_PAT`
- [x] 鏡像推送全部分支＋tags（完整歷史備份）
- [x] 本地 remote 重整：origin＝ledgerSyncDev（日常開發）、publish＝
  ledger_sync（CI 發佈專用）
- [x] 發佈工作流 `publish.yml`（tag-on-main 退役）：merge release → main
  觸發——標籤（冪等）→四平台＋web 建置→web 推公開 gh-pages＋四平台
  產物＋CHANGELOG 發行說明在公開 repo 建 Release；web 空殼防護（<3MB 擋）
- [x] 教學文件 `specs/plan/private-repo-migration.md`（架構/設定/日常/
  發版/維運/疑難排解/誠實聲明）
- [x] 發佈已觸發：main 快進至 0.7.0（97308c1）→ Actions 建置中
## 互動統一批（PM 2026-12-11：小算盤 OK 改收起＋儲存鈕補齊＋重複掃描提示）

- [x] 編輯交易商家欄補下拉鈕（快記/確認卡同款；池依支出/收入分離）→ **v0.7.1** 已發佈
- [x] 小算盤 OK 鈕全站改「收起」（＝態求值不變）＋右下角儲存鈕補齊
  （桌面快記面板新增 desktop-quick-save；確認卡儲存鈕放行桌面）
  ＋桌面面板常駐改聚焦滑入 → **v0.7.2** 已發佈
- [x] 掃描頁重複掃描提示（膠囊 2 秒消失、重觸發計時重置）＋
  _statusChip 窄視窗溢出修復 → v0.7.2
- [x] keypad 按鈕文字回「OK」（PM 指示；功能維持收起）→ **v0.7.3** 已發佈
- [x] 測試：334 綠（新增 5：商家下拉 2＋掃描提示 3）；integration_test
  同步 6 處（含 2026-11-26 起 FilledButton 型別漂移一併修正）
- [ ] PM 實機驗收（0.7.3 走查：五頁 OK 收起＋儲存鈕＋重複掃描提示）

- [x] **遷移完成驗證 ✓**：公開 gh-pages＝V0.7.0（版本戳 ×2）＋**Release v0.7.0 五產物**（Android APK 82MB／iOS IPA 12MB（未簽名）／macOS DMG 28MB／Windows exe 12MB＋zip 15MB）——管線端到端運作
- [x] 發佈管線除錯（三連坑，全修）：
  ①publish.yml YAML 語法錯誤——build-android 的讀版本號被我寫成
  單行 run（值內含「version: 」冒號空格＝解析爆炸）→ 改多行區塊
  ②gh-pages 推送的 git 身份設在 clone 前（錯 repo）→ 移到 public-web 內
  ③建置未鎖 flutter 3.47.7 → CI 抓最新 stable＝AGP 9.1.1 驗證失敗
  （本機鎖 3.47.7 所以本機可建）→ 全部建置 job 補 flutter-version 釘版
- [ ] 驗證：公開 gh-pages 出現 V0.7.0＋Release v0.7.0（四平台產物）
  ——修復後新 run 建置中（df88b1f 觸發）
- [ ] 誠實聲明：已公開歷史收不回；保護的是未來

## mac 桌面互動批（PM 2026-12-05 回報：①月份選擇年份一直不對、無法調整 ②帳戶無法排序）

- [x] **①月份選擇修復**：`_year` 原為 late final 卻被 ◀▶/下拉重新賦值＝
  執行期 LateInitializationError（PWA 同樣中——11-30「前一年無法選」
  的未解根因）→ 改可變＋◀▶夾限下拉範圍
- [x] **②帳戶排序修復**：拖曳啟動器平台分流——桌面＝按住即拖
  （ImmediateMultiDrag）；觸控＝長按（DelayedMultiDrag）
- [x] macOS＋滑鼠三條再現測試（選擇器開啟／◀ 換年／滑鼠拖曳排序）
  ——分支 `fix/macos-desktop-interactions`（321 綠）
- [ ] 實機驗收待 PM

## 總覽月份快照批（PM 2026-12-05：切月時資產/負債/淨值對應變動）

- [ ] TotalsService.compute 加 asOfMs（交易僅計 occurredAt < asOf；
  期初永遠計入）＋總覽三卡傳月份邊界（當月＝now；過去/未來月＝次月
  1 日 0 點）——subagent 實作中（feat/overview-month-totals，
  疊在 fix/macos-desktop-interactions 之上）
- [x] 批次測試 ✓（合併分支全套 317+1 綠＋analyze 0；JSON reporter
  398 testDone 零 error——compact 計數 310/318 差異＝reporter 顯示
  特性，非 coverage 缺口）＋asOfMs 單元 4 條＋切月整合 1 條
- [x] **PWA 部署 0.6.11**（gh-pages d416bc7，CDN 驗證 ✓——累積：
  分類管理＋mac 互動修復＋月份快照）＋本地包 0.6.11 重建中（subagent）
- [ ] PM 合併 **feat/overview-month-totals**（單獨一條＝全部內容：
  16b965a＋分類管理＋mac 修復＋月份快照；fix/category-accordion 與
  fix/macos-desktop-interactions 兩 MR 內容已含——合併本條後可關閉）
- [ ] 實機驗收待 PM

## 選月選擇器批（PM 2026-12-05：①有資料月份變色 ②包含年份過濾）

- [x] **有資料的月份變色**：開啟選月對話框前掃交易（年,月）集合——
  有資料月份＝主色加粗、無資料＝淡化 45%
- [x] **年份過濾**：年份下拉只列**有資料的年份＋系統今年**（無資料且
  非系統年不顯示不可選——ex 2025 沒資料就不出現；2027-01 尚未輸入
  但身為系統年可選）；◀▶ 在可選年份集合內移動（邊界＝按鈕停用）；
  對話框時鐘改 Clock（可測試）
- [x] 分支 `feat/month-picker-data-months`（疊在
  feat/overview-month-totals 之上）——測試 3 條（變色／年份過濾／
  系統年保留）＋切月整合 1 條＋mac 互動測試對齊年份過濾語意
- [x] 全套 **320+1 綠**＋analyze 0（含年份過濾後的組合狀態）
- [x] **0.6.13 三件套建置＋PWA 部署**（subagent——macOS/APK/web；
  0.6.12 建至一半改為 0.6.13 一次建齊＝含年份過濾）
- [ ] PM 合併（合併命令於批次驗證後提供——疊放鏈最頂＝單條合併
  即全部）

## 分類管理批（PM 2026-12-05 三指示：摘要太長壓縮手機畫面＋主類別文字放大＋展開互斥）

- [x] **摘要去掉子類別名**（「子分類 7：早餐、中餐…」→「子分類 7」——
  點主類別展開即可見子列）
- [x] **主類別文字放大**（fontSize 14→16——空間釋出後）
- [x] **手風琴展開**：展開任一主類別→其他全部收合（單一 _expandedId
  取代 Set；＋子分類自動展開同款）
- [x] 分支 `fix/category-accordion`（分類測試＋手風琴斷言更新）——
  **APP／PWA 同碼庫同步**（PWA 部署 0.6.10＋本地 macOS/APK 重建，
  subagent 並行執行中；批次測試＝回主工作統一跑）

## 全版本同步 PWA 設計（PM 2026-12-05：差異以 PWA 為主）

> 盤點結論：UI 為單一 Flutter 程式庫（web/native 同頁同元件、寬度分流
> 相同、入口 provider 注入一致）——差異集中在**平台 shim 與裝置能力**。
> 以下 TASK 按「UX 可見差異」排序；**不動項**列於末（有意保留各自慣例）。

- [x] **TASK P1：掃描成功震動——native 補齊（PWA 有、原生沒有）**
  - [x] P1-1 `scan_haptics_native.dart` 實作：`HapticFeedback.mediumImpact`
    （零新依賴；iOS/Android 生效、macOS/Windows 平台通道靜默忽略、
    fire-and-forget 不阻塞掃描主流程）——分支 `feat/native-scan-haptic`
  - [x] P1-2 web 路徑不回歸（navigator.vibrate 維持；檔案未動）
  - [x] P1-3 全套 317 綠＋analyze 0；**iOS/Android 實機震動待 PM 驗收**
- [x] **字體統一——PM 裁決不做**（2026-12-05：「如果 PWA 可以，
  就不用 P2」——各平台維持系統字體，差異接受）
- [x] **TASK P2：native 相簿掃描對齊 web 流程**——分支 `fix/native-photo-import`
  - [x] P2-1 **照片重編碼取消**（調查後調整）：純 Dart 解不了 HEIC
    （session 既有硬邊界教訓）——native 統一 JPEG 需平台通道成本高；
    且 native 平台解碼器（iOS ImageIO/Android ImageDecoder）本可渲染
    HEIC 附件＝無一致性問題。**改為實機驗證附件渲染**（Windows HEIC
    需裝置裝 HEIF 延伸——發行說明註記即可）
  - [x] P2-2 **相機停啟對齊（真 bug 修復）**：native Android 開系統
    檔案選擇器＝另一 Activity→App hidden/paused→本頁生命週期停軌；
    返回後 resumed 被 _handling 擋、finally 只處理 web（30n 未涵蓋
    native）＝**相簿掃描回來相機凍結**。修復＝finally 補 native 重啟
    （_resumeCameraAfterPhoto 同套重試；iOS/macOS/Windows 暫態不停軌
    者自然跳過）＋widget 測試（取消情境→重啟路徑確實走到）
  - [x] P2-3 全套 309 綠＋analyze 0；**Android/iOS 實機驗證待 PM**
- [x] **TASK P3：原生四平台版本號顯示驗證**（快速）
  - release.yml/tag-on-main.yml 四平台 build 指令皆帶
    `--dart-define=APP_VERSION=$VER` ✓（apk/windows/macos/ios）——
    發行版頁尾顯示 V 號；本機開發顯示 dev 為正常

**不動項（有意保留各自平臺慣例——建議不同步）**：
- 各平台掃描引擎（iOS Vision／Android ML Kit／web zxing-wasm）——UI 同頁，
  引擎各自最強（PM 前裁決原生引擎較佳）
- 匯出存檔：native 存檔對話框 vs web 瀏覽器下載——平台慣例
- 補光燈/切鏡頭/雙碼 latch/掃描線動畫：InvoiceCameraScanPage 共用 ✓
- PWA 專屬：SW 更新機制、landing 介紹頁——native 安裝包不適用
- main_web_app 的啟動里程碑回報（/spike-result）——web 除錯用


> **分支現況（2026-11-28）**：
> - `feature/ios-pwa`（主線）：0.6.0 切版＋全部已合併功能（docs 33a14a4）
> - `feat/scan-final`（**掃描收尾批，MR 待 PM**）：簽章＋T92/T92b＋窗期修正
>   ＋備註明細（部署 0.6.0-pwa.20261128g/h；i 待部署）
> - `feat/cleanup-dead-code`（批 A 無用代碼清掃，MR 待 PM）
> - 工作區另一工作流 WIP（budget/quick_entry 部分檔案）不触碰

## 進行中：掃描收尾批（feat/scan-final）

- [x] **T92 切換鏡頭統一**：後鏡頭 deviceId 精選（主鏡頭啟發式＋副鏡頭
  排除＋hiRes）＋切換後診斷顯示實際落點——修「切換後辨識不容易」
- [x] **T92 除錯簽章**：入單出口記錄「引擎×路徑×階段」＋診斷行持久顯示
  「上次成功：…」（PM 需求：知道掃成功是哪種方式）
- [x] **T92b iPhone 辨識速度**：窗期 3s→1s＋升級門檻等比例＋ROI 每 tick
  ＋ROI 放大 640/2×→960/3×（原值註解留存）＋簽章獨立一行
- [x] **T92c 窗期三修＋升級脫鉤**：窗期 1s→2s（1 秒窗 ROI 嘗試不足＝
  左碼逾時先入、明細短缺——PM 實測回報）＋升級門檻固定 0.5s（與窗期
  脫鉤）
- [x] **備註多行**：掃描備註 maxLines null＋聚焦多行/失焦單行（編輯交易
  ＋快速記帳）
- [x] **備註明細**：掃描備註＝發票號＋內容明細（一行一產品含數量金額）
- [ ] **掃描成功震動**（navigator.vibrate(100)——Android；iOS 不支援）
  進行中
- [ ] **Big5 品目還原**（7-11 品目亂碼——fixture IMG_2073 重現：
  zxing2 把 Big5 當 UTF-8 解→U+FFFD 不可逆）＝zxing2 `Result.rawBytes`
  （已確認存在）＋瀏覽器 TextDecoder('big5') 還原；工程含 rawBytes 從
  解碼點穿越累積窗管線
- [ ] **多明細碼（跨碼）確認**（EU-44525392 掃出 4/7 行——假設①第二張
  明細碼未等到（跨碼斷項）②Big5 亂碼丟行）——待 PM 放該張照片進
  test/fixtures/invoices/ 跑 fixture 報告確診

- [x] **CSV 匯入 RFC 4180**（匯出↔匯入筆數錯亂——多行備註引號欄位
  被物理行切割；round-trip 測試含多行/逗號/引號）
- [x] **掃描/解析層改 camara_QR 方案**（PM 2026-11-29 獨立專案實測成功）：
  全平台統一 mobile_scanner 即時相機掃描（web PWA/iPhone/Android 同頁）；
  解析改 InvoiceParser（編碼參數還原 Big5/Base64＋嚴格三碼一組）；
  備註**全平台同款**（發票號＋消費明細——iOS 分流移除）；
  **紙本發票功能整批移除**（模式/一維條碼/OCR 匯入）；
  舊自製管線退役（web_camera_scan/camera_stream/scan_policy/scan_box_mapper/
  tw_ein_parse/scan_platform/pending_scan_nav/InvoiceQrParser/InvoiceDetailCodec）；
  311 測試全綠
- [x] **made2 移除＋iOS 備註只放發票號**（PM 2026-11-28 裁決：繁中亂碼
  iOS web 層無法還原——Apple 偵測器不回位元組；Android ML Kit 正常＝
  平台分流）

## Roadmap（0.6.x——未排期，PM 決策）

## 下一批：zxing-wasm 整合（PM 2026-11-28：直接變成工作內容）

- [ ] **zxing-wasm 整合**（Web Worker 解碼＝主執行緒零卡頓——紅米
  5-10fps 的已知路徑）：
  1. Worker 封裝（ImageBitmap/ArrayBuffer 轉移傳輸＋解碼回呼）
  2. webCameraDecode* providers 接 wasm 路徑（zxing2 降為後備）
  3. 1D 條碼（Code 39 載具）順勢支援評估（zxing-c++ 支援 1D）
  4. 效能驗證（紅米 fps 實測——目標 5-10fps 不卡主執行緒）
- [ ] **1D 載具條碼（Code 39）支援決策**（PWA zxing2 僅 QR——需 WASM
  引擎；載具號碼對記帳的價值待 PM 判定）
- [ ] **Tesseract.js Android 紙本 OCR**（Android PWA 紙本＝現走手動
  fallback；Apple Vision 僅 iOS/macOS）
- [x] ~~財政部 API 雲端載具發票匯入~~（PM 2026-11-28：**先不做**——
  MrMYHuang/twei 為載具列表/對獎 app，模式可日後再參考）
- [ ] **批 B 重構**（web_camera_scan.dart 1197 行拆檔：scan_decode/
  scan_loop/scan_overlays）——暫緩待掃描收斂
- [ ] **demo 頁去留**（12 頁編入 PWA——PM 決策）
- [ ] **MR feat/scan-final 合併**（PM——合併後內容＝已上線版本）

- [x] **T90d/e/f 掃描體驗三修正**（PM 2026-11-26：①「辨識時慢時快」
  ②「確認清單沒按 OK 直接退出→變成連續掃描模式」③「紅米有提示掃到
  哪個 QR，iPhone 沒有」）：**T90d**＝自動進確認清單的條件從「prev 空」
  改「**有新增就觸發**」（按返回未存的項目保留，之後每掃一張都自動進
  確認清單——修單張模式退化）。**T90e**＝**入單即清累積窗**（已入單的
  碼留在 3 秒窗內會擋下一張：舊左碼先命中已入單清單→整 tick 跳過、
  要等過期＝掃完一張後下一張要等 2–3 秒的主因）。**T90f**＝新左碼＝
  新發票開始，清掉窗內孤兒右碼（parseOfficial 未驗證左右配對——
  跨發票混碼防護；右碼格式驗證待真實右碼樣本另案）。**③說明**＝提示
  （「偵測到右側明細碼」）只在「只掃到右碼」的部分狀態出現；iPhone
  原生引擎＋10fps tick 一幀就抓到雙碼→即時入單，部分狀態幾乎不存在
  ＝不需要提示（iPhone 的逐碼視覺回饋＝teal 偵測框）。✓295 全綠＋
  analyze 0✓E2E 全流程。

- [x] **T90 自適應掃描頻率＋iPhone 返回快速恢復＋QR 取景引導**（PM
  2026-11-26：①「辨識速度每秒 5–10 幀？」②「退回後鏡頭要多等一秒」）：
  **a. 頻率**＝掃描迴圈自排程——tick ≤80ms → 100ms（**10 fps**，原生
  偵測路徑）/≤120ms → 200ms（5 fps）/後備深掃 → 1000ms（紅米主執行緒
  保護；要再快＝Web Worker/zxing-wasm 另案）/暫停中 400ms。**b. iPhone
  返回**＝串流重用（活串流直接綁新元素＝零黑屏瞬換；死串流才重取）。
  **c. 取景引導**＝電子發票無偵測框時顯示「把左右 QR 條碼放進框內」。
  **補測試**＝ios-pwa 缺 T89 RGBA 直入單元測試（pick 未含）→ 已補。
  **PM 動作補記**：cherry-pick T89 至 ios-pwa（f5577c0＋08cb05e）＋
  標籤 優化辨識速度/鏡頭功能完整/鏡頭辨識完成－需要小調整＋自行部署
  gh-pages＝**20261125q**（部署戳非 tag）。✓295 全綠＋analyze 0。

- [x] **T89c iPhone 返回後預覽又變小**（PM 2026-11-25 實測 20261125r：
  「紅米鏡頭大小＋辨識速度都正常✓；iPhone 掃一張後鏡頭又變小、沒有
  貼滿」＝epoch 重建（同元素重掛）在 Android/桌面有效、**WebKit 不買帳**
  ——重掛的 video/slot 殘留轉場/尺寸狀態）→ 新介面
  `restartPreviewFresh()`：**僅 iOS** 走完全重建（停舊串流＋新 video
  元素含 CSS＋新串流＋新 viewType slot＝「第一次啟動行為」——整頁重載
  同款可靠路徑；`_isIOS`＝userAgent）；Android/桌面維持 epoch＋resume
  輕量路徑不動（已正常）。✓294 全綠＋analyze 0✓E2E＋尺寸實測✓部署
  **20261125s**。

- [x] **T89b 真機回饋修正**（PM 2026-11-25 實測 20261125q：「速度有上升
  ✓，但辨識又變差＋辨識完回來鏡頭消失、要切換鏡頭才會顯示」）：
  ①**鏡頭消失**＝platform view 重建後行動版瀏覽器重掛 video **中斷播放
  管線**（桌面無此現象＝E2E 沒抓到）→ 新介面 `resumePreview()`：重綁
  串流（null→回）＋補 play——與切換鏡頭同原理但**不重新談判相機**；
  `_openReview` 返回時於 epoch 重建後呼叫。②**辨識變差**＝T89 的 700ms
  預算在紅米 dart2js 上**把核心 3 區（整張＋切半）都砍了**（單區可達
  數百 ms）＝右碼丟失 → 核心 3 區**不受預算限制**（辨識底線），預算只管
  深度升級區並放寬 900ms。✓294 全綠＋analyze 0✓E2E＋尺寸實測✓部署
  **20261125r**。

- [x] **T89 返回掃描頁預覽變小＋紅米卡頓**（PM 2026-11-25：①「掃第一張
  →確認清單→返回掃描頁→鏡頭變小、跟原本不一致；切換鏡頭時先原本
  大小、突然放大到貼滿」②「辨識幀率能變快嗎？紅米很卡」）：
  **①尺寸**＝E2E 實測（桌面返回後 videoRect 1280×600 cover 全正常）
  →**行動版瀏覽器特有**：確認清單蓋住掃描頁時 platform view slot 被卸
  載，返回後未重新佈局。修復＝`_openReview` 返回時 `_previewEpoch++`
  （HtmlElementView 依 key 重建→註冊工廠重新掛 video→slot 重新量測）
  ＋`_assertPreviewCss` 冪等重斷言（_openOn／switchCamera／看門狗每秒）
  ＝任何路徑掉樣式 1 秒內自癒。**②卡頓根因**＝每 tick 同步
  `toDataURL`（1920 幀 JPEG 編碼 100–300ms）＋`img.decodeImage` ×2
  ＋最多 7 區×3 變體 zxing（沒對準的 tick 最重＝紅米主執行緒卡 0.5–1.5s）。
  修復＝a.**RGBA 直入**（`captureAnalysisFrame` getImageData→
  `draftFromCameraFrameRgba`——完全跳過 JPEG 編解碼鏈；canvas 重用）
  b.**原生偵測命中即跳過後備**（T86 併聯→條件式；iPhone/新 Android 每
  tick 只剩原生偵測＝零卡頓；紅米偵測器死仍走 RGBA 後備）
  c.**時間預算 700ms**（預算只「提早帶成果收工」不丟已解文字——初版
  400ms 丟成果＋dart2js 單區數百 ms＝全部白掃，已修正）
  d.**照片只在入單時擷一次**（舊版每 tick 擷＋同步編碼）
  e.tick **1200→1000ms**（成本降→辨識間隔同步變快）。
  教訓：初版 E2E 未命中＝**伺服器根目錄切換後 e2e_full BASE 未同步**
  （測到的是目錄列表）＋stage① 提前解析＝右碼永遠讀不到（測試抓到）。
  ✓294 全綠＋analyze 0✓E2E 全流程（RGBA 路徑）＋尺寸實測 M1–M5 全過
  ✓部署 **20261125q**。

- [x] **T87 預覽貼邊＋解析度上限**（PM 2026-11-25「鏡頭畫面變小；第二次
  掃描又更小；要左右貼邊」）：**根因**＝video 元素無 CSS——以**原生
  解析度**渲染（1920×1080 在預覽槽＝放大裁切；且每次重取相機談判解析度
  不同——ideal 允許更高（4K）→每次進頁觀感跳動）。**修復**：①video CSS
  固定 100%×100%＋object-fit:cover（相機 App 標準填滿、置中裁切——
  解析度變動不再影響觀感；解碼吃全幀不受顯示裁切影響）②約束加
  **max 1920×1080**（三路徑：初次/facingMode、deviceId 精選、切換——
  防 4K 截幀拖慢 tick＋穩定談判）。E2E 量測 videoRect＝slotRect（貼邊）。

- [x] **T88 掃描偵測框**（PM 2026-11-25「掃到條碼要有框」）：原生
  BarcodeDetector 的 **boundingBox**（video 像素座標）接入——
  DetectedCode（camera_stream 介面＋native/stub）→ 頁面 Stack 疊
  CustomPaint（_CodeBoxesPainter：object-fit:cover 映射後畫 teal 圓角
  框＋淡填充，左右雙 QR 各一框；無偵測＝清空）。**註**：zxing2 後備
  路徑無框（image_qr_scan 未回座標——未來增強）；前鏡頭鏡像未映射
  （掃描主流＝後鏡頭）。

- [x] **T86 紅米辨識修復＋雙引擎＋tick 死鎖防護＋照片按鈕**（PM 2026-11-25
  三線索：①紅米 Note 11 Pro 5G 辨識不到（iPhone 17 Pro 可）②「切換鏡頭
  再切回來就突然變得容易辨識」③「第一張掃到之後其他張就順＋感覺有
  功能卡住」——**根因**：`_acquireRearCamera` 的 deviceId 精選重取
  **丟失 hiRes 約束**（只給 deviceId＝Android Chrome 開 640×480 預設檔，
  QR 模組過小；多後鏡頭機型必觸發）——switchCamera 路徑走
  _tryGetUserMedia（有 hiRes）→ 切換來回後解析度升級＝PM 觀察的「變好」。
  **修復**：a. 精選重取帶回 width/height ideal 1920×1080
  b. **雙引擎併聯**——原生 BarcodeDetector 沒中→同 tick zxing2 擷幀
  （Android Chrome 偵測器存在但底層不作用時不再卡死；每 tick 截圖＝
  照片附件來源；診斷行加「引擎 原生/後備」）
  c. **tick 死鎖防護**——_tryDecode 包 try/finally（原寫法擷幀/解碼擲
  例外＝_decoding 永遠 true＝掃描迴圈死鎖＝「功能卡住」）＋captureFrame
  readyState 檢查＋解碼器例外防護
  d. **確認清單照片**（PM：有變形＋不用直接顯示）——預設隱藏＋
  「顯示照片」按鈕（逐張重設）；顯示時一般照片 BoxFit.contain
  （原 fill 把 16:9 幀塞 4:3 框＝拉扁）；OCR 框項目保留 fill（T21 對位）
  ✓291 全綠＋analyze 0✓本機＋線上 E2E（照片按鈕截圖）✓部署
  **0.5.1-pwa.20261125o** → 待 PM 真機驗收（紅米重開 PWA 待 SW 換版，
  版本戳 20261125o；診斷行解析度應為 1280×720 以上）

- [x] **T85 掃描架構回歸 pwa-0.5.2＋TwEin 疊加**（PM 2026-11-25 指示
  「回到 pwa-0.5.2 重新處理」——T84 修復版（html5-qrcode）實機仍三問題：
  ①半透明方框遮罩＋video 溢出遮住選單按鈕 ②辨識良率沒變好 ③中央
  掃描窗是一維條碼式框選，不是電子發票用。**定調**：遮罩/掃描窗/video
  溢出皆 html5-qrcode 內建行為（無法關）——整組退役；真正有價值的是
  TwEin 官方解析（與引擎無關）→ 疊回 pwa-0.5.2 架構）：
  - **回歸**：web_camera_scan＋測試 checkout pwa-0.5.2（PM 驗證版——
    無遮罩/無掃描窗/無距離提示/全畫面偵測）；camera_stream* 保留
    （＝pwa-0.5.2＋T82 zoom 介面，1920×1080 約束 pwa-0.5.2 已內建）
  - **TwEin 保留**：新 `tw_ein_parse.dart`（web/stub 條件匯出；解析層與
    引擎解耦）——累積窗文字 → safeParseInvoiceQr（右碼可缺＝省略參數）
    → 草稿；後備＝既有 ImageQrScanner.draftFromQrTexts
  - **退役**：html5qrcode_scanner*.dart＋web/scan/html5-qrcode.min.js
    ＋index.html script（tw-einvoice.js 留）
  **驗證**：291 全綠＋analyze 0＋本機 E2E（假相機 PM 真發票 IMG_2073）：
  video 在 flutter-view 1280×720、**無 qr-shaded-region**、TwEin success
  （發票號/日期/金額 21）→ 自動進確認清單 ✓；空白鏡頭截圖：模式切換/
  底部按鈕全可見＝**遮擋根除**。✓部署 **0.5.1-pwa.20261125n**（14:26
  CDN ✓）＋線上 E2E 同測通過 → 待 PM 真機驗收（版本戳 20261125n）
  → MR feat/pwa-scan-ui-fix → feature/ios-pwa

- [x] **T84 PWA 掃描頁修復**（被 T85 取代——三重根因修復證明了
  html5-qrcode 整合層能動，但其內建遮罩/掃描窗/video 溢出不符合
  發票掃描 UX，最終由 T85 回歸 pwa-0.5.2 架構；經驗留存：JS 互操作
  全域必須顯式名、callMethodVarArgs、platform view 掛 Flutter 樹內）

- [x] **T80 繳款顯示標籤**：repayment 不建真分類（轉移語意——掛
  expense/income 會污染分類統計/選擇器/預算）→ **顯示層固定標籤
  「信用卡繳款」**（明細手機標題／桌面分類欄／總覽最近交易——
  原「未分類」/「交易」；圖示圓 💳），資料保持 categoryId=null。
  ✓290 全綠＋analyze 0✓部署 0.5.1-pwa.20261124j（CDN ✓）

- [x] **T81 還款/轉帳流向顯示**：明細列副標加「→ 目標帳戶」
  （「現金 → 示例卡 · 已繳」——雙端流向一目了然；統計口徑不變
  ——還款不計收支的會計語意已向 PM 說明並同意）✓290 全綠
  ✓部署 0.5.1-pwa.20261124k（CDN ✓）

- [x] **T81-② 標籤覆蓋補完**：PM 回報①最近刪除顯示「未分類」
  ②總覽顯示「交易」。②根因＝**T80 總覽用了字串比較（Tx entity 是
  enum）恆 false——T59 同款陷阱**（明細頁 TxRow 字串 ✓ 所以正常）。
  修復＝enum 比較＋最近刪除頁固定標籤＋💳＋回歸 widget 測試。
  ✓291 全綠＋analyze 0✓部署 0.5.1-pwa.20261124l（CDN ✓）。

- **未來項（PM 2026-11-24 暫緩）**：**轉帳手續費**——快記轉帳加
  手續費欄，儲存時自動產生一筆手續費支出（推薦挂系統分類「轉帳
  手續費」，計入支出統計；零 schema 變更）。設計已評估，PM 決定
  先不做——需要時直接接手。

- [x] **T82-② PWA zoom 補償**：PM 回報自動變焦只有 MAC APP 有、
  PWA 沒有——T82 首輪只做 native 路徑。補齊＝CameraStreamController
  介面加 zoomSupported/setZoom（capabilities.zoom 動態探測——iOS
  Safari 常見不支援→只顯示距離引導）＋web_camera_scan 無偵測
  4 輪（≈4.8s）升檔 1.5×→2×→2.5×＋常駐引導。✓291 全綠＋
  analyze 0✓部署 0.5.1-pwa.20261124n（CDN ✓）。

## 已完成（PM 2026-11-25：T89 返回變小修復＋紅米卡頓——待 PM 真機驗證）

- [x] **T89 返回掃描頁預覽變小＋紅米卡頓**（詳見本檔頂部區塊）：
  尺寸＝返回掃描頁強制重建 platform view＋CSS 每秒重斷言；
  卡頓＝RGBA 直入解碼（跳過 JPEG 編解碼鏈）＋原生命中即免後備＋
  700ms 時間預算＋照片改入單時擷＋tick 1000ms。

- [ ] **PM 真機驗證**（重開 PWA 待 SW 換版——版本戳 **20261125s**）：
  ①**iPhone**：掃一張→確認清單→返回：預覽**貼滿＋有畫面**（重新取相機
  約 1–2 秒屬正常）②**紅米**：維持現狀（尺寸＋速度＋辨識都正常）

- [x] **T85 掃描架構回歸 pwa-0.5.2＋TwEin 疊加**（詳見本檔頂部區塊）：
  分支 `feat/pwa-scan-ui-fix`（待 MR→ios-pwa）✓291 全綠＋analyze 0✓
  部署 **0.5.1-pwa.20261125n**（14:26 CDN ✓）✓本機＋線上 E2E：
  解碼→TwEin success→草稿→確認清單（金額 21／日期 10/17／發票號
  SR30393603）＋空白鏡頭截圖無遮擋 ✓

- [ ] **PM 真機驗證**（重開 PWA 待 SW 換版——版本戳 **20261125n**；
  驗收：①掃描頁無遮擋——選單/按鈕全可點 ②掃真發票良率 ③無掃描窗
  框選（全畫面偵測）④可正常退出掃描頁）

- [x] **T83 掃描技術替換**（PM 2026-11-24 指示；回退保險＝tag `pwa-0.5.2`）：
  - html5-qrcode (UMD) 相機掃描＋tw-einvoice-qr (IIFE) 官方規格解析
  - 移除 platform view 改直接建立 div，registerReaderView 直接掛載 DOM
  - TwEin 解析（左碼/右碼/Code39/77碼/品目/Base64/境外/對獎）＋既有解析器後備
  - 保留確認清單/節流/去重/補光/診斷/手動開一筆
  - 292 測試全綠＋analyze 0✓部署 `0.5.1-pwa.20261125k`（CDN ✓）
  - headless 驗證：JS globals（Html5Qrcode function＋TwEin 14 API）零錯誤
  - 回退保險：`pwa-0.5.2`（舊技術）＋`pwa-0.5.3-techno`（新技術基準）

- [ ] **PM 真機驗證**（iOS PWA 掃真發票——左右碼＋Code39）
  - 有問題即回退 `pwa-0.5.2`（一鍵回退）

## 進行中（PM 2026-11-24：T83 PWA 掃描技術替換——html5-qrcode＋tw-einvoice-qr）

- [ ] **T83 掃描技術替換**（PM 指示；回退保險＝tag `pwa-0.5.2`）：
  - [x] ①套件調研＋資源放置：web/scan/html5-qrcode.min.js（UMD 2.3.8）
    ＋tw-einvoice.js（esbuild IIFE→window.TwEin，11.9KB——parseBarcode
    驗證 ✓）
  - [x] ②web/index.html 引入兩個 script
  - [x] ③Dart 互操作層：html5qrcode_scanner.dart（條件匯出——stub
    保 native 編譯；web 實作＝Html5Qrcode start/stop/torch＋TwEin
    解析 dartify→純 Dart 結構）
  - [x] ④web_camera_scan 改造：掃描區換 reader div（platform view）、
    onSuccess 驅動（移除 _loop/_tryDecode 舊迴圈）、累積窗重用＋
    TwEin parseInvoiceQr→TransactionDraft 轉換、保留確認清單/節流/
    去重/補光/診斷行/手動開一筆
  - [x] ⑤測試：analyze＋292 全綠＋互操作測試（fake scanner 5 情境）
  - [x] ⑥headless 冒煙：JS globals（html5qrcode function／TwEin object
    14 API）✓零 JS 錯誤✓（serve 目錄修正後——base-href 前綴陷阱）
  - [x] ⑦部署 0.5.1-pwa.20261125a（CDN 驗證＋scan/ 資源 200 ✓）＋
    兩線同步＋tag pwa-0.5.3-techno（新技術基準）
  - [ ] ⑧**PM 真機驗證**（iOS PWA 掃真發票——左右碼＋Code39；
    出問題回退 pwa-0.5.2）
  - **設計決策**：不建真分類沿用；解析走 TwEin（官方規格 v1.9 完整
    實作——左右雙碼/品目/Base64/境外/對獎）；出問題回退 pwa-0.5.2

## 進行中（PM 2026-11-24：掃描發票覆盤——對焦/辨識優化）

- [x] **T82 掃描覆盤優化**：覆盤結論——①發票 QR＝高密度 V13
  （77×77 模組）→ 需拉近但撞 MOFO 物理對焦極限（機型差異 6~15cm）
  ②autoZoom=true **僅 Android**（上游限制——iOS 無變焦補償）
  ③QR＋Code39＋Code128 同開→MLKit 每幀負載↑（單一 QR 快的對照）。
  **優化**：Dart 層跨平台 zoom 補償（無偵測 5s→1.5×→2×→2.5×＋
  常駐引導「拉遠 15~20cm」——繞過 MOFO 的數位微距）＋autoZoom=false
  （統一 Dart 層控——重用既有正規化 zoom 狀態，與手動 1×/2×/3× 按鈕
  同步）＋web 診斷行距離提示。✓291 全綠＋analyze 0✓部署 20261124m。
  **待 PM 真機驗證**（其他手機：靠太近 → 5 秒後自動變焦＋引導）。

## 進行中（PM 2026-11-24：平帳修復＋帶入收窄＋輸入提示）

- [x] **T79 信用卡平帳修復**：PM 回報繳款後總覽帳戶沒有平帳。
  根因＝總覽帳戶列**信用卡行誤用 assetBalance**（repayment 信用卡
  端屬負債面不計——公式註解明載）→ 繳款後恆顯示 −消費額。修復＝
  信用卡列改「應付 N」（creditUnpaidTotal，與明細頁一致；還款即
  扣減）✓1 widget 測試（應付 500→0＋現金 5,000→4,500）✓部署
  0.5.1-pwa.20261124i（CDN ✓）
- [x] **T78-① 帶入範圍收窄**：選分類帶入**僅金額/商家**——
  帳戶不動（PM 指正）。✓selectCategoryById 移除記憶帳戶帶入
  ✓回歸測試（記憶 accountId 路徑不再覆蓋）
- [ ] **T78-② 商家/備註輸入提示**：輸入文字時即時提示歷史內容
  （可點選填入、可繼續打字）——實作中。

## 進行中（PM 2026-11-24：快記直接繳卡費）

- [x] **T77 快記繳卡費**：快速記帳即可繳卡費（免進信用卡頁）。
  ①快記第四模式「繳卡費」（僅有信用卡帳戶時顯示）②金額預設
  帶入「未繳合計」（creditUnpaidTotal，可改）③儲存走
  RepayStatementUseCase（有未繳清帳單→帳單累加＋繳清取消 N-5；無→
  純 repayment 交易）✓execute 加 fromAccountId（使用者選擇優先）
  ✓repayment 不計收支統計✓3 controller 測試＋288 全綠＋analyze 0
  ✓部署 0.5.1-pwa.20261124h（CDN ✓）

## 進行中（PM 2026-11-24：預算摘要金額語意修正）

- [x] **T76 預算摘要金額語意修正**：**PM 指正——金額是台幣，
  不用除 100**。本專案 amountMinor 單位＝台幣元（TWD zero-
  decimal，非「分」）。T74 的 `~/ 100` 顯示縮小 100 倍（8,000 元
  顯示 80）＝「數字不是完整的數字」根因。✓移除 ~/ 100 直接
  format ✓修正 T74/T71 測試的 ×100 錯誤語意 ✓285 全綠＋
  analyze 0✓部署 0.5.1-pwa.20261124g（CDN ✓）。
  **教訓**：金額單位語意先查 BDD 資料流（f05 `_amount`=直接
  parse），勿以「minor=分」慣例假設。

## 進行中（PM 2026-11-24：PWA 更新看不到——SW 自動重載）

- [ ] **T75 SW 自動重載**：iOS PWA standalone 開啟＝先吃舊快取，
  SW 背景更新（skipWaiting）後頁面仍跑舊 JS（無 controllerchange
  → reload）→ PM 要殺掉重開才看到。index.html 加 controllerchange
  → location.reload()：新 SW 接管即自動重載，免手動重整。

## 進行中（PM 2026-11-24：總覽預算摘要對照雛型）

- [x] **T74 總覽預算摘要修正**（對照 specs/plan/ui/01-dashboard.html）：
  原本只有光禿進度條 → 雛型樣式＝名稱（粗體）＋「7,000 / 8,000
  （87.5%）」＋8px 進度條＋⚠ 門檻警示行（≥80% 琥珀、超支紅換文案、
  <80% 無行）；色階 AC-05；百分比一位小數。BudgetProgressBar 維持
  純進度條（budget_page 自帶名稱列）。2 widget 測試＋285 全綠＋
  analyze 0。部署 0.5.1-pwa.20261124e（CDN ✓）。
  ⚠流程註記：T74 commit 誤在 ios-pwa 直線提交（漏開分支），
  內容已同步 pwa-accumulate；下輪恢復「新分支→合併」流程。

## 進行中（PM 2026-11-24：快記連續記帳保留日期）

- [x] **T73 快記日期保留**：「繼續」不再重設時間為現在——
  維持最後設定日期（補記場景）；重新進入快記（首頁＋）＝當日
  （autoDispose 重建即 preset.time）。同步驗收文件 S1.7。

## 進行中（PM 2026-11-24：快記切分類保留已輸入金額）

- [x] **T72 快記帶入守衛**：選分類帶入上次資料（金額/帳戶/商家）
  現會覆蓋已輸入金額——金額非 0 時**不帶入**；金額 0/空照舊。

## 進行中（PM 2026-11-24：預算主分類加總）

- [x] **T71 預算主分類加總**：PM 需求——預算可選主分類，
  已花費＝該主分類＋其全部子分類加總（早餐100＋午餐200 →
  「餐飲食品」顯示 300）。✓evaluator 主分類 self+children 集合比對
  （子分類預算維持精確；pending 照舊）✓選擇器 pickMainLabel 參數
  （預算＝「整個主分類（含子類別）」）✓清單列標示「（含子類）」
  ✓5 新測試＋279 全綠＋analyze 0✓部署 0.5.1-pwa.20261124b（CDN ✓）

## 進行中（PM 2026-11-23：iOS PWA 選檔修正）

- [x] **T70 iOS PWA 選檔修正**：PM 實測——資料管理「從檔案還原」
  筆電/桌機正常、iPhone 找不到檔案。根因＝file_selector 的
  openFile() 依賴 File System Access API（iOS Safari 僅支援
  image/video）。修復＝web 分流 `<input type="file">`（條件匯出
  web_file_picker*，cancel 事件監聽）；還原 .db/.json＋CSV 匯入
  兩處接線；274 全綠＋analyze 0；部署 0.5.1-pwa.20261123a
  （CDN 驗證 ✓）；iPhone 檔案來源＝檔案 App/iCloud/AirDrop。

## 進行中（PM 2026-11-23：品牌定稿——ICON 換裝＋首頁左上 LOGO）

- [x] **T69 ICON/LOGO 定稿換裝**：icon 來源改 `jpg/icon01.png`
  （滿版無圓角——系統自套圓角，避免雙層圓角）；logo.png → 首頁
  左上角 LOGO。✓flutter_launcher_icons 重產全平台（iOS 壓平/macOS/
  Windows/Android adaptive/web favicon+maskable）✓側欄 📒→定稿圖示
  ＋白字（Expanded 防 Ahem 溢出；desktop_shell_test 斷言同步更新）
  ✓logo.png 白底直式不硬塞 AppBar（PM 同意）✓274 全綠＋analyze 0
  ✓5aeda75→merge ios-pwa＋macOS 重建 PM 目視

## 進行中（PM 2026-11-23：相機修復完成——MR 回流＋發佈 0.5.1）

- [x] **T67 相機修復 MR 回流**：pwa-accumulate（T61-T66 相機修復）
  → merge 回 feature/ios-pwa ✓（web_camera_scan＋camera_stream 系列取凍結線
  測試版；補完 5 檔衝突解決——c82b344；274 全綠＋analyze 0）
  ✓**pwaCmara.md** 處理全記錄文件（根因三層＋解法演進＋教訓）
- [x] **T68 發佈 0.5.1**：pubspec 0.5.1+1＋CHANGELOG＋全測試 →
  ✓merge main（894c56d）＋**tag v0.5.1 已推**（CI 發佈）＋macOS 重建 ✓
  ✓PWA 標章 0.5.1 部署（CDN 驗證）✓CHANGELOG 0.5.1 區段
  ✓pwaCmara.md 處理全記錄

## 🔴 進行中（PM 2026-11-23：PWA 相機黑畫面復發——T57 回歸）

- [x] **T61 黑畫面回退（立即）**：✓相機 5 檔回退至 59591ee（凍結線＋補光版）；
  設定頁/預算/總覽修改保留 ✓部署 20261124s（CDN 驗證）✓pwa-accumulate 已 commit
- [x] **T62 生命週期釋放（PM 2026-11-23 研究方案）**：
  ✓hidden → 立刻停軌＋清 srcObject（釋放相機硬體鎖，不留殘屍）
  ✓visible → 延遲 300ms（等硬體釋放）→ 重取串流（失敗靜默，看門狗後備）
  ✓video autoplay/playsinline/muted 屬性已有
  ✓**PM 驗證：背景/前景恢復正常**（T62 生效）
- [x] **T63 重進掃描黑畫面（PM 2026-11-23：第一次正常、重進仍黑）**：
  根因＝iOS 停軌後相機管線未完全重置，重取得黑串流。
  ✓_openOn 重構：取得後**背景驗證幀流動**（採樣亮度），黑 → 停軌＋
  清掛載＋**遞增延遲（400/800/1200ms）重取**（最多 4 輪）
  ✓_openGen 世代計數（重進/切鏡頭/看門狗重取→舊迴圈自動失效）
  ✓部署 20261124t——**PM 驗證：仍黑（session 內只有第一次啟動有畫面，
  之後全黑，強制關閉 PWA 才恢復；APP 原生相機從無此問題）**
- [x] **T64 全程保活根治（PM 2026-11-23）**：session 內停「已啟動」相機
  ＝管線毒化，之後所有 getUserMedia 皆黑。唯一可行策略＝**串流＋元素
  全程保活**（T41 失敗根因＝重建新元素）：
  ✓_sharedVideo session 唯一元素＋單次 viewFactory 註冊
  ✓_keepAliveStream 活著 → 重接同一元素（不自願停軌）；死軌（首次/
  系統回收）→ 全新取得
  ✓dispose 只分離引用（不停軌不清 srcObject）
  ✓保留 T62 visibility（背景＝系統回收路徑，PM 已驗證）＋T63 幀驗證
  ✓代價：離開掃描頁後相機燈持續亮
  ✓部署 20261124u——**PM 驗證：重進有畫面 ✓，但①離開掃描頁相機燈
  仍亮（不對）②手動關閉後無法再開**
- [x] **T65 離開即關燈＋重進整頁重載（最終策略，PM 2026-11-23）**：
  ✓dispose 停軌清掛載（**離開即關燈**）＋sessionStorage 標記
  ✓start 偵測標記 → **整頁重載**（乾淨 context＝第一次啟動行為——
  PM 已驗證可靠）→ pending 旗標
  ✓AppRoot 重載後自動導回掃描頁（kIsWeb＋已引導＋未鎖定；
  pending_scan_nav.dart 條件匯出隔離——native 測試不受影響）
  ✓verify-heal 4 輪失敗 → 重載後備（上限 2 次防迴圈；成功清計數）
  ✓部署 20261124v（CDN 驗證）＋pwa-accumulate 已 commit
  部署 20261124v——**PM 驗證：第二次進掃描「相機啟動失敗：
  NoSuchMethodError 'dz'」**
- [x] **T66 NoSuchMethodError 根因（headless Chrome 重現）**：
  **`?? const []` 型別降級 bug**（T62 引入）——空字面量無上下文推斷
  List<dynamic>，與 List<MediaStreamTrack> 的 LUB 降級迴圈變數為
  dynamic → interop `.stop()` 變動態派發 `stop$0`（minified 'dz'）→
  raw JS 軌道物件缺 Dart selector → 炸。首次進入串流 null＝空列表
  僥倖不炸；串流活著（離開掃描頁再進）必炸。
  ✓修復：5 處改 `_videoTracks()`（null 檢查＋型別正確 List）
  ✓headless Chrome（profile build＋fake camera）重現→修復驗證
  ✓**自動導航 Navigator 修復**：AppRoot context 在 MaterialApp 之上
  → Navigator.of null check 炸 → 移至 MainShellPage（下層）✓
  ✓headless 二驗：兩次進入**零錯誤**＋假相機畫面正常渲染＋幀流動
  ✓260 測試全綠＋analyze 0

## 🔴 進行中（PM 2026-11-23：總覽最近交易支出/收入正負反了）

- [x] **T59 總覽最近交易正負號修正**：
  ①✓找到 bug：_RecentTxRow 以 tx.kind == "expense" 比較，但 txEntity 映射後 tx.kind 是 TxKind enum → 永遠 false → 全部顯示 +
  ②✓修正為 tx.kind == TxKind.expense（支出 −、收入 ＋）
  ③✓測試（274 全綠＋analyze 0）
  ④✓**APP 正確**（macOS 重建驗證）、**PWA 修正並部署**（0.5.0-pwa.20261124j，等 CDN 同步）
  ⑤✓新分支 fix/overview-recent-transactions-sign 已推，待 MR 到 feature/ios-pwa
  ⚠️ 新工作流程的首個範例：新分支＋MR 到 ios-pwa，不直接合併 main

- [x] **T60 設定頁區塊順序調整 + 說明文字 + 主題三狀態按鈕**：
  ①✓區塊順序：外觀 → 資料 → 安全 → 同步（原：同步 → 資料 → 安全 → 外觀）
  ②✓資料管理副標題更新
  ③✓主題模式改為單一三狀態循環按鈕（系統→淺色→深色→系統）
  ④✓測試 274 全綠＋analyze 0
  ⑤✓**PWA 部署 0.5.0-pwa.20261124m** + **macOS 重建啟動**

## 📋 工作流程修正（PM 2026-11-23 指示）

- [x] **W1 工作流程規則（PM 2026-11-23 指示）**：每項修改/功能都建立**新分支**，完成後一次 MR 到 `feature/ios-pwa`
  ❌ 錯誤做法：直接在 feature/ios-pwa/main 修改＋推送（已發生 T21/T23/T57/T58/0.5.0 發版）
  ✅ 正確做法：`git checkout -b feat/xxx` → 修改＋commit → `git push origin feat/xxx` → **MR 到 `feature/ios-pwa`**
  ⚠️ 等全部工作完成並經 PM 確認後，再統一 MR `feature/ios-pwa` → `main`
  ⚠️ 現狀：feature/ios-pwa 已累積多筆 commit（T21 OCR 框、T23-diag、查詢面板同步、
  0.5.0 版本 bump、T57 PWA 回退、T58 補光開關）——這些已在遠端，不再回滾，
  僅作為歷史參考；未來工作一律新分支

## 進行中（PM 2026-11-24：PWA 補光開關——原推原生APP，現改 PWA）

- [x] **T58-PWA PWA 掃描頁補光（手電筒）開關**：
  web_camera_scan.dart（getUserMedia + MediaStreamTrack.applyConstraints torch）
  ②✓介面加 torch 能力＋開關按鈕（Key webcam-torch-toggle；右上角與切換鏡頭並排）
  ③✓測試（260 全綠＋analyze 0）
  ④✓已部署 0.5.0-pwa.20261124i（gh-pages，CDN 已同步；PM 確認補光正確）
  ⚠️ PWA 鏡頭碼凍結線，但 PM 明示指示在 PWA 加補光開關，故可動

## 進行中（PM 2026-11-24：手機版補光開關）

- [x] **T58 手機 APP 掃描頁補光（手電筒）開關**：
  ①✓探查 native 掃描頁（mobile_scanner 7.5 toggleTorch/TorchState）
  ②✓介面加 torch 能力＋開關按鈕（Key scan-torch-toggle；iOS/Android 行動 APP；macOS 桌機不顯示）
  ③✓測試（274 全綠＋analyze 0）
  ④✓PM 確認補光正確（iOS/Android 手電筒開關）
  ⚠️ 僅行動 APP 線——**PWA 凍結線不動**（web 端 torch 支援度
  不一，且鏡頭碼凍結中）

## 🔴 進行中（PM 2026-11-24 回報：0.5.0 相機黑畫面復發）

- [x] **T57-PWA 回退（最優先）**：gh-pages 從 main（0.5.0，含鏡頭
  實驗碼）回退到 pwa-accumulate 穩定線（20261124g 最後確認可用）
  → 重部署新標章 20261124h
- [x] **T57-diag 黑畫面根因定位**：diff 完成。**肇因候選（web 線獨有）**：
  ①`_keepAliveStream`（T41——dispose 不停軌＋重進重用；Safari 對
  「新 video 元素接舊串流」可能不渲染＝燈亮黑畫面）②`_openOn` 新增
  absolute/object-fit:contain 樣式（首進差異點）。兩者皆鏡頭實驗碼，
  pwa-accumulate 凍結線刻意排除＝可用版。修法待 T45 headless 驗證
- [x] **T57-macOS 確認**：pub-cache Swift patch（1080p preset）
  是否仍存在＋macOS 相機驗證
- [x] **教訓記錄**：0.5.0 發版時誤把 main 全碼部署 PWA——
  PWA 部署線必須永遠走 pwa-accumulate（凍結線），除非黑畫面根治

## 🔧 進行中（2026-11-26：計算機鍵盤「聚焦滑入／失焦滑出」全面改造）

> PM 指示：金額欄**聚焦 → 小算盤由下滑入；失焦 → 向下滑出**，所有用到小算盤的畫面統一。
> 做法：`amount_keypad.dart` 新增共用容器 `FocusSlideKeypad`
> （ClipRect＋AnimatedAlign heightFactor 0↔1——滑出時高度同步收合）。

- [x] **共用元件** `FocusSlideKeypad`（amount_keypad.dart）
- [x] **編輯交易** `tx_edit_sheet.dart`：金額欄改唯讀＋FocusNode（原系統數字鍵盤→
      聚焦滑入 AmountKeypad、OK＝儲存）；商家／備註聚焦→「完成」列；
      拆分模式維持系統鍵盤（切換時 unfocus）
- [x] **快記面板** `quick_entry_page.dart`：金額欄聚焦才滑入（原常駐）；
      「繼續記下一筆」自動重新聚焦金額欄
- [x] **掃描確認清單** `review_page.dart`：同款改造（OK 後焦點留金額欄→
      下一張鍵盤保持滑入）
- [x] **桌面快記面板** `main_shell_page.dart` `_DesktopQuickPanel`：同款改造；
      實體鍵盤輸入同步 `_expr` 顯示
- [x] **Demo 頁不改**（`quick_entry_calc_demo_page.dart`：元件展示用途，鍵盤即主角——
      PM 可 override）
- [x] `dart format` 全批＋`flutter analyze lib` **No issues found**
- [x] 測試盤點（subagent）→ 5 個測試檔修復（review_page_defaults／desktop_shell／
      quick_entry_ui／budget_form／f02·f03 綁定＋feature 語意）→
      `flutter test test/` **298 全綠**（含 3 個新雙態測試）
- [x] **OK／＝ 雙態按鈕**（PM 2026-11-26 最終版）：版面不變——運算式含運算子→
      顯示「＝」（按＝求值收合 50×2→100，key `keypad-equals`）；純數字→顯示
      「OK」（存檔，key `quick-entry-save` 契約不變）
- [x] **PM 實測回饋修正（20261126b）**：①「點每個數字就收合」＝web 環境點聚焦
      欄位外觸發 `onTapOutside` 失焦——`FocusSlideKeypad` 包 **TextFieldTapRegion**
      （鍵盤點擊不算外部）②「還沒按＝就算結果」＝**即時求值顯示退役**（與 ＝ 鍵
      語意衝突）——金額欄回歸顯示原始運算式、按 ＝ 才收合為結果
      ③**小算盤常駐**：快記／確認清單／桌面面板／預算四頁不再隨失焦收合
      （PM 指示「編輯交易以外不要離開聚焦移除小算盤」）——聚焦滑入制**僅存於
      編輯交易**；四頁的 _amountFocused/_onAmountFocus 機制移除
- [x] **預算表單「週期起始日」改計算機輸入**（PM 2026-11-26）：金額＋起始日兩欄
      皆唯讀、**聚焦哪個欄位計算機就編輯哪個**（`_keypadTarget` 切換）；
      不跳系統鍵盤；budget_form 測試起始日改 keypad 輸入（enterStartDayByKeypad）
- [x] **預算表單小算盤改回聚焦滑入制**（PM 2026-11-27）：聚焦金額／起始日 →
      滑入；兩者皆失焦 → 滑出（同編輯交易；`_keypadVisible` 狀態）
- [x] **壓住小算盤向下滑動＝只收小算盤**（PM 2026-11-27）：`FocusSlideKeypad`
      加 `onDragDismiss`（StatefulWidget；位移 ≥32px 或向下甩 >250px/s 觸發）——
      編輯交易／預算表單接「失焦對應欄位」＝只收小算盤**不關視窗**（手勢競技場
      內層勝出，sheet 的下滑關閉讓位給「無小算盤」狀態）
- [x] **確認清單＋快速記帳同款下滑收起**（PM 2026-11-27 補）：兩頁小算盤改
      **常駐＋可下滑暫收**（`_amountFocused || _keypadPinned`）；PM 實測後改判：
      **比照編輯交易＝純聚焦滑入制**（聚焦金額欄 → 滑入；失焦／壓住下滑 → 滑出；
      `_keypadPinned` 退役）；桌面面板維持常駐無手勢
- [x] **支出／收入商家池分開**（PM 2026-11-27）：`distinctMerchants(kind:)` SQL
      過濾＋`recentMerchantsProvider.family`＋選擇器 `kind` 必填——快記依當前模式
      選池、確認清單固定 expense；切換支出↔收入清除 Sticky 商家（不跨池帶入）；
      merchant_picker_test ＋池分離驗證（支出池不見收入商家、反之亦然）
- [x] **總覽三卡「負債（信用卡）」簡化為「負債」**（手機三卡等寬折行；Demo 同步）
      ＋**三卡動態堆疊＝渲染後實測**（post-frame 量 RenderParagraph 高度
      >30px＝折行→三卡改獨立一行；跨裝置/字級/字型以**實際渲染**為準——
      iOS 17 Pro TextPainter 預估低估、金額被裁切只剩 5~6 位之教訓，
      20261127d→e→f）
- [x] **明細帳戶 chips 驗證**：390 寬手機視窗渲染——帳戶/金額 chip 單行、
      多帳戶水平滑動可達最後一顆（水平 ListView 懶載：滑動後才建出）
- [x] **帳戶 chips 寬度卡死（重啟後）＝web 字型晚載字型競態**（PM 2026-11-27
      實測：重啟後前三顆（既有）帳戶寬度錯誤，新增明細/改名才恢復——首排以
      fallback 字型量寬後凍結，標籤不變不重排）：ledger 開頁 **600ms 後改 chip
      key 強制重排一次**（Timer＋dispose cancel）；overview `_StatRow` 同款
      **600ms 重置重測**（自癒字型競態）
- [x] **PWA 重建＋發佈 `0.5.1-pwa.20261127f`**：301 全綠→建置 4.2MB→gh-pages
      `44f3b8a`（CDN 已驗證 ✓）＋本機 8123 同步 ✓
- [x] **PWA 重建＋發佈**：`0.5.1-pwa.20261127c`（ab2298e）→ d（15d01bb 直排
      修正）→ e（700e523 負債標籤）→ f（44f3b8a 動態堆疊）——皆本機 8123 同步 ✓
- [x] **MR 已合併**（Merge PR #2：feat/keypad-focus-slide → feature/ios-pwa ✓）
- [x] **手機版文字直排修正**（PM 2026-11-27）：①快記模式列（支出/收入/轉帳/繳卡費）
      ——M3 SegmentedButton 選中勾選圖示＋等寬把「繳卡費」擠成直排 →
      `showSelectedIcon: false`＋緊湊內距＋`maxLines: 1`
      ②明細頁帳戶/金額 chips＋全部/支出/收入/轉帳 FilterChips 同款——
      `maxLines: 1`＋`showCheckmark: false`（寬度依內容自然收放）
- [x] **MR CI analyze 修復**：CI `channel: stable` 抓到新版 Flutter——把
      `flutter/material.dart` 標棄用（→material_ui）全專案 60+ 檔 info 素，analyze
      exit 1（非本批改動所致）→ ci.yml **鎖 flutter-version 3.47.7**＋
      `analyze --no-fatal-infos`（errors/warnings 仍為 gate）
- [x] **GitHub Pages 404 修復**（PM 2026-11-27）：repo 轉 private（免費方案）＝
      Pages 取消發佈；轉回 public **不會自動重新發佈**——對 gh-pages 推空 commit
      （e4a0cf9）重新觸發建置即恢復（30 秒）。**教訓**：切換 repo 公開/私有後
      Pages 需手動觸發；若空 commit 無效→檢查 Settings→Pages 的 Source 是否被重置
- [ ] **material_ui 遷移**（低優先；60+ 檔 import flutter/material.dart——CI 新版
      SDK 棄用提示；本機 3.47.7 user-branch 無此棄用，遷移需升級 SDK 後統一處理）
- [x] **介紹頁（landing）上線**（PM 2026-11-27 問「線上看得到嗎」）：gh-pages
      `3940314` 納入 `landing/`——`https://hung214.github.io/ledger_sync/landing/`；
      宣傳用一頁式＋PM 實機截圖；App 本體不受影響（同一 build 20261127c）。
      **未來部署 rsync 不再排除 landing**（scan/zxing 維持排除）
- [x] **PWA 重建＋發佈 `0.5.1-pwa.20261127b`**：298 全綠→建置 4.2MB→gh-pages
      `e2e7e48`（CDN 已驗證 ✓）＋本機 8123 同步 ✓
- [x] **PWA 重建＋發佈 `0.5.1-pwa.20261127a`**：298 全綠→建置 4.2MB→gh-pages
      `ade0cdc`（CDN max-age=600 刷新中）＋本機 8123 同步 ✓
- [x] **PWA 重建＋發佈**：`0.5.1-pwa.20261126a` 已推 **gh-pages**（bc4aba1；CDN 驗證線上回新版 ✓）＋本機 8123／build/ledger_sync 同步 ✓
- [x] **教訓（重要）**：PWA 建置**必須** `-t lib/main_web_app.dart`
      （pm-actions §223）——用預設 `lib/main.dart`（native 入口，dart:io）會編出
      **1.17MB 殘缺殼**（無 App 代碼、必白畫面）；正確入口＝4.2MB 完整版。
      今天「小算盤沒出現」一半原因是舊 build、另一半是建錯入口
- [ ] 整合測試（FE）暫停中（PM 2026-10-24 指示）——f02/f03 綁定已修好待恢復；
      f03 FR-S5 情境與 review-cat/account chip key 過時（FE 恢復時另案改寫）

## ✅ 已完成並驗證（本輪 audit 確認）

| 項目 | 驗證方式 | 狀態 |
|---|---|---|
| 官方規格解析（全平台掃描根因） | 266 測試＋實照 2073 完整入單 | ✅ |
| 紙本 OCR（2075/2076 驗證） | Swift Vision 實測 EF20947672 ✓ | ✅ |
| 電子/紙本分流（PM 指示） | scan_policy＋匯入管線分流測試 | ✅ |
| 時間預設＝當下時刻（PM 指示） | review 測試（occurred hour/min） | ✅ |
| 2076 發票號修正（EF26987585） | OCR 回歸測試（實照行） | ✅ |
| 確認卡快記同款＋鍵盤遮擋修正 | review/quick_entry 測試 | ✅ |
| 資料管理移除輸入確認文字（PM 指示） | wipe 測試 2 案例更新 | ✅ |
| 明細查詢按鈕＋待確認移除＋搜尋擴大 | search_coverage_test 4 案例 | ✅ APP＋PWA |
| 掃描 FAB 移除（入口統一快記右上角） | scan_entry_test 更新 | ✅ APP＋PWA |
| 黑畫面看門狗＋串流 keep-alive | pwa-accumulate 測試 256 綠 | ✅（PWA 線） |

## ⏳ 未完成（跨輪追蹤——依 PM 優先序排）

- [ ] **T45 PWA 黑畫面離線診斷**（headless Chrome：掃描頁進出→video
  渲染狀態）——20261124b/c 實驗版仍有黑畫面；凍結版（20261123）無此問題
- [x] **T23-diag 診斷行短格式**（PM 2026-11-23：「幀 N 命中 N 解 N ms」
  就好——點擊展開詳細）——camera 凍結中，隨 T45 一起做
- [x] **T21 OCR 文字框**：確認卡照片預覽帶辨識區域框（iOS/macOS）
- [ ] **Big5 品名亂碼**（QR 編碼參數 0 的明細——需 Big5 對照表）
- [ ] **zxing-wasm 升級**（研究完成：MIT、多碼、tryRotate/tryInvert、
  快 3-4 倍——檔案已下載 web/zxing/ 未接線；屬 camera 凍結範圍）

## ❓ 待 PM 提供／決策

- [ ] **發版 0.5.0 驗收**（release-0.5.0-checklist.md；掃描三平台可用）
- [ ] Google 憑證（雲端備份/同步；等 PM 建立）
- [ ] 測試發票圖檔授權（fixtures 入版控與否——個資）

## 已確認版本

- **APP**：最新（1baa1b9+）——全部功能
- **PWA**：`0.5.0-pwa.20261124d`（pwa-accumulate）——含明細查詢/待確認移除/
  搜尋擴大/累積合併/看門狗；**不含**分類選擇器升級（T60 候選）與鏡頭實驗
