# CROSS_PLATFORM_REFACTOR_GUIDE.md
# 記帳軟體跨平台架構重整規範（PWA-first）

> **用途：** 本文件是專案重整指南，交由 AI 開發代理（例如 OpenCode）在現有記帳專案中執行分析、提出計畫與分階段重構。
>
> **首要原則：** 保護既有功能、資料、使用者流程與開發成果。先調查、後計畫、經確認再實作；不得一開始就大規模重寫。

---

## 0. AI Agent 執行規則（必讀）

1. **先讀本文件，再調查專案。** 不要立即修改程式碼。
2. **禁止未經核准的大規模重寫、資料庫 schema 破壞性變更、移除功能或替換技術堆疊。**
3. 在開始重構前，先盤點專案現況、既有架構、工作中的變更、測試、建置流程、資料儲存與掃描功能。
4. 不得覆蓋、刪除或格式化與本任務無關的檔案；尊重現有 Git 工作區變更。開始前檢查 `git status`。
5. 不要假設專案使用 Vue、Vite、Pinia、某特定 OCR 或相機方案。先確認實際技術，再提出適合的調整。
6. 若有任何破壞性變更、資料遷移、依賴替換、權限/安全策略改變，先列出風險、影響、替代方案及回復方式，等待使用者確認。
7. 以小步驟重構；每階段完成後執行相應測試、記錄結果、檢視 diff，必要時建立 Git commit（依專案既有規範）。
8. 若某平台/硬體/功能無法在目前環境驗證，明確標記為 **未驗證**，不得宣稱已完成。
9. 保持既有功能與使用者可見行為。若需變更，新增規格、測試和驗收項目。
10. 將本文件視為跨平台架構方向及工作規範；不是要求一次完成所有平台或立即新增所有平台建置設定。

---

## 1. 目標與範圍

將目前記帳軟體逐步整理成 **Web-first、共用核心、平台介接層分離** 的架構，讓 Web/PWA、Android、iOS、Windows、macOS 能最大程度共用 UI、商業邏輯、資料模型與服務。

### 1.1 目標平台

| 平台 | 目標形式 | 建議方向 |
|---|---|---|
| Web | 瀏覽器 | 既有 Web app |
| PWA | 可安裝 Web app | Web API，依瀏覽器能力 |
| Android | APK/AAB | Capacitor + 原生 Plugin（必要時） |
| iOS | IPA/TestFlight/App Store | Capacitor + 原生 Plugin（必要時） |
| Windows | 桌面應用程式 | Tauri 2（評估後導入） |
| macOS | 桌面應用程式 | Tauri 2（評估後導入） |

以上是方向，不代表要求在本次第一階段立即建置所有平台。

### 1.2 架構目標

- UI 與商業邏輯不依賴平台硬體 API。
- 硬體、權限、檔案、AI 推論等功能透過介面（Interface/Contract）及 Adapter 呼叫。
- Web 與 Native Adapter 可分別實作，呼叫端維持一致。
- 具備能力偵測（Capability Detection），依裝置、OS、瀏覽器與 Plugin 能力啟用/停用功能。
- 發票掃描流程模組化，各處理階段可替換、測試、診斷。
- 保留現有資料模型、資料庫、同步、備份及交易記錄的可靠性。
- 平台差異應集中管理，不散落在 UI 元件與業務程式碼中。

---

## 2. 第一階段：現況盤點（只讀分析，不修改）

AI Agent 必須先調查並回報以下項目：

### 2.1 專案現況
- 專案目錄、package manager、執行/建置指令。
- Framework、版本、UI library、state management、routing。
- TypeScript/JavaScript、模組與目錄組織。
- 目前 Git branch、工作區狀態、近期提交。
- lint、format、unit、integration、E2E 測試及 CI。
- 現有 PWA、Service Worker、Manifest、離線能力。
- 目前已支援的瀏覽器、平台與裝置。

### 2.2 記帳核心與資料安全
- 帳戶、交易、分類、預算、週期、報表、設定等核心模組。
- 資料庫/儲存方案、資料 schema、遷移機制。
- 雲端同步、匯入/匯出、備份、還原與衝突處理。
- 金額、幣別、日期、時區、精度與計算邏輯。
- 現有 API、第三方服務與授權/登入流程。
- 資料遺失、重複交易、同步衝突等既有風險與測試。

