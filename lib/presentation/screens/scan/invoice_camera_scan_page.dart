import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../application/scan/invoice_draft_mapper.dart';
import '../../../domain/services/invoice_parser.dart';
import '../../../application/scan/scan_state.dart';
import '../../../domain/entities/transaction_draft.dart';
import '../../../platform/scan/scan_haptics.dart';
import '../../../platform/scan/image_qr_scanner.dart';
import '../../../platform/scan/preview_stabilizer.dart';
import '../../../platform/scan/web_torch.dart';
import 'review_page.dart';
import 'scan_overlay.dart';

/// 電子發票掃描頁（**全平台統一**——web PWA／Android／iOS／macOS 同一套，
/// PM 2026-11-29 camara_QR 方案：mobile_scanner＋左右雙碼 latch＋即時合併）。
///
/// 同時讀取發票左右兩個 QR Code 後合併解析（`InvoiceDraftMapper`→
/// `InvoiceParser`）→ 確認清單（ReviewPage）逐張入帳。
///
/// 相機啟動（PM 2026-11-30）：**進頁自動啟動**——掃描入口點擊即使用者
/// 手勢（transient activation 涵蓋進頁後幀）；autoStart: false 仍保留
/// （啟動時機由本頁控制，配合生命週期停啟）。
///
/// iOS PWA 黑畫面避坑（PM 獨立專案實測有效）：
/// - 進入背景（visibilitychange → AppLifecycleState.hidden/paused）時
///   徹底停止串流釋放軌道，回到前景後重新啟動並重新綁定預覽。
class InvoiceCameraScanPage extends ConsumerStatefulWidget {
  const InvoiceCameraScanPage({super.key});

  @override
  ConsumerState<InvoiceCameraScanPage> createState() =>
      _InvoiceCameraScanPageState();
}

