@BE @M4 @FR-S @P0
Feature: 發票掃描解析與附件（後端自動化）
  對應: acceptance F03、AC-03；SDD §5.4 InvoiceQrParser / ReceiptPipeline

  Background:
    Given 已重置記憶體資料庫
    And 已建立帳戶「現金」類型 cash 期初 1000

  @P0 @FR-S1 @AC-03
  Scenario: 電子發票左 QR 官方規格解析（金額十六進位）
    When 解析左側 QR 字串 "ZJ712922041090312361200000055000000590000000042308086N30oerT4xBGYFS89rT0n+Q=="
    Then 解析結果：商家統編="42308086"、總額=89、日期=2020/3/12
    And 校驗：銷售額 85 + 稅額 4 = 總額 89 通過

  @P0 @FR-S2 @AC-03
  Scenario: 左碼延伸區與右碼明細合併（官方三碼一組）
    When 解析左側 QR 字串 "ZJ712922041090312361200000055000000590000000042308086N30oerT4xBGYFS89rT0n+Q==:**********:1:1:1:mask:1:45:snack:2:22" 與右側 QR 字串 "**milk:1:25:coffee:1:60"
    Then 明細含 mask 1×45=45 與 snack 2×22=44 與 milk 1×25=25 與 coffee 1×60=60
    And 解析結果：總額=89

  @P0 @FR-S2
  Scenario: 不支援格式回退
    When 解析左側 QR 字串 "https://example.com/not-an-invoice"
    Then 顯示「無法辨識此發票格式」且不建立草稿
    And 建立空白確認卡（日期=今天）供手動輸入

  @P0 @FR-S5
  Scenario: OCR 欄位抽取與信賴度
    When 對 OCR 文字 fixture 1 執行欄位抽取
    Then 解析結果：總額=195、日期=2026/10/18（信賴度 0.5）
    And 信賴度 < 0.7 的欄位標記為「需人工確認」
    And 無法判定的欄位為留空（非猜測值）

  @P0 @FR-S4
  Scenario: 附件壓縮與內容定址
    Given 一張 4000x3000 原圖 fixture
    When 執行附件儲存流程
    Then 附件縮至最長邊 1600px、JPEG q70
    And 檔名 = blobs/{sha256}（內容定址）
    And attachments 資料列建立且關聯交易

  @P0 @FR-S3 @offline
  Scenario: 解析全程本機（無網路依賴）
    Given 連線已關閉
    When 解析左側 QR 字串 "ZJ712922041090312361200000055000000590000000042308086N30oerT4xBGYFS89rT0n+Q=="
    Then 解析結果：總額=89（無網路呼叫斷言）

  @P0 @NFR-02
  Scenario: 效能_單張 OCR < 3 秒
    When 對 OCR 文字 fixture 1 執行欄位抽取（計時）
    Then 效能：OCR 欄位抽取耗時 2999ms < 3000ms