### 2.3 發票掃描現況
- 掃描入口、相機初始化、權限流程、鏡頭切換。
- 影像擷取方式、解析度、影像格式、壓縮、旋轉/方向處理。
- 裁切、文件邊界偵測、透視校正、影像前處理。
- OCR engine、模型/語言、推論位置（local/cloud）、效能。
- OCR 輸出格式、文字位置/信心值、錯誤處理。
- 發票欄位解析、資料驗證、交易資料映射。
- 相機/OCR 相關程式是否與 UI、記帳邏輯耦合。
- 目前已知 bug、使用者遇到的困難及重現步驟。

### 2.4 盤點報告

先產出：

- `docs/refactor/audit-report.md`
- `docs/refactor/architecture-current.md`
- `docs/refactor/risk-register.md`
- `docs/refactor/feature-inventory.md`

若專案已有文件位置或命名規範，優先遵循既有規範；不得重複建立不必要的文件系統。

完成盤點後 **停止並提出重構計畫，等待使用者確認**。

---

## 3. 建議架構原則

### 3.1 共用核心與平台 Adapter

參考概念架構（依現況調整，勿為了符合圖示而強制重寫）：

```text
UI / Presentation
       |
Feature & Application Layer
       |
Domain / Business Logic
       |
Service Contracts (interfaces)
       |
+----------------------+----------------------+
| Web Adapters         | Native/Desktop      |
| Browser APIs         | Capacitor Plugins  |
| Web OCR / Web CV     | Native APIs        |
| Web Storage          | Tauri APIs         |
+----------------------+----------------------+
```

### 3.2 分層責任

- **UI / Presentation：** 顯示、使用者互動、輸入驗證、視覺狀態；不直接依賴硬體 API。
- **Feature / Application：** 編排使用者流程與服務呼叫。
- **Domain / Business Logic：** 記帳規則、交易資料驗證、發票欄位規則、金額計算等純邏輯。
- **Service Contracts：** 定義服務介面、輸入/輸出、錯誤型別。
- **Platform Adapters：** Web、Capacitor、Tauri、Native 功能實作。
- **Infrastructure：** 資料庫、檔案、同步、API、日誌、設定。

### 3.3 依專案實際情況調整

此架構是目標方向，不應無條件要求重排所有現有目錄。每次改動須證明有益、可測且風險可控。

---

## 4. Platform、Capability 與 Permission

### 4.1 Platform Detection

平台偵測應集中管理，避免各元件各自判斷 user-agent。

平台識別僅作為選擇 Adapter 的參考，**不可單靠 user-agent 判斷功能可用性**。

### 4.2 Capability Detection

建立集中式能力描述，至少考慮：

- 相機存取、鏡頭選擇、相機影像擷取。
- 麥克風。
- GPS/定位。
- 檔案讀取/寫入、分享、下載。
- OCR 與影像處理能力。
- GPU/WebGL/WebGPU、推論支援（依實際需求）。
- Native Plugin 是否存在、版本及功能支援。
- 裝置效能/記憶體限制（若可靠地取得）。

能力偵測結果需包含：
- 可用/不可用/未知。
- 限制或原因（例如權限拒絕、API 不支援、Plugin 缺失）。
- 依需求提供可替代流程。

### 4.3 Permission Service

- 集中管理權限狀態與請求流程。
- 不在初始化時一次要求所有權限。
- 於使用者觸發功能時，適時說明用途並請求。
- 需處理拒絕、永久拒絕、設定頁回復、權限被撤回等情況。
- 權限錯誤提供可理解訊息與復原操作。
- 不將權限狀態與特定 UI 元件硬耦合。

---

## 5. 發票掃描模組（優先重整項目）

### 5.1 目標流程

```text
User starts scan
      |
Permission & capability check
      |
Camera Adapter / Image import fallback
      |
Capture image
      |
Image orientation & quality check
      |
Document detection (optional / progressive)
      |
Crop & perspective correction (optional)
      |
Image preprocessing (selectable pipeline)
      |
OCR Adapter
      |
OCR output normalization
      |
Invoice parsing & validation
      |
Review / correction UI
      |
Transaction mapping
      |
Save draft / transaction
```

