# 掃描發票功能——獨立專案抽取指引（scan-standalone-guide.md）

> **用途**（PM 2026-11-29）：完整記錄目前掃描發票的實作方式，供**獨立專案**
> 抽取測試掃描功能——隔離記帳 App 的複雜度，專注迭代掃描管線。
> **基準**：0.6.0-pwa.20261129a（feat/scan-final @ c0da1cd，324 測試全綠）。
> 歷史演進（T85~T93）：`specs/plan/pwaCmara.md`（相機黑畫面全記錄）＋
> `session.md`／`session-todo.md`（逐批決策）。

> **⚠️ 已被取代（2026-11-29）**：本文件描述之自製管線（getUserMedia＋
> zxing2 逐幀解碼＋T93 狀態機）已整批退役——PM 獨立專案 camara_QR
> 實測成功後**全平台改用 mobile_scanner 統一掃描**（見
> `InvoiceCameraScanPage`／`InvoiceParser`）。本文件保留為歷史參照
> （§5 已知坑／§4 平台差異仍具價值）。

---

## 1. 管線總覽（PWA web 路徑為主）

```
[相機串流] getUserMedia（後鏡頭 deviceId 精選＋hiRes 1920×1080）
     ↓ video 預覽（object-fit:cover＋100%×100%，CSS 看門狗每秒重斷言）
[解碼迴圈] 自排程 tick（自適應 fps：100/200/400/1000ms 依上一 tick 耗時）
     ↓ 每個 tick：
  ①原生 BarcodeDetector（Android ML Kit／iOS Safari 17+）——區域＝掃描框帶
  ②原生沒中 → RGBA 直入 zxing2（跳過 JPEG 鏈；900ms 時間預算；分層解碼：
    核心 3 區 → 中央變焦 → 四象限，各含降採樣＋透印變體）
     ↓ 每 3 tick 全幅安全掃（sweep——防構圖出框）
[文字→格式分類] 左碼＝官方 77 碼（字軌＋民國日期 regex）／右碼＝`**` 起始
     ↓
[T93 雙鎖定狀態機]（順序不限、無空間假設）
  任一碼先鎖：左碼先鎖＝窗期 2s 內等右碼（逾時→左碼先入）
             右碼先鎖＝無時限等左碼（使用者控制）
  兩碼齊 → 合併解析 → 入單（草稿→確認清單→存檔）
  換票防護：awaiting 中出現另一張的左碼 → 舊左碼先入＋清窗
     ↓
[解析] 財政部官方規格 v1.9：左碼 77 碼（金額十六進位）＋延伸區（品名:數量:單價）
       右碼：InvoiceDetailCodec（base32→inflate→UTF-8，「賣方**品名**數量**單價**金額」）
       ＋Base64 變體（allowMalformed）
     ↓
[備註組成] iOS＝發票號 only（Apple 偵測器繁中亂碼不可還原——PM 裁決）
       Android＝發票號＋明細一行一產品含數量金額（ML Kit 解碼正常）
     ↓
[確認清單 ReviewPage] 帳戶/分類 Sticky＋日期◀▶＋商家/備註（多行）＋儲存/拆分
     ↓
[入庫] saveTransactionUseCase（oplog＋HLC）＋附件（照片壓縮→sha256→blobs）
```

## 2. 檔案清單（抽取範圍）

### 2.1 核心管線（獨立專案**必帶**）

| 檔案 | 行數 | 角色 |
|---|---|---|
| `lib/platform/scan/camera_stream.dart` | 130 | 控制器介面＋條件導出（stub/native/web） |
| `lib/platform/scan/camera_stream_web.dart` | ~900 | web 相機控制器：getUserMedia／ROI 裁切放大／torch／zoom／T89b 串流重用／T89c iOS 重建／switchCamera（deviceId 精選）／diagInfo |
| `lib/platform/scan/camera_stream_native.dart` | ~60 | native no-op（native 走 mobile_scanner） |
| `lib/platform/scan/camera_stream_stub.dart` | ~55 | stub（測試/非 web） |
| `lib/platform/scan/image_qr_scan.dart` | ~570 | **解碼核心（純 Dart）**：分層解碼（draftFromCameraFrame/Rgba、decodeRegionRgba、decodeQrTexts）＋draftFromQrTexts（官方規格解析入口）＋pickAndScan/pickAndScanPaper（檔案匯入＋OCR） |
| `lib/domain/services/invoice_qr_parser.dart` | 231 | 官方規格 v1.9 解析：左碼 77 碼（金額十六進位）＋延伸區＋右碼分支 |
| `lib/domain/services/invoice_detail_codec.dart` | 64 | 右碼明細碼：base32→inflate→UTF-8（「賣方**品名**數量**單價**金額」） |
| `lib/platform/scan/invoice_text_codec.dart` | ~70 | **繁中亂碼還原鏈**（Latin-1→UTF-8 嚴格→Big5 TextDecoder） |
| `lib/platform/scan/invoice_big5*.dart` ×4 | ~20 | Big5 解碼平台分流（web＝TextDecoder('big5')；stub/native＝null） |
| `lib/platform/scan/scan_box_mapper.dart` | 62 | video↔display 座標映射（object-fit:cover 正逆運算） |
| `lib/platform/scan/scan_policy.dart` | 52 | 平台能力策略（解碼器/紙本模式/1D 支援） |
| `lib/platform/scan/tw_ein_parse*.dart` ×3 | ~190 | TwEin 官方解析層（web 走 JS 互操作） |

