@FE @M4 @FR-S @P0
Feature: 發票掃描 UI（前端自動化）
  對應: acceptance F03、AC-03（互動與呈現面）；解析與抽取由後端檔驗證
  備註: 掃描層已統一 camara_QR 方案（PM 2026-11-29）——全平台單一掃描頁、
  掃到即進確認清單（連拍/權限閘/紙本模式已移除）

  Background:
    Given App 已完成首次設定
    And 已建立帳戶「現金」(餘額 1,000)
    And 已建立分類「服飾美容」「餐飲食品」「其他」

  @P0 @FR-S6
  Scenario: 獨立掃描入口存在
    When 開啟總覽頁
    Then 顯示「掃描」按鈕（獨立於快記大鈕）
    When 開啟明細頁
    Then 顯示「掃描」按鈕（獨立於快記大鈕）

  @P0 @AC-03 @FR-S4
  Scenario: 掃描結果進確認清單並儲存
    Given 掃描頁已掃 1 張標準測資發票
    Then 顯示「確認清單（1 張）」
    When 確認第 1 張（分類=服飾美容、帳戶=現金）並按下「確認儲存」
    Then 明細頁即時顯示該 1 筆（帶 📷 附件標記）

  @P0 @FR-S5
  Scenario: 低信賴欄位高亮
    Given OCR 對日期欄位的信賴度為 0.5（低於 0.7 門檻）
    Then 顯示「請確認日期」（高亮樣式）
    When 按下「確認儲存」而未處理
    Then 顯示「請先確認高亮欄位」且不建立交易

  @P0 @FR-S6 @desktop
  Scenario: 桌面無相機導向匯入
    Given 使用者位於 Windows 版（無相機裝置）
    When 按下 Ctrl+Shift+S
    Then 導向「相簿/檔案匯入」
    When 從相簿匯入 fixture 1
    Then 顯示「確認清單（1 張）」