### 5.2 模組責任

掃描模組應分成可獨立測試的元件或服務，依現有專案技術選擇適當形式：

1. **Scan Orchestrator：** 協調流程、狀態、取消、重試與錯誤。
2. **Camera Adapter：** 相機啟動、停止、鏡頭切換、擷取、相機能力。
3. **Image Import Adapter：** 相簿/檔案匯入替代流程。
4. **Image Quality Check：** 模糊、曝光、尺寸等必要檢查（如可行）。
5. **Document Detection：** 發票邊界偵測；可作為選配階段。
6. **Crop / Perspective Correction：** 裁切與透視校正；保留原圖並避免破壞性覆寫。
7. **Image Processing Pipeline：** 旋轉、灰階、對比、降噪、二值化等處理，應可選擇與比較。
8. **OCR Adapter：** Web/native/local/cloud OCR 的介接，具統一輸出。
9. **OCR Normalizer：** 統一不同 OCR 的結果格式、文字、位置、confidence 等欄位。
10. **Invoice Parser：** 將 OCR 結果轉換成候選欄位；不直接寫入帳本。
11. **Invoice Validator：** 欄位格式、日期、金額、發票號碼等檢查，依產品規則處理。
12. **Transaction Mapper：** 轉換成記帳交易草稿；不得在未確認或未通過必要驗證時自動破壞/提交資料。
13. **Review UI：** 使用者確認、修改、取消；可查看來源影像與辨識結果。
14. **Scan Diagnostics：** 可安全記錄流程階段、耗時、錯誤類型及能力資訊，不記錄不必要的敏感影像或個人資料。

### 5.3 Camera Service Contract（示意）

以下僅為概念示例，AI Agent 應依現有專案調整，不必照搬：

```typescript
type CameraFacing = "front" | "back" | "unknown";

interface CameraCapabilities {
  supported: boolean;
  facingOptions?: CameraFacing[];
  reason?: string;
}

interface CapturedImage {
  blob: Blob;
  width?: number;
  height?: number;
  mimeType?: string;
  metadata?: Record<string, unknown>;
}

interface CameraService {
  getCapabilities(): Promise<CameraCapabilities>;
  start(options?: { facing?: CameraFacing }): Promise<void>;
  capture(): Promise<CapturedImage>;
  switchFacing(): Promise<CameraFacing>;
  stop(): Promise<void>;
}
```

### 5.4 OCR Service Contract（示意）

```typescript
interface OCRTextItem {
  text: string;
  confidence?: number;
  boundingBox?: {
    x: number;
    y: number;
    width: number;
    height: number;
  };
}

interface OCRResult {
  text: string;
  items?: OCRTextItem[];
  engine: string;
  durationMs?: number;
  metadata?: Record<string, unknown>;
}

interface OCRService {
  getCapabilities(): Promise<{
    supported: boolean;
    engine?: string;
    reason?: string;
  }>;
  recognize(image: Blob, options?: Record<string, unknown>): Promise<OCRResult>;
}
```

### 5.5 發票解析與交易映射原則

- OCR 不等於發票解析；解析不得依賴單一 OCR 的固定格式。
- 原始 OCR 結果應可供診斷或重新解析（遵循資料隱私及保存政策）。
- 解析結果以候選欄位呈現，保留信心度或驗證狀態（若可取得）。
- 欄位可能缺漏、重複、誤辨；不可假設每張發票都完整。
- 交易資料應由使用者確認或遵循專案明確規則後才正式寫入。
- 需處理重複掃描、取消、重試、失敗、部分辨識、手動輸入。
- 不應讓掃描模組直接繞過交易/帳戶資料層寫入資料庫。

### 5.6 掃描錯誤與 fallback

至少設計以下情境：