### 2.2 UI 層（獨立專案**可簡化**）

| 檔案 | 行數 | 角色 |
|---|---|---|
| `lib/presentation/screens/scan/scan_page.dart` | 313 | 入口分流（kIsWeb→web／native→NativeCameraScanner）＋模式切換（電子發票/紙本）＋掃描入口按鈕 |
| `lib/presentation/screens/scan/web_camera_scan.dart` | 1354 | **web 掃描頁（god-file——批 B 拆檔候選）**：解碼 providers＋T93 狀態機＋累積窗＋UI builders＋診斷面板 |
| `lib/presentation/screens/scan/review_page.dart` | 702 | 確認清單（帳戶/分類 Sticky＋日期◀▶＋商家/備註多行＋儲存/拆分） |
| `lib/presentation/screens/scan/native_camera_scanner.dart` | 799 | 原生即時掃描（mobile_scanner；Android/iOS/macOS） |
| `lib/presentation/screens/scan/import_page.dart` | 47 | 照片檔案匯入 |

### 2.3 耦合點（獨立專案需 **stub 取代**）

| 耦合 | 取代方式 |
|---|---|
| `scan_state.dart`（scanDrafts/scanPaused/continuousScan providers） | 帶走（純 Riverpod 狀態，無 ledger 依賴） |
| `TransactionDraft`／`InvoiceLineItem`（domain entities） | 帶走（純資料類） |
| `saveTransactionProvider`／`repayStatementProvider`（入庫） | **stub**：改接本地 List/印出（獨立測試不需要 DB） |
| `attachmentStoreProvider`（照片附件） | stub（獨立測試不需要） |
| `quickEntryMemoryProvider`（記住上次） | stub 或帶走（settings 表依賴 DB） |
| `scanLastAccount/CategoryKey`（Sticky 設定） | 同上（settings） |
| OCR（`createTextOcrService`——Apple Vision 經 jni） | stub（紙本 OCR 僅 iOS/macOS 原生路徑） |

### 2.4 依賴（pubspec）

```yaml
dependencies:
  zxing2: ^0.2.4        # 純 Dart QR 解碼（web/VM 皆可）
  image: ^4.12.0        # 影像處理（裁切/縮放/二值化）
  web: ^1.1.2           # JS 互操作（getUserMedia/BarcodeDetector/TextDecoder）
dev_dependencies:
  flutter_test:
```
（native_camera_scanner 需要 `mobile_scanner: ^7.5.0`——web 專案可不帶）

### 2.5 web 殼需求

- `web/scan/tw-einvoice.js`（11.9KB——TwEin 官方解析 JS；`index.html` 以
  `<script src="scan/tw-einvoice.js">` 載入）
- HTTPS（getUserMedia 硬性要求；localhost 可測）
- `--pwa-strategy=offline-first` 非必要（獨立測試可省）

## 3. 關鍵參數表（調優入口）

| 參數 | 值 | 位置 | 說明 |
|---|---|---|---|
| tick 頻率（自適應） | 100/200/400/1000ms | web_camera_scan `_loopDelay` | 上一 tick ≤80ms→100ms（原生快路徑 10fps）；後備重解→1000ms |
| hold 窗期（逾時上限） | 2s | `scanHoldWindowProvider` | 找到右碼即合併——窗期不影響成功掃描速度 |
| ROI 升級門檻 | 0.5s | tick 內固定 | hold 一半之前啟動（與窗期脫鉤） |
| ROI 放大 | 長邊 960px／上限 3× | camera_stream_web captureAnalysisFrame | 原值 640/2×（註解留存可回改） |
| RGBA 時間預算 | 900ms | `webCameraDecodeRgbaProvider` | 深度升級區上限（核心 3 區不受限） |
| 累積窗 | 3s | tick 內 `_recentTexts` 清理 | 跨 tick 累積雙碼；入單即清（T90e） |
| 偵測框保留 | 600ms | `_codeBoxesAt` | 防框閃爍 |
| 換發票判定 | 新左碼≠鎖定左碼 | tick 內 T90f | 清孤兒右碼（跨發票混碼防護） |
| made2（已移除） | — | — | zoom 釘選實驗（iOS web 不支援鎖鏡頭——平台限制） |