class _InvoiceCameraScanPageState extends ConsumerState<InvoiceCameraScanPage>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final MobileScannerController _controller;
  late final AnimationController _lineController;

  /// 讀取成功時的向外擴散脈衝。
  late final AnimationController _pulseController;

  String? _leftCode;
  String? _rightCode;

  /// 本回合已入單條碼（**session 級去重**——確認清單返回後同發票在畫面中
  /// 不重複入單；「重置」鈕可清除）。
  final Set<String> _seenCodes = {};

  /// 已透過使用者手勢啟動相機。
  bool _cameraStarted = false;
  bool _starting = false;
  bool _handling = false;
  String? _startError;

  /// 啟動重試次數（暫態失敗——前一個相機 session 釋放競態＝裝置忙碌）。
  int _startAttempts = 0;

  /// 補光燈狀態（web＝applyConstraints 結果；native＝本地鏡像）。
  bool _torchOn = false;

  /// 進確認清單前的補光狀態（返回恢復用——PM 2026-11-30：確認清單期間
  /// 關燈，回到掃描頁依先前狀態重新開啟）。
  bool _torchWasOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // **進頁自動啟動相機**（PM 2026-11-30）：掃描入口點擊＝使用者手勢，
    // iOS Safari transient activation（約 5 秒）涵蓋進頁後幀的
    // getUserMedia——權限已記憶時免手勢、首次使用由瀏覽器彈權限詢問。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _startCamera();
    });
    // 掃描線動畫：**相機啟動中才跑**（未啟動重複＝測試 pumpAndSettle
    // 永不收斂＋無謂耗電；start/stop 時切換）。
    _lineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _controller = MobileScannerController(
      autoStart: false,
      facing: CameraFacing.back,
      detectionSpeed: DetectionSpeed.normal,
      formats: const [BarcodeFormat.qrCode],
      cameraResolution: const Size(1920, 1080),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lineController.dispose();
    _pulseController.dispose();
    _controller.dispose();
    super.dispose();
  }

  // ── 相機生命週期管理（iOS PWA 黑畫面關鍵）────────────────────────────
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        // **僅在背景停軌後重啟**——暫態（檔案選擇器/系統對話框＝
        // inactive）期間相機持續播放，返回不動作（iOS 停軌後重取不穩
        // ＝pwaCmara 教訓；PM 2026-11-30「從圖片匯入回來鏡頭不動」）。
        // **相簿/拍照流程進行中（_handling）不搶啟動**——系統相機返回
        // 觸發 resumed，與流程自身的恢復（finally）雙重啟動＝競態
        // （PM 2026-11-30「拍照後回掃描頁無法掃描」）。
        if (!_cameraStarted && !_handling) _startCamera();
      case AppLifecycleState.inactive:
        // **暫態不停**：iOS 檔案選擇器/系統 UI＝inactive——相機必須續播。
        break;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _stopCamera(); // 真背景（切 App/鎖屏）——停軌釋放
    }
  }

  Future<void> _startCamera() async {
    if (_starting || _cameraStarted) return;
    setState(() {
      _starting = true;
      _startError = null;
    });
    try {
      await _controller.start();
      _cameraStarted = true;
      _startAttempts = 0;
      // iOS Safari：等 video 拿到尺寸並強制重算版面，避免預覽尺寸錯亂。
      unawaited(stabilizeCameraPreview());
      // 重啟後新 video track 補光＝關——鏡像為開則重開（狀態同步）。
      if (_torchOn) unawaited(_setTorch(true));
      _lineController.repeat(reverse: true);
    } on MobileScannerException catch (error) {
      _handleStartFailure(error);
    } catch (_) {
      _startError = '相機啟動失敗，請確認權限後重試';
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  /// 啟動失敗處理：權限／不支援＝立即錯誤區；其他（**裝置忙碌**——
  /// 前一個相機 session 釋放競態等暫態）＝自動重試（最多 2 次，間隔 800ms）。
  void _handleStartFailure(MobileScannerException error) {
    final permission =
        error.errorCode == MobileScannerErrorCode.permissionDenied;
    final unsupported = error.errorCode == MobileScannerErrorCode.unsupported;
    if (!permission && !unsupported && _startAttempts < 2) {
      _startAttempts += 1;
      Timer(const Duration(milliseconds: 800), () {
        if (mounted && !_cameraStarted) _startCamera();
      });
      return;
    }
    _startAttempts = 0;
    if (mounted) setState(() => _startError = _describeError(error));
  }

  Future<void> _stopCamera() async {
    try {
      await _controller.stop();
    } catch (_) {
      // 已停止或軌道已被系統釋放，忽略。
    }
    _cameraStarted = false;
    _lineController.stop();
  }

  String _describeError(MobileScannerException error) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return '相機權限被拒絕。\n請至系統「設定 → 相機」允許存取，再按重新啟動。';
      case MobileScannerErrorCode.unsupported:
        return '此裝置或瀏覽器不支援相機（需 HTTPS 與相機硬體）。';
      case MobileScannerErrorCode.controllerUninitialized:
        return '相機控制器尚未初始化，請重試';
      default:
        // RELEASE（dart2js）下 errorDetails.toString()＝'Instance of
        // minified:…'——改用 message（DOMException 文字）組可讀訊息。
        final message = error.errorDetails?.message;
        if (message != null && message.isNotEmpty) {
          return '相機啟動失敗：$message';
        }
        return '相機啟動失敗，請確認相機未被其他 App 佔用後重試';
    }
  }

  // ── 偵測與左右碼合併 ─────────────────────────────────────────────────
  void _onDetect(BarcodeCapture capture) {
    if (_handling) return;

    String? left;
    String? right;
    double leftX = double.infinity;
    double rightX = double.infinity;

    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value == null || value.isEmpty) continue;
      if (_seenCodes.contains(value)) continue;

      final x = _barcodeLeftEdge(barcode);
      final (kind, code) = InvoiceDraftMapper.classify(value);
      switch (kind) {
        case InvoiceCodeKind.right:
          // 右側 QR Code（以 ** 起始）
          if (x < rightX) {
            rightX = x;
            right = code;
          }
        case InvoiceCodeKind.left:
          // 左側 QR Code（官方左碼：字軌起＋嚴格驗證）
          if (x < leftX) {
            leftX = x;
            left = code;
          }
        case InvoiceCodeKind.none:
          break; // 非發票碼——不理（狀態列有引導文案）
      }
    }

    var changed = false;
    if (left != null && left != _leftCode) {
      _leftCode = left;
      changed = true;
    }
    if (right != null && right != _rightCode) {
      _rightCode = right;
      changed = true;
    }
    if (changed) {
      HapticFeedback.selectionClick();
      _pulseController.forward(from: 0);
      setState(() {});
    }

    if (_leftCode != null && _rightCode != null && !_handling) {
      _mergeAndReview();
    }
  }

  double _barcodeLeftEdge(Barcode barcode) {
    final corners = barcode.corners;
    if (corners.isEmpty) return 0;
    var minX = double.infinity;
    for (final corner in corners) {
      if (corner.dx < minX) minX = corner.dx;
    }
    return minX;
  }

  /// 左右碼齊 → 合併解析 → 確認清單。
  Future<void> _mergeAndReview() async {
    _handling = true;
    HapticFeedback.mediumImpact();
    vibrateSuccess();

    final draft =
        InvoiceDraftMapper.fromCodes(_leftCode!, _rightCode) ??
        InvoiceDraftMapper.fromCodes(_leftCode!, null);
    if (draft == null) {
      _handling = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('解析失敗——請重新掃描')));
      setState(() {
        _leftCode = null;
        _rightCode = null;
      });
      return;
    }
    _seenCodes.add(_leftCode!);
    final right = _rightCode;
    if (right != null) _seenCodes.add(right);
    _submitDraft(draft);
  }

  /// 草稿送出（唯一入口）：解除解析鎖→清暫存→加入→listen 推入確認清單。
  void _submitDraft(TransactionDraft draft, {Uint8List? photoBytes}) {
    setState(() => _handling = false); // 解析完成——交棒確認清單
    final notifier = ref.read(scanDraftsProvider.notifier);
    notifier.reset();
    notifier.add(ScannedItem(draft: draft, photoBytes: photoBytes));
  }

  /// 僅用左碼（右碼未現／不想採明細）——票頭＋左碼內明細照樣入單。
  Future<void> _openLeftOnly() async {
    if (_leftCode == null || _handling) return;
    _handling = true;
    HapticFeedback.mediumImpact();
    vibrateSuccess();

    final draft = InvoiceDraftMapper.fromCodes(_leftCode!, null);
    if (draft == null) {
      _handling = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('解析失敗——請重新掃描')));
      return;
    }
    _seenCodes.add(_leftCode!);
    _submitDraft(draft);
  }

  /// 從照片掃描（PM camara_QR 244c742——直接拍照（系統後置鏡頭）或相簿
  /// 服務，Safari 原生解 HEIC；native=Vision/ML Kit 引擎管線）。
  ///
  /// **先暫停相機**（PM 2026-11-30）：Android web——controller.stop()＝僅停
  /// 偵測訂閱（軌道未停）→照片解碼（WASM）獨佔 CPU＝紅米不卡；iPhone——
  /// Safari 停/重取不穩（pwaCmara 教訓）維持續播。確認清單**退出或存檔後**
  /// 才 restart 回到待掃描。
  Future<void> _importFromPhoto(ImagePickSource source) async {
    if (_handling) return;
    final pauseCamera =
        kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        _cameraStarted;
    if (pauseCamera) await _controller.stop();
    try {
      _handling = true;
      ScannedItem? item;
      if (kIsWeb) {
        final picked = await pickAndDecodeInvoiceImage(source: source);
        if (picked == null || !mounted) return; // 取消選擇
        final (left, right) = InvoiceParser.pickLeftRight(picked.qrValues);
        if (left == null && right == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('照片中未偵測到 QR Code，請拍攝含左右兩碼的清晰照片')),
          );
          return;
        }
        if (left == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('只讀到右碼（明細），請拍攝包含左碼（票頭）的照片')),
          );
          return;
        }
        final draft = InvoiceDraftMapper.fromCodes(left, right);
        if (draft == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('解析失敗')));
          return;
        }
        // photoBytes＝canvas 重編碼 JPEG（原圖 HEIC 在 Redmi/Chrome 無解碼器）。
        item = ScannedItem(draft: draft, photoBytes: picked.jpegBytes);
      } else {
        item = await ref.read(importPipelineProvider)();
        if (item == null || !mounted) return; // 使用者取消
      }
      // 直推確認清單（不經 listen——本流程需 await 對話框關閉後才恢復相機）。
      final notifier = ref.read(scanDraftsProvider.notifier);
      notifier.reset();
      notifier.add(item);
      await _openReview(item);
    } finally {
      if (pauseCamera) {
        await _resumeCameraAfterPhoto();
      } else if (kIsWeb && !_cameraStarted && mounted) {
        // iPhone：系統相機開啟＝真背景（hidden/paused）→本頁已停軌；
        // 返回後此處重啟（resumed 因 _handling 跳過——由本流程接手）。
        await _startCamera();
      } else if (!kIsWeb && !_cameraStarted && mounted) {
        // **native 相簿掃描回來的重啟**（PM 2026-12-05 全版本同步 PWA——
        // 30n 只修 web-Android）：native Android 開系統檔案選擇器＝另一
        // Activity→App hidden/paused→本頁生命週期已停軌；返回後 resumed
        // 被 _handling 擋、finally 原本只處理 web→相機凍結。此處帶重試
        // 重啟（_resumeCameraAfterPhoto；stabilizer 於 native＝stub）。
        // iOS/macOS/Windows 檔案選擇器＝暫態（_cameraStarted 仍 true）
        // →自然跳過（暫態不停軌慣例）。
        await _resumeCameraAfterPhoto();
      }
      if (_handling && mounted) setState(() => _handling = false);
    }
  }

  /// 補光燈統一設定（web＝applyConstraints；native＝controller toggle）。
  /// 失敗（不支援/未啟動）＝鏡像不動。
  Future<void> _setTorch(bool on) async {
    if (kIsWeb) {
      final ok = await toggleWebTorch(on: on);
      if (ok && mounted) setState(() => _torchOn = on);
    } else {
      await _controller.toggleTorch();
      if (mounted) setState(() => _torchOn = on);
    }
  }

  /// 相簿流程後重啟偵測（Android web——stop/start 同套重試＋預覽穩定）。
  Future<void> _resumeCameraAfterPhoto() async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        await _controller.start();
        unawaited(stabilizeCameraPreview());
        return;
      } on MobileScannerException {
        await Future<void>.delayed(const Duration(milliseconds: 800));
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 800));
      }
    }
    if (mounted) {
      setState(() => _startError = '相機重啟失敗，請按重新啟動');
    }
  }

  /// 推入確認清單：**全螢幕 Dialog**（PM camara_QR dcdb5d4——opaque
  /// route 的轉場平移會變換相機平台視圖，Safari 保留舊排版＝預覽尺寸
  /// 錯亂；Dialog 不變換底層頁面＝從根源避免）。返回後穩定預覽＋重置。
  Future<void> _openReview(ScannedItem item) async {
    _handling = true;
    // 補光燈（PM 2026-11-30）：確認清單期間**關燈**；返回後依先前狀態
    // **重新開啟**（先前按鈕失效＝restart 後新 track 補光已關但鏡像過期
    // ——統一走 _setTorch 後狀態一致）。
    _torchWasOn = _torchOn;
    if (_torchOn) await _setTorch(false);
    if (!mounted) return; // 關燈 await 後 context 使用前守衛
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: '確認清單',
      barrierColor: Colors.black.withValues(alpha: 0.92),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (dialogContext, _, _) => ReviewPage(items: [item]),
      transitionBuilder: (dialogContext, animation, _, child) {
        final curve = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curve,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.97, end: 1).animate(curve),
            child: child,
          ),
        );
      },
    );
    if (!mounted) return;
    // 返回掃描頁：依進場前狀態恢復補光（預覽穩定照舊）。
    if (_torchWasOn && !_torchOn) unawaited(_setTorch(true));
    // 保險起見：若 Safari 曾暫停影片或版面有殘留狀態，穩定一次。
    unawaited(stabilizeCameraPreview());
    ref.read(scanDraftsProvider.notifier).reset();
    setState(() {
      _leftCode = null;
      _rightCode = null;
      _handling = false;
    });
  }

  void _resetBuffer() {
    setState(() {
      _leftCode = null;
      _rightCode = null;
      _seenCodes.clear();
    });
  }

  // ── UI ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    // **影像回放注入契約**（dsl §3.2；FE 情境以解析結果注入
    // scanDraftsProvider）：草稿暫存非空 → 推入確認清單。
    // 相機合併／僅用左碼／手動開一筆／圖片匯入四路徑**皆經 add——單一出口**。
    ref.listen(scanDraftsProvider, (prev, next) {
      if (_handling || next.isEmpty) return;
      _openReview(next.last);
    });
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 相機預覽：MobileScanner widget（全平台同層）——
          // iPhone 跳動根因＝opaque route 轉場平移平台視圖（Safari 保留
          // 舊排版狀態）；修法＝確認清單改全螢幕 Dialog（不變換底層頁面，
          // 從根源避免）＋啟動後/關閉後 stabilizeCameraPreview
          // （camara_QR dcdb5d4）。
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            fit: BoxFit.cover,
            // **關閉內建生命週期**：其 inactive→stop 會在 iOS 檔案選擇器
            // （暫態 inactive）停掉相機，停軌後重取不穩（pwaCmara 教訓）
            // ——生命週期由本頁自管（下方 didChangeAppLifecycleState）。
            useAppLifecycleState: false,
            placeholderBuilder: (_) => _buildPlaceholder(),
            errorBuilder: (context, error) =>
                _buildError(context, _describeError(error)),
          ),
          // 取景框動畫
          AnimatedBuilder(
            animation: Listenable.merge([_lineController, _pulseController]),
            builder: (context, _) {
              final bothFound = _leftCode != null && _rightCode != null;
              return CustomPaint(
                painter: ScanOverlayPainter(
                  progress: _lineController.value,
                  leftFound: _leftCode != null,
                  rightFound: _rightCode != null,
                  pulse: bothFound || _pulseController.isAnimating
                      ? _pulseController.value
                      : 0,
                  showScanLine: !bothFound,
                ),
              );
            },
          ),
          // 頂部列
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black38,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: _torchOn ? '關閉補光燈' : '開啟補光燈',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black38,
                        foregroundColor: _torchOn ? Colors.amber : Colors.white,
                      ),
                      icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
                      onPressed: () => unawaited(_setTorch(!_torchOn)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 底部狀態與操作
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: _buildBottomPanel(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.white),
          SizedBox(height: 16),
          Text('正在準備相機…', style: TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, String message) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.no_photography, color: Colors.white54, size: 56),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.5),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            icon: const Icon(Icons.refresh),
            label: const Text('重新啟動相機'),
            onPressed: _startCamera,
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            icon: const Icon(Icons.photo_library, size: 18),
            label: const Text('從圖片匯入'),
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            onPressed: () => _importFromPhoto(ImagePickSource.gallery),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomPanel(BuildContext context) {
    final hasAny = _leftCode != null || _rightCode != null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _statusChip(
                      '左碼 · 票頭',
                      _leftCode != null,
                      _leftCode?.length,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _statusChip(
                      '右碼 · 明細',
                      _rightCode != null,
                      _rightCode?.length,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _statusText(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.45,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 12),
              // **進頁自動啟動相機**（PM 2026-11-30）——無啟動鈕；
              // 啟動失敗由全螢幕錯誤區提供「重新啟動相機」。
              Row(
                children: [
                  if (_cameraStarted && _leftCode != null && _rightCode == null)
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 44),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.3),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _openLeftOnly,
                        icon: const Icon(Icons.info_outline, size: 18),
                        label: const Text('僅用左碼'),
                      ),
                    ),
                  if (_cameraStarted && hasAny) ...[
                    const SizedBox(width: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 44),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _resetBuffer,
                      child: const Text('重置'),
                    ),
                  ],
                ],
              ),
              // 拍照辨識／使用照片（PM 2026-11-30：移至下方——重複功能
              // 收斂為一處；不依賴相機啟動狀態＝無相機環境的替代入口）。
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 48),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => _importFromPhoto(ImagePickSource.camera),
                      child: const Icon(Icons.photo_camera_rounded),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 48),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () =>
                          _importFromPhoto(ImagePickSource.gallery),
                      child: const Icon(Icons.photo_library_rounded),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusChip(String label, bool found, int? length) {
    const accent = Color(0xFF34D399);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: found
            ? accent.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: found
              ? accent.withValues(alpha: 0.8)
              : Colors.white.withValues(alpha: 0.16),
          width: 1.1,
        ),
      ),
      child: Row(
        children: [
          found
              ? const Icon(Icons.check_circle_rounded, size: 18, color: accent)
              : AnimatedBuilder(
                  animation: _lineController,
                  builder: (_, _) => _waitingDot(_lineController.value),
                ),
          const SizedBox(width: 8),
          Text(
            found ? '$label ✓' : label,
            style: TextStyle(
              color: found ? Colors.white : Colors.white60,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
              letterSpacing: 0.2,
            ),
          ),
          const Spacer(),
          AnimatedOpacity(
            opacity: length != null ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Text(
              '${length ?? 0} 碼',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  /// 等待中的呼吸光點。
  Widget _waitingDot(double t) {
    final opacity = 0.35 + 0.55 * t;
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity),
        boxShadow: [
          BoxShadow(
            color: Colors.white.withValues(alpha: opacity * 0.5),
            blurRadius: 7,
          ),
        ],
      ),
    );
  }

  String _statusText() {
    if (!_cameraStarted) {
      return _startError ?? '正在啟動相機…\n首次使用請允許相機權限（HTTPS 環境必備）';
    }
    if (_leftCode != null && _rightCode == null) {
      return '已讀到左碼，請將右側（** 開頭）QR Code 也對準右框\n或點「僅用左碼」先查看基本資訊';
    }
    if (_leftCode == null && _rightCode != null) {
      return '已讀到右碼，請將左側 QR Code 對準左框';
    }
    if (_leftCode != null && _rightCode != null) {
      return '讀取完成，解析中…';
    }
    return '請將發票左右兩個 QR Code 同時對準取景框\n發票距離鏡頭約 10~15 公分';
  }
}