- 無相機或相機被其他程式占用。
- 使用者拒絕權限。
- 權限撤回。
- 鏡頭切換失敗。
- 相機啟動超時。
- 擷取影像失敗/影像空白。
- 影像格式不支援。
- OCR engine unavailable。
- OCR timeout / low confidence / empty result。
- 影像過大或記憶體不足。
- 使用者取消掃描。
- Native Plugin 不存在或版本不相容。

Fallback 可包括：相簿/檔案匯入、手動輸入、重新拍攝、降低影像處理強度或改用其他 OCR（依產品支援）。

---

## 6. Web / PWA Adapter 原則

- Web API 僅在適當的安全環境（例如 HTTPS 或 localhost）使用，並處理不支援情況。
- 相機預覽、擷取與鏡頭切換要處理裝置差異。
- 不假設所有瀏覽器都支援同一 API、影像格式或能力。
- 在 PWA 中，應保留檔案匯入的替代掃描方式。
- 避免高解析影像在多次複製/轉換時造成記憶體壓力。
- Canvas/WebGL/WebGPU 依能力選用；若不支援，提供降級路徑。
- 影像處理需注意方向/EXIF、尺寸、品質與色彩。
- Web Adapter 應在可行的測試環境中測試，不以單一桌面瀏覽器代表所有平台。

---

## 7. Capacitor（Android / iOS）導入原則

### 7.1 導入前
- 先評估目前 Web app 是否已適合封裝。
- 檢查路由、離線功能、檔案存取、權限、外部 URL、登入/回呼、更新策略。
- 列出需 Native Plugin 的功能及其理由，避免過度依賴 Plugin。

### 7.2 導入時
- 使用 Adapter 封裝 Capacitor API，功能程式碼不要直接散布 Plugin 呼叫。
- Plugin 必須確認維護狀態、平台支援、版本相容性、授權及安全性。
- 權限申請、設定回復、生命週期、背景/前景切換、相機中斷需有處理。
- Web fallback 仍需維持。
- Native 功能不可假設在 Android 與 iOS 行為完全相同。

### 7.3 Android 測試
- 多種 Android 版本、不同廠牌/硬體。
- 相機權限、鏡頭、旋轉、前景/背景、低記憶體。
- APK 安裝、更新、簽署與 AAB 流程（依階段）。
- 相機與 OCR 實際效能及失敗復原。

### 7.4 iOS 測試
- iPhone/iPad、不同 iOS 版本及 Safari/WebView。
- 相機權限、照片權限、設定回復、生命週期。
- iOS 相機與檔案處理限制。
- Apple 建置、簽署、TestFlight 流程（依階段）。
- 需使用 Apple 生態系的建置工具時，記錄實際限制。

---

## 8. Tauri 2（Windows / macOS）導入原則

- 先評估桌面需求及 Web app 的相容性，再決定是否導入。
- 將 Tauri API 封裝成 Desktop Adapter。
- 使用最小權限原則；避免任意 shell、檔案或系統 API 權限。
- 設計明確的檔案存取與資料匯入/匯出權限。
- 檢查 WebView 版本與 OS 差異。
- Windows 與 macOS 的相機、檔案、GPU、AI 功能需分別驗證。
- 對 macOS 簽署/公證及 Windows 安裝/更新流程，依正式發佈需求規劃。
- 不在本階段為了封裝而替換整個前端框架。

---

## 9. AI / OCR / 影像處理架構

- AI/OCR 以 service contract 介接，不與 UI 綁定。
- 允許依平台選擇 Web、Native、local 或 cloud engine，但須遵守專案隱私設定。
- 模型載入、卸載、初始化、錯誤、進度、取消、耗時需有管理機制（若適用）。
- 依能力偵測決定功能可用性，提供使用者可理解的原因。
- 在低效能裝置上提供降級策略，避免 UI 阻塞、過熱或記憶體失控。
- 若使用雲端 OCR/AI，應明確告知資料傳輸、使用目的、費用及隱私相關規則，並遵守專案政策。
- 不應在日誌中保存完整發票影像、帳號、個人資訊或敏感 OCR 內容，除非有明確需求及保護措施。

---

## 10. 資料安全與相容性

