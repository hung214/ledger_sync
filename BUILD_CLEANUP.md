# 建置產物清理說明

本檔案記錄本專案（Flutter）檔案體積過大的原因、調查過程與清理步驟，供後續維護參考。

---

## 1. 問題現象

專案原始程式碼極小（`lib/` 僅約 972 KB），但整個專案目錄曾高達 **約 10.6 GB**，遠超一般 Flutter 專案預期。

---

## 2. 調查結果（清理前）

使用 `du -sh` 排除 `.git` 與 `node_modules` 後，各目錄大小如下：

| 目錄 | 大小 | 性質 |
|------|------|------|
| `.dart_tool/flutter_build` | **8.3 GB** | Flutter 引擎建置快取（251 個雜湊命名子目錄） |
| `build/` | **2.0 GB** | Xcode / iOS / macOS 建置中間檔 |
| `.dart_tool` (殘餘) | 45 MB | Dart 工具組檔案 |
| `.git` | 26 MB | 版本控制資料 |
| `lib/` | 972 KB | **實際原始程式碼** |
| 其他原始碼與文件 | < 1 MB | 原始碼、規格文件等 |

**結論：** 佔滿空間的幾乎全部是「建置快取與中間產物」，**不是原始程式碼**。

---

## 3. 為什麼會這麼大？

這兩個目錄都是 Flutter / Dart 建置過程自動產生的快取：

- **`.dart_tool/flutter_build/`**：Flutter 為不同建置目標（debug / profile / release、不同平台）產生的引擎組件快取，每個子目錄約 67 MB–130 MB，累積後達數 GB。
- **`build/`**：macOS / iOS 編譯產物，包含 `ModuleCache.noindex`、`SDKExplicitPrecompiledModules`、`Build` 等 Xcode 中間檔，體積龐大。

這兩個目錄都已列入 `.gitignore`，不會被提交到 Git，屬於本地建置產物，可安全刪除。

---

## 4. 清理步驟

### 4.1 建立檢查點 commit（清理前）

```bash
git commit --allow-empty -m "chore: checkpoint before cleaning build artifacts"
```

建立的 commit：`e1e90ff`，分支：`fix/quick-entry-v3-ledger-display`

### 4.2 刪除建置產物

```bash
# 進入專案根目錄後執行
chflags -R nouchg .dart_tool/flutter_build build 2>/dev/null   # 移除 macOS 檔案鎖定（若有）
rm -rf .dart_tool/flutter_build
rm -rf build
```

### 4.3 驗證

```bash
git status --short   # 應為乾淨，無異動
du -sh .[!.]* *      # 確認大幅縮減
```

---

## 5. 清理前後對比

| 項目 | 清理前 | 清理後 | 釋放空間 |
|------|--------|--------|----------|
| `.dart_tool/flutter_build` | 8.3 GB | — | 8.3 GB |
| `build/` | 2.0 GB | — | 2.0 GB |
| 專案總大小（約） | **10.6 GB** | **約 60 MB** | **約 10.5 GB** |

---

## 6. 注意事項

1. **安全刪除**：`.dart_tool/` 與 `build/` 皆在 `.gitignore` 中，刪除不會影響版本控制，也不會刪除原始程式碼。
2. **會自動重新產生**：下次執行 `flutter pub get`、`flutter build` 或 `flutter run` 時，這兩個目錄會自動重建，空間會再次佔用，這是正常行為。
3. **重建耗時**：快取重新產生會耗費一定時間與網路流量，非立即完成。
4. **定期維護**：若未來專案體積再次過大，可重複上述清理步驟。

---

## 7. 相關檔案

- `.gitignore`：已包含 `.dart_tool/` 與 `/build/`，確保建置產物不進入版本控制。
- Commit `e1e90ff`：清理前的空白檢查點。