## 4. 平台差異與限制（實測）

| 面向 | 紅米（Android Chrome） | iPhone（Safari 17+） |
|---|---|---|
| 原生 BarcodeDetector | 有（ML Kit）——**全幅直達雙碼** | 有——**右碼小模組整幅讀不到**（需 ROI 放大） |
| 繁中品目 | **正常**（ML Kit 解碼） | **亂碼**（Apple 於內部丟失位元組、不回 web）→PM 裁決：iOS 備註只放發票號 |
| zoom/鎖鏡頭 | 支援（T82 介面） | **不支援**（17 Pro 實測）——近拍自動切超廣角無法防止 |
| 解析度 | 1920×1080 | 1920×1080（相同） |
| 簽章實測 | 原生·全幅·hold合併 | 原生·右側ROI·hold合併 |
| 逐字還原 | 不需要（本來就正常） | 僅 zxing2 路徑可還原（native 路徑位元組已丟） |

## 5. 已知坑（歷史教訓——T85~T93）

1. **html5qrcode 不可用**（T85）：半透明遮罩/video 溢出無法關閉——退役改 pwa-0.5.2 全畫面。
2. **平台 view 生命週期**（T89b/c）：確認清單蓋住掃描頁→slot 卸載→返回後預覽縮小/黑——解法＝epoch 重建＋iOS 完全重建＋CSS 看門狗。
3. **session 毒化**（pwaCmara）：相機 session 一旦黑畫面＝session 級不可恢復——離開即關燈＋重進整頁。
4. **Android 多鏡頭 deviceId**（T86）：deviceId 精選重取必帶 hiRes（否則 640×480）；facingMode ideal 會命中超廣角。
5. **7-11 品目 Big5**（T93）：POS 以 Big5 編碼品目——zxing2 當 UTF-8 解→U+FFFD 不可逆（web 層）；還原需 rawBytes。
6. **QR 靜區**：原生偵測框緊貼 QR→zxing2 重解需**外擴 25%** 白邊。
7. **多明細碼（跨碼）**：明細過多拆兩碼——現行流程等第一個右碼即合併（EU-44525392 4/7 行）——跨碼支援待確診（待照片 fixture）。
8. **直併 main 無 CI**：T91 直接合併跳過 CI→race 首度爆發——所有變更走 MR。
9. **fixture 照片**：`test/fixtures/invoices/`（gitignore 個資）——drop-in 自動測試（IMG_2073＝可解樣本；2074＝EU-44525392）。

## 6. 獨立專案最小抽取步驟

1. `flutter create scan_test`（web 啟用）。
2. 複製 §2.1 全部＋`web/scan/tw-einvoice.js`＋`web/index.html` 補 script。
3. 複製 `scan_state.dart`＋`TransactionDraft`＋`InvoiceLineItem`＋`invoice_qr_fixtures.dart`（測試 helper）。
4. stub：`saveTransactionProvider`／`attachmentStoreProvider`／`quickEntryMemoryProvider`（回本地 List）。
5. UI：`web_camera_scan.dart` 簡化版（移除 review 推入→改 console/print；或帶 review_page＋stub 入庫）。
6. `flutter run -d chrome`（HTTPS：`flutter run` 內建 localhost ✓）。
7. 驗證：診斷行（幀率/引擎/解析度/還原遙測/上次成功簽章）＋ IMG_2073 照片匯入回歸。

## 7. 測試方式（三層）

| 層 | 工具 | 覆蓋 |
|---|---|---|
| 單元 | `InvoiceQrFixtures`（官方規格測資）＋合成 QR（Encoder＋image 套件繪製＋收據構圖 JPEG q75） | 解析規格/分層解碼/去重/小碼/透印 |
| 照片 drop-in | `test/fixtures/invoices/`（gitignore 個資） | 真實照片解碼報告（RAW＋解析欄位） |
| 裝置 E2E | 診斷面板（幀率/引擎/解析度/zoom/還原遙測/上次成功簽章）＋「上次成功」簽章回報 | 真機行為/速度/亂碼 |

## 8. 驗收清單（獨立專案比對基準）

- [ ] 左右雙碼同框 → 合併入單（含全部明細＋商家）
- [ ] 只掃左碼 → 窗期 2s → 左碼先入（明細可補）
- [ ] 只掃右碼 → 無時限等左碼（提示正確）
- [ ] 換發票 → 舊左碼先入＋清窗（不混碼）
- [ ] 同發票重掃 → 不重複入單（committed 檢查）
- [ ] IMG_2073 照片 → 解碼＋解析報告（RAW 117 字）
- [ ] 多行備註 CSV 匯出→匯入 筆數一致（RFC 4180）
- [ ] 診斷行：幀率/引擎/解析度/還原遙測/上次成功