- 重構不得自行修改既有 schema、資料格式或同步協議。
- 如需資料遷移，先提出 migration plan、備份、驗證、回復方案。
- 必須測試舊資料讀取與既有資料相容性。
- 不以重新安裝或清除資料作為一般測試的唯一方式。
- 交易、金額、分類、日期、帳戶關聯及同步紀錄不得因掃描重構而改變。
- 圖片/掃描文件的保存、刪除、匯出及備份需遵循既有使用者控制與隱私政策。

---

## 11. 測試規範

### 11.1 Unit Tests
- Domain/Business Logic。
- Invoice parser、validator、transaction mapper。
- OCR normalization。
- Capability 判斷。
- Service contract 與錯誤映射。
- 影像 pipeline 的純邏輯部分。

### 11.2 Integration Tests
- Scan orchestrator 與各 adapter。
- OCR 輸出到發票欄位解析。
- 發票欄位到交易草稿。
- 儲存、取消、重試、錯誤及資料回復。
- Adapter 的 fallback。

### 11.3 E2E / UI Tests
- 使用者完整掃描流程。
- 相機權限拒絕與回復（可使用 mock）。
- 相簿匯入。
- OCR 成功、部分辨識、失敗。
- 使用者修改辨識欄位並確認。
- 取消流程。
- 確認交易不會重複建立。

### 11.4 Platform Tests

| 測試環境 | 必要驗證 |
|---|---|
| Desktop Web | UI、相機 mock/實機、OCR、fallback |
| Android Web/PWA | 瀏覽器相容性與限制 |
| Android Capacitor | Plugin、權限、相機、掃描、生命週期 |
| iOS Safari/PWA | Safari/PWA 行為、相機、權限 |
| iOS Capacitor | Plugin、權限、生命週期、影像 |
| Windows Tauri | 桌面檔案、相機/掃描能力（若支援） |
| macOS Tauri | 桌面檔案、相機/掃描能力（若支援） |

**實際硬體測試不可完全由 mock 或單一瀏覽器測試取代。** 無設備時須標記未驗證。

---

## 12. SDD / BDD / TDD 工作流程

每一個重構階段遵循以下順序：

1. **調查：** 讀程式、文件、測試、Git 狀態。
2. **Spec：** 明確描述目標、非目標、限制、使用者行為、風險。
3. **Plan：** 列出小而可驗證的工作項目及依賴。
4. **BDD：** 寫出關鍵行為/驗收情境。
5. **TDD：** 在適合的範圍先寫或補測試，再實作。
6. **Implementation：** 只修改本階段範圍。
7. **Validation：** 執行測試、lint、type check、build。
8. **Review：** 檢查 diff、依賴、資料、安全、功能回歸。
9. **Truth-Delta：** 記錄實際完成、未完成、偏差及驗證結果。
10. **Commit：** 若專案 Git 流程允許，完成一個可回復的階段 commit。
11. **Report：** 回報檔案、測試、風險、下一階段。

### 12.1 建議 Spec 文件

依專案既有規範優先；若沒有，參考：

```text
specs/
└── plan/
    └── 001-cross-platform-foundation/
        ├── spec.md
        ├── plan.md
        ├── todo.md
        ├── truth-delta.md
        └── tests/
```

不要為了這份規範而重複建立既有同類文件。

---

## 13. 建議重構階段

### Phase 0 — Audit / Baseline
- 完成專案盤點。
- 記錄目前功能與架構。
- 確認目前測試、lint、type check、build 的基線。
- 盤點掃描流程及 bug。
- **驗收：** 報告完成，未修改實際程式。

### Phase 1 — Architecture Proposal
- 提出共用核心與 Adapter 方案。
- 確定介面、目錄與依賴方向。
- 提出遷移順序、風險及 rollback。
- **驗收：** 計畫經使用者確認。

### Phase 2 — Foundation / Contracts
- 以小步驟導入 platform、capability、permission/service contracts。
- 保留舊實作並建立 compatibility adapter（若需要）。
- 補 unit tests。
- **驗收：** 原功能維持、測試通過。

### Phase 3 — Scanner Isolation
- 將發票掃描流程抽離 UI/交易邏輯。
- 建立 orchestrator、camera、image、OCR、parser、mapper 介面。
- 保留原有流程，透過 adapter 或相容層逐步移轉。
- **驗收：** 掃描成功、取消、錯誤、fallback、資料映射測試通過。

