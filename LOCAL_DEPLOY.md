# LedgerSync 本地部署說明

本檔案記錄如何從原始碼在本機建置與執行 LedgerSync（Flutter 跨平台記帳 App），以及如何打包成可安裝的本地部署版。

---

## 1. 專案概覽

| 項目 | 內容 |
|------|------|
| 專案名稱 | `ledger_sync` |
| 版本 | 0.4.20+1（見 pubspec.yaml） |
| Flutter SDK | 3.47.7（channel user-branch） |
| Dart SDK | 3.13.5 |
| 類型 | 本地優先跨平台記帳 App（Android / iOS / macOS / Windows） |
| 本地資料庫 | SQLite（sqlite3 直連） + SQLCipher 加密 |
| 發佈設定 | `publish_to: 'none'`（不發佈到 pub.dev） |

---

## 2. 環境前置

### 2.1 安裝 Flutter SDK

確認本機 Flutter 版本：

```bash
flutter --version
```

預期輸出：

```
Flutter 3.47.7 • channel [user-branch]
Tools • Dart 3.13.5
```

若版本不符，請切換至對應 channel 或安裝指定版本。

### 2.2 取得依賴

在專案根目錄執行：

```bash
flutter pub get
```

這會根據 `pubspec.lock` 鎖定所有依賴版本，並產生 `.dart_tool/package_config.json`。

---

## 3. 本機執行（開發模式）

### 3.1 檢查可用裝置

```bash
flutter devices
```

### 3.2 執行 App

```bash
# 預設裝置
flutter run

# 指定 macOS 桌面
flutter run -d macos

# 指定 Windows 桌面
flutter run -d windows

# 熱重載（開發中修改程式碼後）
# 在 flutter run 介面按下 r
```

### 3.3 執行測試

```bash
# 單元測試
flutter test

# 整合測試（需裝置/模擬器）
flutter test integration_test/
```

---

## 4. 建置 Release 版本

### 4.1 各平台建置指令

```bash
# Android APK
flutter build apk --release

# macOS App
flutter build macos --release

# Windows 桌面
flutter build windows --release

# iOS（需 macOS + Xcode）
flutter build ios --release
```

建置產物預設位於 `build/` 目錄，例如：

- `build/macos/Build/Products/Release/ledger_sync.app`
- `build/windows/x64/runner/Release/ledger_sync.exe`
- `build/app/outputs/flutter-apk/app-release.apk`

### 4.2 清理建置快取（釋放空間）

若本機空間不足，可刪除建置快取（已在 `.gitignore`，不影響版本控制）：

```bash
rm -rf .dart_tool/flutter_build
rm -rf build
```

下次 `flutter pub get` / `flutter build` 時會自動重新產生。  
詳細見 `BUILD_CLEANUP.md`。

---

## 5. Windows 本地部署打包（Release → dist/）

本專案提供 PowerShell 腳本將 Windows 建置產物打包成可攜 zip，適合本地測試或隨身碟攜帶。

### 5.1 前置條件

- 已執行 `flutter build windows --release`
- PowerShell (`pwsh`)
- 專案路徑務必為 **ASCII 路徑**（非 ASCII 路徑會導致 MSBuild 失敗，見 DBG-002）

### 5.2 打包指令

```bash
pwsh tool/package_windows.ps1 [-Version 0.4.20]
```

- 預設版本 `0.2.0`，可透過 `-Version` 參數覆蓋
- 輸出：`dist/LedgerSync-v<版本>-windows-x64-local-test.zip`
- 內容：`build/windows/x64/runner/Release/` 的所有檔案
- 使用方式：解壓縮後直接執行 `ledger_sync.exe`（免安裝可攜版）

### 5.3 Windows 安裝檔（Inno Setup）

`tool/setup_windows.iss` 是 Inno Setup 6 腳本，可產生 `.exe` 安裝檔：

- 安裝模式：per-user，**無需管理員權限、無需數位簽章**
- 安裝路徑：`%LOCALAPPDATA%\Programs\LedgerSync`
- 資料庫位置：`<Documents>\ledger_sync\`（與可攜版共用，升級資料自動延續）
- 建立開始功能表與桌面捷徑

產生安裝檔需在 Windows 上以 Inno Setup 6 編譯該 `.iss` 檔，並將 `..\build\windows\x64\runner\Release\*` 作為來源檔案。

---

## 6. 各平台安裝與資料位置

| 平台 | 建置產物 | 安裝方式 | 本地資料位置 |
|------|----------|----------|--------------|
| Android | `.apk` | 下載後安裝（允許未知來源） | App 私有目錄（卸載會刪除） |
| iOS | `.ipa`（未簽名） | 需 AltStore/Sideloadly 側載，7 天重簽 | App 沙箱 |
| macOS | `.app` / `.dmg` | 拖曳到「應用程式」，首次開啟需右鍵→打開 | `~/Library/Containers/…/Documents/` |
| Windows | `.exe` / `.zip` | exe 安裝或 zip 解壓直接執行 | `<Documents>\ledger_sync\` |

> 重要資料請使用「設定→資料管理」備份，或等待雲端同步開通後雙向同步。本地資料庫為加密 SQLite，卸載 App 會連同資料一併刪除。

---

## 7. BDD Feature 檔同步（測試相關）

若修改規格中的 Feature 檔，需同步到測試目錄：

```bash
pwsh tool/sync_features.ps1
```

這會將 `specs/plan/tests/backend/*.feature` 複製到 `test/bdd/`，將 `specs/plan/tests/frontend/*.feature` 複製到 `integration_test/features/`。

> 規範：副本禁止手改，一律以本腳本重新同步（見 specs/plan/tasks.md §0.2）。

---

## 8. 常見問題

### Q: 建置失敗，錯誤提示路徑問題？
**A:** 確認專案路徑不含非 ASCII 字元（中文等）。Windows MSBuild 對非 ASCII 路徑支援不佳，建議 clone 到 ASCII 路徑後再建置。

### Q: 清理 build 後再次建置很慢？
**A:** 正常。Flutter 會重新編譯引擎與 Dart 組件，首次建置後會恢復速度。

### Q: macOS 首次開啟 App 被攔截？
**A:** 這是 Gatekeeper 對未公證簽章 App 的預設行為。在 App 圖示上按右鍵→「打開」→再點「打開」即可（一次性步驟）。

### Q: 可以發佈到 pub.dev 嗎？
**A:** 不可以。`pubspec.yaml` 已設定 `publish_to: 'none'`，此專案僅供內部/本地使用。

---

## 9. 相關檔案

| 檔案 | 說明 |
|------|------|
| `pubspec.yaml` | 專案設定與依賴 |
| `pubspec.lock` | 依賴版本鎖定 |
| `.gitignore` | 忽略建置產物（`.dart_tool/`, `build/` 等） |
| `BUILD_CLEANUP.md` | 建置快取清理說明 |
| `INSTALL.md` | 終端用戶安裝說明（下載 Release 版） |
| `tool/package_windows.ps1` | Windows 本地測試版打包腳本 |
| `tool/setup_windows.iss` | Windows Inno Setup 安裝檔腳本 |
| `tool/sync_features.ps1` | BDD Feature 檔同步腳本 |
| `SPEC.md` / `SDD.md` / `BDD.md` | 規格與設計文件 |

---

**維護者**：hung214  
**最後更新**：2026-10-30