### Phase 4 — Web/PWA Scanner Hardening
- 強化 Web camera、影像、OCR、記憶體、錯誤及 fallback。
- 在支援的實際設備上測試。
- **驗收：** Web/PWA 掃描基線穩定，已知限制文件化。

### Phase 5 — Android Capacitor Evaluation/Integration
- 先評估，再導入必要 Plugin。
- 逐一移轉 Native 需要的功能。
- **驗收：** Android build、基本功能、掃描與權限流程驗證。

### Phase 6 — iOS Capacitor Evaluation/Integration
- 評估 Safari/PWA 與 Native 差異。
- 移轉必要功能，確認 Apple 建置/簽署流程。
- **驗收：** iOS build、基本功能、掃描與權限流程驗證。

### Phase 7 — Desktop Tauri Evaluation/Integration
- 分別評估 Windows、macOS。
- 只導入必要桌面介接。
- **驗收：** 依目標平台完成建置及基本功能驗證。

### Phase 8 — Final Regression / Documentation
- 完整回歸測試。
- 更新架構、平台能力、建置、安裝、測試與已知限制文件。
- **驗收：** 所有測試結果與未驗證項目清楚列出。

**階段可以調整、合併或拆分，但不可略過盤點、風險、驗證與使用者確認。**

---

## 14. Git、進度及回復策略

- 開始前檢查 `git status`、branch、diff。
- 不擅自丟棄使用者未提交的修改。
- 使用專案既有 branch/commit 命名規範。
- 每階段保持小型、可審查、可回復的 commit。
- 重大重構前確認已有備份/回復方法。
- 依專案習慣記錄 Todo、spec、truth-delta。
- 任何測試失敗都需明確回報，不可隱瞞或宣稱完成。
- 若實作導致回歸，優先修復或回復該階段，不要以更多無關重構掩蓋問題。

### Truth-Delta 最少欄位

- 本階段原定目標。
- 實際修改檔案/模組。
- 已完成事項。
- 未完成事項。
- 測試命令與結果。
- 未驗證項目。
- 發現的風險/偏差。
- 回復方法。
- 下一階段建議。

---

## 15. Definition of Done（完成條件）

一個重構階段只有符合下列條件，才可宣稱完成：

- [ ] 範圍與驗收條件已確認。
- [ ] 修改未超出核准範圍，或已記錄並核准偏差。
- [ ] 原有功能未遭未經核准的移除或破壞。
- [ ] 新增/修改的程式有適當測試。
- [ ] Unit / Integration / E2E（依階段適用）測試完成。
- [ ] Lint / type check / build 完成（依專案適用）。
- [ ] 失敗與未驗證項目明確記錄。
- [ ] Diff 已檢查。
- [ ] 文件、Todo、Truth-Delta 已更新。
- [ ] Git commit/回復方式已依專案流程處理。
- [ ] 使用者已收到清楚的完成報告。

---

## 16. AI Agent 第一個任務指令

收到本文件後，**第一個工作只限於 Phase 0 — Audit / Baseline**：

1. 檢查專案根目錄、主要文件、Git 狀態與目前架構。
2. 不修改程式碼、不安裝依賴、不執行破壞性操作。
3. 調查記帳核心、資料層、掃描發票功能與測試。
4. 建立或整理盤點報告（若文件寫入也需符合專案既有文件規範；不得覆蓋既有內容）。
5. 提出 Phase 1 架構方案、分階段計畫、風險與 rollback。
6. 回報後 **停止並等待使用者確認**。

使用者確認 Phase 1 方案後，才開始執行後續重構。

---

## 17. 最終原則

- **先保護，再改善；先理解，再修改。**
- **Web-first，不代表 Web-only。**
- **共用核心，不代表所有平台硬體都必須共用同一實作。**
- **Adapter/Service Contract 是平台差異的隔離邊界。**
- **PWA 是功能與 UX 的主要驗證環境；Native 是必要硬體能力與效能的延伸。**
- **逐步重構，不全面重寫。**
- **測試與驗收結果比 AI 宣稱完成更重要。**
