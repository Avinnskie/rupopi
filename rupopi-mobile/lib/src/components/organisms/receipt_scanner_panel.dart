import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/back_navigation_controller.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/receipt_ocr_service.dart';
import 'package:sakuflow/src/lib/receipt_text_reader.dart';
import 'package:sakuflow/src/lib/web_camera_bridge.dart';

import '../../data/category_catalog.dart';
import '../../data/cloud_sender.dart';
import '../../data/planned_purchase_model.dart';
import '../../data/receipt_scan_result.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'receipt_review_view.dart';
import 'success_confirmation_overlay.dart';

enum _CameraViewState { initializing, ready, permissionDenied, unavailable }

class ReceiptScannerPanel extends StatefulWidget {
  const ReceiptScannerPanel({
    super.key,
    this.onSaved,
    this.onBack,
    this.backController,
  });

  final VoidCallback? onSaved;
  final VoidCallback? onBack;
  final BackInterceptController? backController;

  @override
  State<ReceiptScannerPanel> createState() => _ReceiptScannerPanelState();
}

class _ReceiptScannerPanelState extends State<ReceiptScannerPanel>
    with WidgetsBindingObserver {
  final ReceiptOcrService _ocrService = ReceiptOcrService();
  final TextEditingController _merchantCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _discountCtrl = TextEditingController();
  final TextEditingController _adminFeeCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final FocusNode _amountFocusNode = FocusNode();

  CameraController? _cameraController;
  _CameraViewState _cameraState = _CameraViewState.initializing;
  FlashMode _flashMode = FlashMode.off;
  bool _isInitializingCamera = false;
  bool _isCapturing = false;
  bool _isWebCameraReady = false;
  bool _webSupportsTorch = false;
  Offset? _focusPoint;
  Timer? _focusTimer;

  ReceiptScanResult? _scanResult;
  ReceiptScanResult? _pendingScanResult;
  String? _analyzingImagePath;
  bool _isCompletingScan = false;

  /// Struk pertama di web menunggu pembacanya terunduh, sekitar 2 MB.
  bool _isScanSlow = false;
  bool _animateReviewReveal = false;
  bool _showScanSuccessConfetti = false;
  int _reviewRevealEpoch = 0;
  ScannerPrefillDraft? _activeDraft;
  DateTime _selectedDate = DateTime.now();
  TransactionType _selectedType = TransactionType.expense;
  String _selectedCategoryId = 'groceries';
  String? _selectedWalletId;
  String? _selectedDestinationWalletId;
  bool _isScanning = false;
  bool _isSaving = false;
  bool _isManualMode = false;
  bool _detectionFailed = false;
  int _failedScanAttempts = 0;
  String? _statusMessage;

  bool get _supportsNativeLiveCamera =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  bool get _supportsLiveCamera => kIsWeb || _supportsNativeLiveCamera;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.backController?.attach(_handleBack);

    if (AppPlatform.isWeb) warmUpReceiptReader();
    if (_supportsLiveCamera) {
      _initLiveCamera();
    } else {
      _cameraState = _CameraViewState.unavailable;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final draft = context.read<FinanceProvider>().consumeScannerDraft();
      if (draft != null) {
        setState(() {
          _activeDraft = draft;
          if (draft.title.isNotEmpty) _merchantCtrl.text = draft.title;
          _selectedCategoryId = draft.categoryId;
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant ReceiptScannerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backController != widget.backController) {
      oldWidget.backController?.detach(_handleBack);
      widget.backController?.attach(_handleBack);
    }
  }

  bool _handleBack() {
    if (_analyzingImagePath != null) {
      if (!_isCompletingScan) {
        _cancelAnalyzing();
      }
      return true;
    }
    if (_scanResult != null) {
      if (!_isSaving) {
        _retakePhoto();
      }
      return true;
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_supportsLiveCamera) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _disposeCameraController();
    } else if (state == AppLifecycleState.resumed &&
        _scanResult == null &&
        _analyzingImagePath == null) {
      _initLiveCamera();
    }
  }

  @override
  void dispose() {
    widget.backController?.detach(_handleBack);
    WidgetsBinding.instance.removeObserver(this);
    _focusTimer?.cancel();
    if (kIsWeb) {
      unawaited(stopWebCamera());
    }
    final ctrl = _cameraController;
    _cameraController = null;
    ctrl?.dispose();
    _merchantCtrl.dispose();
    _amountCtrl.dispose();
    _discountCtrl.dispose();
    _adminFeeCtrl.dispose();
    _noteCtrl.dispose();
    _amountFocusNode.dispose();
    super.dispose();
  }

  Future<void> _disposeCameraController() async {
    if (kIsWeb) {
      _isWebCameraReady = false;
      _webSupportsTorch = false;
      _flashMode = FlashMode.off;
      await stopWebCamera();
      return;
    }
    final prev = _cameraController;
    _cameraController = null;
    _flashMode = FlashMode.off;
    if (prev != null) {
      try {
        await prev.dispose();
      } catch (_) {
        // Ignore teardown races when switching tabs or app lifecycle states.
      }
    }
  }

  Future<void> _initWebCamera() async {
    if (!kIsWeb || _isInitializingCamera || !mounted) return;
    _isInitializingCamera = true;
    setState(() {
      _cameraState = _CameraViewState.initializing;
      _isWebCameraReady = false;
      _webSupportsTorch = false;
      _flashMode = FlashMode.off;
      _statusMessage = null;
    });

    await _disposeCameraController();

    try {
      final result = await openWebCamera();
      if (!mounted || _scanResult != null || _analyzingImagePath != null) {
        unawaited(stopWebCamera());
        return;
      }

      switch (result.status) {
        case WebCameraOpenStatus.ready:
          setState(() {
            _isWebCameraReady = true;
            _webSupportsTorch = result.supportsTorch;
            _flashMode = FlashMode.off;
            _cameraState = _CameraViewState.ready;
          });
        case WebCameraOpenStatus.permissionDenied:
          setState(() => _cameraState = _CameraViewState.permissionDenied);
        case WebCameraOpenStatus.unavailable:
          setState(() => _cameraState = _CameraViewState.unavailable);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _cameraState = _CameraViewState.unavailable);
    } finally {
      _isInitializingCamera = false;
    }
  }

  Future<void> _initLiveCamera() async {
    if (kIsWeb) {
      await _initWebCamera();
      return;
    }
    if (!_supportsNativeLiveCamera || _isInitializingCamera || !mounted) return;
    _isInitializingCamera = true;
    setState(() {
      _cameraState = _CameraViewState.initializing;
      _statusMessage = null;
    });

    await _disposeCameraController();

    try {
      final cameras = await availableCameras();
      if (!mounted || _scanResult != null) return;
      if (cameras.isEmpty) {
        setState(() => _cameraState = _CameraViewState.unavailable);
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = await _openSharpestCamera(backCamera);
      if (!mounted || _scanResult != null) {
        await controller.dispose();
        return;
      }

      try {
        await controller.setFlashMode(FlashMode.off);
      } catch (_) {
        // Devices without flash hardware may throw here.
      }

      setState(() {
        _cameraController = controller;
        _flashMode = FlashMode.off;
        _cameraState = _CameraViewState.ready;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      final code = e.code.toLowerCase();
      final isDenied =
          code.contains('access') ||
          code.contains('denied') ||
          code.contains('permission');
      setState(() {
        _cameraState = isDenied
            ? _CameraViewState.permissionDenied
            : _CameraViewState.unavailable;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _cameraState = _CameraViewState.unavailable);
    } finally {
      _isInitializingCamera = false;
    }
  }

  /// Huruf struk kecil, jadi fotonya harus setajam mungkin. Kalau HP tidak
  /// sanggup di resolusi tertinggi, turunkan satu tingkat dan coba lagi.
  Future<CameraController> _openSharpestCamera(
    CameraDescription camera,
  ) async {
    const presets = [
      ResolutionPreset.ultraHigh,
      ResolutionPreset.veryHigh,
      ResolutionPreset.high,
    ];
    for (final preset in presets) {
      final controller = CameraController(
        camera,
        preset,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      try {
        await controller.initialize();
        return controller;
      } on CameraException catch (error) {
        try {
          await controller.dispose();
        } catch (_) {
          // Kamera yang gagal dibuka kadang tidak bisa ditutup.
        }
        final code = error.code.toLowerCase();
        final isDenied =
            code.contains('access') ||
            code.contains('denied') ||
            code.contains('permission');
        if (isDenied || preset == presets.last) rethrow;
      }
    }
    throw CameraException('cameraUnavailable', 'Kamera tidak bisa dibuka.');
  }

  Future<void> _toggleFlash() async {
    final nextMode = _flashMode == FlashMode.torch
        ? FlashMode.off
        : FlashMode.torch;

    if (kIsWeb) {
      if (!_isWebCameraReady || !_webSupportsTorch) return;
      final ok = await setWebCameraTorch(nextMode == FlashMode.torch);
      if (!mounted) return;
      if (ok) {
        setState(() => _flashMode = nextMode);
      } else {
        setState(() {
          _statusMessage = 'Lampu kilat tidak tersedia di kamera ini.';
        });
      }
      return;
    }

    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    try {
      await ctrl.setFlashMode(nextMode);
      if (mounted) {
        setState(() => _flashMode = nextMode);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Lampu kilat tidak tersedia di kamera ini.';
      });
    }
  }

  Future<void> _handleTapToFocus(
    TapUpDetails details,
    BoxConstraints constraints,
  ) async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized || _isScanning) return;

    final local = details.localPosition;
    final normX = (local.dx / constraints.maxWidth).clamp(0.0, 1.0);
    final normY = (local.dy / constraints.maxHeight).clamp(0.0, 1.0);
    final point = Offset(normX, normY);

    _focusTimer?.cancel();
    setState(() => _focusPoint = local);
    _focusTimer = Timer(const Duration(milliseconds: 750), () {
      if (mounted) setState(() => _focusPoint = null);
    });

    try {
      await ctrl.setFocusPoint(point);
      await ctrl.setExposurePoint(point);
    } catch (_) {
      // Some camera HALs do not support manual focus/exposure points.
    }
  }

  Future<void> _captureFromLiveCamera() async {
    if (_isScanning || _isCapturing) return;
    HapticFeedback.mediumImpact();

    if (kIsWeb && _isWebCameraReady) {
      setState(() {
        _isCapturing = true;
        _statusMessage = null;
      });
      String? capturedPath;
      try {
        capturedPath = await captureWebCameraPhoto();
        if (_flashMode == FlashMode.torch) {
          unawaited(setWebCameraTorch(false));
        }
      } catch (_) {
        capturedPath = null;
      }
      if (!mounted) return;
      setState(() => _isCapturing = false);
      if (capturedPath == null || capturedPath.isEmpty) {
        setState(() {
          _failedScanAttempts += 1;
          _statusMessage = _failedScanAttempts >= 2
              ? 'Scan gagal beberapa kali. Gunakan Input Manual untuk mencatat struk ini.'
              : 'Gagal mengambil foto struk. Coba ulangi atau gunakan Input Manual.';
        });
        return;
      }
      await _analyzeReceiptImage(capturedPath);
      return;
    }

    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) {
      await _scanFromDevice(
        // Di web tombolnya membuka kamera bawaan HP saat live kamera tidak aktif.
        _cameraState == _CameraViewState.unavailable && !AppPlatform.isWeb
            ? ImageSource.gallery
            : ImageSource.camera,
      );
      return;
    }

    setState(() {
      _isCapturing = true;
      _statusMessage = null;
    });

    String? capturedPath;
    try {
      final photo = await ctrl.takePicture();
      if (_flashMode == FlashMode.torch) {
        try {
          await ctrl.setFlashMode(FlashMode.off);
        } catch (_) {}
      }
      capturedPath = photo.path;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCapturing = false;
        _failedScanAttempts += 1;
        _statusMessage = _failedScanAttempts >= 2
            ? 'Scan gagal beberapa kali. Gunakan Input Manual untuk mencatat struk ini.'
            : 'Gagal mengambil foto struk. Coba ulangi atau gunakan Input Manual.';
      });
      return;
    }

    if (!mounted) return;
    setState(() => _isCapturing = false);
    await _analyzeReceiptImage(capturedPath);
  }

  Future<void> _analyzeReceiptImage(String imagePath) async {
    unawaited(_disposeCameraController());
    setState(() {
      _isScanning = true;
      _analyzingImagePath = imagePath;
      _isCompletingScan = false;
      _isScanSlow = false;
      _pendingScanResult = null;
      _statusMessage = null;
    });
    final slowTimer = Timer(const Duration(seconds: 6), () {
      if (mounted && _analyzingImagePath == imagePath) {
        setState(() => _isScanSlow = true);
      }
    });

    final minSweepFuture = Future<void>.delayed(
      const Duration(milliseconds: 1650),
    );

    try {
      final result = await _ocrService.scanImagePath(
        imagePath,
        known: context.read<FinanceProvider>().knownMerchants,
      );
      await minSweepFuture;
      if (!mounted || _analyzingImagePath != imagePath) return;

      setState(() {
        _pendingScanResult = result;
        _isCompletingScan = true;
      });
    } on UnsupportedError catch (e) {
      if (!mounted || _analyzingImagePath != imagePath) return;
      _abortAnalyzingWithError(
        e.message ??
            'Google ML Kit OCR berjalan on-device di Android & iOS. Gunakan Input Manual.',
      );
    } catch (_) {
      if (!mounted || _analyzingImagePath != imagePath) return;
      _abortAnalyzingWithError(
        AppPlatform.isWeb
            ? 'Struknya belum bisa dibaca. Cek internetmu lalu coba lagi, atau gunakan Input Manual.'
            : _failedScanAttempts + 1 >= 2
            ? 'Scan gagal beberapa kali. Gunakan Input Manual untuk mencatat struk ini.'
            : 'Gagal memindai foto struk. Coba ulangi atau gunakan Input Manual.',
      );
    } finally {
      slowTimer.cancel();
    }
  }

  void _finishScanWipe() {
    final result = _pendingScanResult;
    if (result == null || !mounted) return;
    setState(() {
      _analyzingImagePath = null;
      _isCompletingScan = false;
      _pendingScanResult = null;
      _isScanning = false;
    });
    _applyResult(result, animateReveal: true);
  }

  void _cancelAnalyzing() {
    setState(() {
      _analyzingImagePath = null;
      _isCompletingScan = false;
      _pendingScanResult = null;
      _isScanning = false;
    });
    if (_scanResult == null && _supportsLiveCamera) {
      _initLiveCamera();
    }
  }

  void _abortAnalyzingWithError(String message) {
    setState(() {
      _analyzingImagePath = null;
      _isCompletingScan = false;
      _pendingScanResult = null;
      _isScanning = false;
      _failedScanAttempts += 1;
      _statusMessage = message;
    });
    if (_scanResult == null && _supportsLiveCamera) {
      _initLiveCamera();
    }
  }

  String? _pickDestinationWalletId(
    List<WalletModel> wallets, {
    required String? excludeId,
    String? hint,
    WalletType? preferredType,
  }) {
    final candidates = wallets.where((w) => w.id != excludeId).toList();
    if (candidates.isEmpty) return null;

    if (hint != null && hint.trim().isNotEmpty) {
      final lowerHint = hint.trim().toLowerCase();
      final byHint = candidates
          .where((w) => w.name.toLowerCase().contains(lowerHint))
          .firstOrNull;
      if (byHint != null) return byHint.id;
    }

    if (preferredType != null) {
      final byType =
          candidates.where((w) => w.type == preferredType).firstOrNull;
      if (byType != null) return byType.id;
    }

    final ewalletFallback = candidates
        .where((w) => w.type == WalletType.ewallet)
        .firstOrNull;
    return (ewalletFallback ?? candidates.first).id;
  }

  void _applyResult(ReceiptScanResult result, {bool animateReveal = false}) {
    unawaited(_disposeCameraController());

    final wallets = context.read<FinanceProvider>().wallets;
    final now = DateTime.now();
    final diffDays = now.difference(result.detectedDate).inDays.abs();
    final smartDate = diffDays > 30 ? now : result.detectedDate;
    final detectionFailed =
        result.totalAmount <= 0 || result.rawText.trim().isEmpty;

    final resolvedType = detectionFailed
        ? TransactionType.expense
        : result.detectedType;

    // Auto-select source wallet matching payment channel (e.g. TUNAI -> Cash)
    String? autoSourceId = _selectedWalletId;
    if (result.suggestedSourceWalletType != null) {
      final matchedSource = wallets
          .where((w) => w.type == result.suggestedSourceWalletType)
          .firstOrNull;
      if (matchedSource != null) {
        autoSourceId = matchedSource.id;
      }
    }
    autoSourceId ??= wallets.firstOrNull?.id;

    // Auto-select destination wallet for Top Up (e.g. TOPUP DANA -> DANA / E-Wallet)
    final String? autoDestId = resolvedType == TransactionType.transfer
        ? _pickDestinationWalletId(
            wallets,
            excludeId: autoSourceId,
            hint: result.suggestedDestinationHint,
            preferredType:
                result.suggestedDestinationWalletType ?? WalletType.ewallet,
          )
        : null;

    setState(() {
      _scanResult = result;
      _isManualMode = false;
      _detectionFailed = detectionFailed;
      _animateReviewReveal = animateReveal;
      _showScanSuccessConfetti = animateReveal && !detectionFailed;
      if (animateReveal) {
        _reviewRevealEpoch += 1;
      }
      if (detectionFailed) {
        _failedScanAttempts += 1;
      } else {
        _failedScanAttempts = 0;
      }
      _selectedDate = smartDate;
      _selectedType = resolvedType;
      _selectedWalletId = autoSourceId;
      _selectedDestinationWalletId = autoDestId;
      _merchantCtrl.text = detectionFailed
          ? (_activeDraft?.title ??
                (result.merchant != 'Struk Belanja' ? result.merchant : ''))
          : (result.merchant != 'Struk Belanja' || _activeDraft == null
                ? result.merchant
                : _activeDraft!.title);
      _amountCtrl.text = result.totalAmount > 0
          ? SakuFormatters.formatPlainNumber(result.totalAmount)
          : '';
      _discountCtrl.text = result.discountAmount > 0
          ? SakuFormatters.formatPlainNumber(result.discountAmount)
          : '';
      _adminFeeCtrl.text = result.adminFee > 0
          ? SakuFormatters.formatPlainNumber(result.adminFee)
          : '';
      _selectedCategoryId = resolvedType == TransactionType.income
          ? 'other_income'
          : result.categoryId;
      _noteCtrl.text = detectionFailed
          ? ''
          : resolvedType == TransactionType.transfer
          ? 'Top up terdeteksi dari struk'
          : result.discountAmount > 0
          ? 'Hemat voucher ${SakuFormatters.rupiah(result.discountAmount)} - ${result.items.length} item'
          : result.items.isNotEmpty
          ? '${result.items.length} item terdeteksi dari struk'
          : 'Dicatat lewat AI Scan Struk';
      _statusMessage = null;
    });
  }

  void _handleTypeChanged(TransactionType nextType) {
    final wallets = context.read<FinanceProvider>().wallets;
    final currentSourceId = _selectedWalletId ?? wallets.firstOrNull?.id;

    setState(() {
      _selectedType = nextType;
      if (nextType == TransactionType.income) {
        final validIncome = CategoryCatalog.incomeCategories
            .any((c) => c.id == _selectedCategoryId);
        if (!validIncome) {
          _selectedCategoryId = 'other_income';
        }
      } else if (nextType == TransactionType.expense) {
        final validExpense = CategoryCatalog.expenseCategories
            .any((c) => c.id == _selectedCategoryId && c.id != 'savings_out');
        if (!validExpense) {
          _selectedCategoryId = 'groceries';
        }
      } else if (nextType == TransactionType.transfer) {
        _selectedWalletId = currentSourceId;
        if (_selectedDestinationWalletId == null ||
            _selectedDestinationWalletId == currentSourceId) {
          _selectedDestinationWalletId = _pickDestinationWalletId(
            wallets,
            excludeId: currentSourceId,
            hint: _scanResult?.suggestedDestinationHint,
            preferredType:
                _scanResult?.suggestedDestinationWalletType ??
                WalletType.ewallet,
          );
        }
      }
    });
  }

  void _handleSelectSourceWallet(String id) {
    setState(() {
      final previousSource = _selectedWalletId;
      _selectedWalletId = id;
      if (_selectedType == TransactionType.transfer &&
          _selectedDestinationWalletId == id) {
        _selectedDestinationWalletId = previousSource;
      }
    });
  }

  void _handleSelectDestinationWallet(String id) {
    setState(() {
      final previousDest = _selectedDestinationWalletId;
      _selectedDestinationWalletId = id;
      if (_selectedType == TransactionType.transfer &&
          _selectedWalletId == id) {
        _selectedWalletId = previousDest;
      }
    });
  }

  void _enterManualMode({bool keepPhoto = false}) {
    unawaited(_disposeCameraController());
    final existingImagePath = keepPhoto ? _scanResult?.imagePath : null;
    final defaultTitle = _activeDraft?.title ?? '';
    final defaultCategory = _activeDraft?.categoryId ?? _selectedCategoryId;

    setState(() {
      _analyzingImagePath = null;
      _isCompletingScan = false;
      _pendingScanResult = null;
      _isScanning = false;
      _isManualMode = true;
      _detectionFailed = false;
      _animateReviewReveal = false;
      _showScanSuccessConfetti = false;
      _statusMessage = null;
      _selectedDate = DateTime.now();
      _selectedType = TransactionType.expense;
      _selectedDestinationWalletId = null;
      _selectedCategoryId = defaultCategory;
      _scanResult = ReceiptScanResult(
        merchant: defaultTitle.isEmpty ? 'Pengeluaran Manual' : defaultTitle,
        totalAmount: 0,
        discountAmount: 0,
        categoryId: defaultCategory,
        detectedDate: _selectedDate,
        items: const [],
        rawText: '',
        confidence: 1.0,
        imagePath: existingImagePath,
      );
      _merchantCtrl.text = defaultTitle;
      _amountCtrl.clear();
      _discountCtrl.clear();
      _adminFeeCtrl.clear();
      _noteCtrl.clear();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _amountFocusNode.requestFocus();
      }
    });
  }

  void _retakePhoto() {
    setState(() {
      _scanResult = null;
      _pendingScanResult = null;
      _analyzingImagePath = null;
      _isCompletingScan = false;
      _isScanning = false;
      _isManualMode = false;
      _detectionFailed = false;
      _animateReviewReveal = false;
      _showScanSuccessConfetti = false;
      _statusMessage = null;
    });
    if (_supportsLiveCamera) {
      _initLiveCamera();
    }
  }

  Future<void> _scanFromDevice(ImageSource source) async {
    if (_isScanning) return;
    setState(() => _statusMessage = null);

    try {
      final imagePath = await _ocrService.pickImagePath(source);
      if (!mounted) return;
      if (imagePath == null) {
        return;
      }
      await _analyzeReceiptImage(imagePath);
    } on UnsupportedError catch (e) {
      if (!mounted) return;
      setState(() {
        _failedScanAttempts += 1;
        _statusMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failedScanAttempts += 1;
        _statusMessage = _failedScanAttempts >= 2
            ? 'Scan gagal beberapa kali. Gunakan Input Manual untuk mencatat struk ini.'
            : 'Gagal memindai struk. Coba ulangi atau gunakan Input Manual.';
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          DateTime.now().hour,
          DateTime.now().minute,
        );
      });
    }
  }

  Future<void> _saveScannedTransaction() async {
    final provider = context.read<FinanceProvider>();
    final wallets = provider.wallets;
    final walletId =
        _selectedWalletId ?? (wallets.isNotEmpty ? wallets.first.id : null);
    final destWalletId = _selectedType == TransactionType.transfer
        ? (_selectedDestinationWalletId ??
              _pickDestinationWalletId(wallets, excludeId: walletId))
        : null;
    final amount = SakuFormatters.parseRupiahInput(_amountCtrl.text);
    final discount = _selectedType == TransactionType.expense
        ? SakuFormatters.parseRupiahInput(_discountCtrl.text)
        : 0.0;
    final adminFee = _selectedType == TransactionType.transfer
        ? SakuFormatters.parseRupiahInput(_adminFeeCtrl.text)
        : 0.0;

    if (walletId == null || amount <= 0) {
      final nominalTitle = switch (_selectedType) {
        TransactionType.transfer => 'Nominal top up perlu diisi',
        TransactionType.income => 'Nominal pemasukan perlu diisi',
        _ => 'Nominal belanja perlu diisi',
      };
      SakuToast.warning(
        context,
        title: amount <= 0 ? nominalTitle : 'Dompet perlu dipilih',
        subtitle: amount <= 0
            ? 'Masukkan nominal lebih dari Rp 0 sebelum menyimpan.'
            : 'Pilih dompet terlebih dahulu.',
      );
      if (amount <= 0) {
        _amountFocusNode.requestFocus();
      }
      return;
    }

    if (_selectedType == TransactionType.transfer &&
        (destWalletId == null || destWalletId == walletId)) {
      SakuToast.warning(
        context,
        title: 'Dompet tujuan top up perlu berbeda',
        subtitle: wallets.length < 2
            ? 'Gunakan mode Isi Saldo jika ingin menambah saldo langsung.'
            : 'Pilih dompet tujuan yang berbeda dari dompet sumber.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final wallet = provider.walletsById[walletId];
      final destWallet = destWalletId != null
          ? provider.walletsById[destWalletId]
          : null;
      final isFromReceipt = !_isManualMode || _scanResult?.imagePath != null;

      final fallbackTitle = switch (_selectedType) {
        TransactionType.transfer =>
          destWallet != null ? 'Top Up ${destWallet.name}' : 'Top Up Saldo',
        TransactionType.income => 'Isi Saldo',
        _ => _isManualMode ? 'Pengeluaran Manual' : 'Struk Belanja',
      };
      final resolvedTitle = _merchantCtrl.text.trim().isEmpty
          ? fallbackTitle
          : _merchantCtrl.text.trim();

      await provider.addTransaction(
        walletId: walletId,
        destinationWalletId:
            _selectedType == TransactionType.transfer ? destWalletId : null,
        title: resolvedTitle,
        merchant: _merchantCtrl.text.trim(),
        categoryId: _selectedType == TransactionType.transfer
            ? 'other_expense'
            : _selectedCategoryId,
        type: _selectedType,
        amount: amount,
        discountAmount: discount,
        note: _noteCtrl.text.trim(),
        occurredAt: _selectedDate,
        isFromReceipt: isFromReceipt,
        receiptItems: _isManualMode || _selectedType != TransactionType.expense
            ? const []
            : (_scanResult?.items ?? const []),
      );

      // Record Top-Up admin fee as a separate fee expense on the source wallet
      // so source decreases by (amount + adminFee) and destination increases by exact amount.
      if (_selectedType == TransactionType.transfer && adminFee > 0) {
        await provider.addTransaction(
          walletId: walletId,
          title: 'Biaya Admin $resolvedTitle',
          merchant: _merchantCtrl.text.trim(),
          categoryId: 'bills',
          type: TransactionType.expense,
          amount: adminFee,
          note: 'Biaya admin top up ke ${destWallet?.name ?? 'dompet'}',
          occurredAt: _selectedDate,
          isFromReceipt: isFromReceipt,
        );
      }

      if (_selectedType == TransactionType.expense &&
          _activeDraft?.plannedPurchaseId != null) {
        await provider.markPlannedPurchaseStatus(
          _activeDraft!.plannedPurchaseId!,
          PlannedPurchaseStatus.bought,
        );
      }
      if (isFromReceipt) {
        ProductAnalytics.instance.log(
          ProductEvent.receiptScanCompleted(
            outcome: AnalyticsOutcome.success,
            elapsed: const Duration(seconds: 15),
          ),
        );
      }

      if (!mounted) return;

      final String overlayTitle;
      final String overlaySubtitle;
      final bool isPositiveOverlay;

      if (_selectedType == TransactionType.transfer) {
        final adminSuffix = adminFee > 0
            ? ' (Admin ${SakuFormatters.compactRupiah(adminFee)})'
            : '';
        overlayTitle = 'Top Up Berhasil';
        overlaySubtitle =
            '${wallet?.name ?? ''} → ${destWallet?.name ?? ''}$adminSuffix';
        isPositiveOverlay = true;
      } else if (_selectedType == TransactionType.income) {
        overlayTitle = 'Saldo Berhasil Ditambahkan';
        overlaySubtitle = '$resolvedTitle - ${wallet?.name ?? ''}';
        isPositiveOverlay = true;
      } else {
        final discountSuffix = discount > 0
            ? ' - Hemat ${SakuFormatters.compactRupiah(discount)}'
            : '';
        overlayTitle = _isManualMode
            ? 'Pengeluaran Tercatat'
            : 'Struk Berhasil Dicatat';
        overlaySubtitle =
            '$resolvedTitle - ${wallet?.name ?? ''}$discountSuffix';
        isPositiveOverlay = false;
      }

      await SuccessConfirmationOverlay.show(
        context,
        amount: amount,
        isPositive: isPositiveOverlay,
        title: overlayTitle,
        subtitle: overlaySubtitle,
      );
      if (!mounted) return;
      setState(() {
        _scanResult = null;
        _activeDraft = null;
        _isManualMode = false;
        _detectionFailed = false;
        _failedScanAttempts = 0;
        _selectedType = TransactionType.expense;
        _selectedDestinationWalletId = null;
        _merchantCtrl.clear();
        _amountCtrl.clear();
        _discountCtrl.clear();
        _adminFeeCtrl.clear();
        _noteCtrl.clear();
      });
      widget.onSaved?.call();
    } on SaveFailure catch (failure) {
      if (!mounted) return;
      SakuToast.warning(
        context,
        title: 'Belum tersimpan',
        subtitle: failure.message,
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_analyzingImagePath != null) {
      return ReceiptScanAnalyzerOverlay(
        imagePath: _analyzingImagePath,
        isCompleting: _isCompletingScan,
        statusLabel: _isScanSlow ? 'Sebentar lagi...' : 'Memindai struk...',
        onWipeComplete: _finishScanWipe,
        onCancel: _cancelAnalyzing,
      );
    }
    if (_scanResult != null) {
      return _buildReviewView(context);
    }
    return _buildLiveCameraView(context);
  }

  Widget _buildLiveCameraView(BuildContext context) {
    final isCameraReady =
        _cameraState == _CameraViewState.ready &&
        (kIsWeb
            ? _isWebCameraReady
            : (_cameraController != null &&
                  _cameraController!.value.isInitialized));
    final showFlashButton =
        !AppPlatform.isWeb || (isCameraReady && _webSupportsTorch);

    return ColoredBox(
      color: const Color(0xFF0C0F13),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              // 1. Live full-bleed camera feed or dark fallback backdrop
              if (isCameraReady)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _handleTapToFocus(d, constraints),
                  child: kIsWeb
                      ? const WebCameraPreview()
                      : _buildCameraFeed(_cameraController!),
                )
              else
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF14181F),
                        Color(0xFF0B0E12),
                        Color(0xFF080A0D),
                      ],
                    ),
                  ),
                ),

              // 2. Receipt framing guide & lime brackets
              CameraViewfinderOverlay(
                isScanning: _isScanning,
                showGuidePill: isCameraReady,
              ),

              // 3. Tap-to-focus indicator reticle
              if (_focusPoint != null)
                Positioned(
                  left: _focusPoint!.dx - 24,
                  top: _focusPoint!.dy - 24,
                  child: IgnorePointer(
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.88),
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
                ),

              // 4. Non-ready camera state card (initializing / permission / fallback)
              if (!isCameraReady && !_isScanning)
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(38, 112, 38, 152),
                    child: Center(
                      child: SingleChildScrollView(
                        child: _buildCameraFallbackCard(),
                      ),
                    ),
                  ),
                ),

              // 5. Minimalist top gradient + balanced header bar
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.54),
                        Colors.black.withValues(alpha: 0.16),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Tooltip(
                                message: 'Kembali',
                                child: Semantics(
                                  button: true,
                                  label: 'Kembali',
                                  child: BouncyTap(
                                    onTap: () {
                                      if (widget.onBack != null) {
                                        widget.onBack!();
                                      } else {
                                        Navigator.of(context).maybePop();
                                      }
                                    },
                                    child: Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.10,
                                        ),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.14,
                                          ),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.arrow_back_rounded,
                                        size: 19,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const Expanded(
                                child: Text(
                                  'AI Scan Struk',
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                              // Di web lampu kilat hanya tampil bila kamera browser mendukung torch.
                              if (!showFlashButton)
                                const SizedBox(width: 38, height: 38)
                              else
                                Tooltip(
                                  message: _flashMode == FlashMode.torch
                                      ? 'Matikan lampu kilat'
                                      : 'Nyalakan lampu kilat',
                                  child: BouncyTap(
                                    onTap: isCameraReady ? _toggleFlash : null,
                                    child: Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: _flashMode == FlashMode.torch
                                            ? SakuColors.lime
                                            : Colors.white.withValues(
                                                alpha: 0.10,
                                              ),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: _flashMode == FlashMode.torch
                                              ? Colors.transparent
                                              : Colors.white.withValues(
                                                  alpha: 0.14,
                                                ),
                                        ),
                                      ),
                                      child: Icon(
                                        _flashMode == FlashMode.torch
                                            ? Icons.flash_on_rounded
                                            : Icons.flash_off_rounded,
                                        size: 18,
                                        color: _flashMode == FlashMode.torch
                                            ? SakuColors.onRupi
                                            : isCameraReady
                                            ? Colors.white
                                            : Colors.white38,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (_activeDraft != null) ...[
                            const SizedBox(height: 10),
                            _buildDraftBanner(darkSurface: true),
                          ],
                          if (_statusMessage != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: SakuColors.warning.withValues(
                                  alpha: 0.94,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.info_outline_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _statusMessage!,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () => setState(
                                          () => _statusMessage = null,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          size: 16,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: GestureDetector(
                                      onTap: () => _enterManualMode(),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: const Text(
                                          'Input Manual',
                                          style: TextStyle(
                                            color: SakuColors.ink,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 6. Brief shutter flash feedback while hardware captures frame
              if (_isCapturing)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                ),

              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.74),
                        Colors.black.withValues(alpha: 0.34),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Expanded(child: SizedBox.shrink()),
                          Tooltip(
                            message: 'Ambil Foto Struk',
                            child: Semantics(
                              button: true,
                              label: 'Ambil Foto Struk',
                              child: BouncyTap(
                                onTap: _isScanning
                                    ? null
                                    : _captureFromLiveCamera,
                                scaleDown: 0.9,
                                child: Container(
                                  width: 72,
                                  height: 72,
                                  padding: const EdgeInsets.all(4.5),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.28,
                                        ),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: _isScanning
                                          ? SakuColors.lime.withValues(
                                              alpha: 0.5,
                                            )
                                          : SakuColors.lime,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: _CameraActionButton(
                                icon: Icons.photo_library_outlined,
                                label: 'Galeri',
                                tooltip: 'Pilih foto struk dari Galeri',
                                onTap: _isScanning
                                    ? null
                                    : () =>
                                          _scanFromDevice(ImageSource.gallery),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCameraFeed(CameraController controller) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return CameraPreview(controller);
    }

    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final previewWidth = isLandscape ? previewSize.width : previewSize.height;
    final previewHeight = isLandscape ? previewSize.height : previewSize.width;

    return SizedBox.expand(
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: previewWidth,
            height: previewHeight,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraFallbackCard() {
    if (_cameraState == _CameraViewState.initializing) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 12),
          Text(
            'Menyiapkan kamera...',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    final isDenied = _cameraState == _CameraViewState.permissionDenied;
    final isWeb = AppPlatform.isWeb;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isDenied
                  ? Icons.no_photography_rounded
                  : isWeb
                  ? Icons.receipt_long_rounded
                  : Icons.photo_library_outlined,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isDenied
                ? 'Izin Kamera Diperlukan'
                : isWeb
                ? 'Foto strukmu'
                : 'Kamera Tidak Tersedia',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isDenied
                ? 'Izinkan akses kamera untuk memotret struk langsung, atau pilih foto dari Galeri.'
                : isWeb
                ? 'Letakkan di tempat terang, lalu foto seluruh kertasnya. Fotonya dibaca di perangkat ini dan tidak dikirim ke mana-mana.'
                : 'Pilih foto struk dari Galeri untuk dipindai otomatis, atau catat manual.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isDenied)
                PillButton(
                  label: 'Coba Lagi',
                  icon: Icons.refresh_rounded,
                  variant: PillButtonVariant.light,
                  compact: true,
                  onPressed: _initLiveCamera,
                ),
              if (isWeb)
                PillButton(
                  label: 'Ambil Foto',
                  icon: Icons.photo_camera_rounded,
                  variant: PillButtonVariant.lime,
                  compact: true,
                  onPressed: () => _scanFromDevice(ImageSource.camera),
                ),
              PillButton(
                label: 'Pilih Galeri',
                icon: Icons.photo_library_rounded,
                variant: PillButtonVariant.light,
                compact: true,
                onPressed: () => _scanFromDevice(ImageSource.gallery),
              ),
              PillButton(
                label: 'Input Manual',
                icon: Icons.edit_note_rounded,
                variant: PillButtonVariant.light,
                compact: true,
                onPressed: () => _enterManualMode(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDraftBanner({required bool darkSurface}) {
    // Di atas kamera, kuningnya hampir penuh. Di halaman biasa kuningnya
    // tembus pandang, jadi teksnya mengikuti tema.
    final foreground = darkSurface ? SakuColors.onRupi : SakuColors.ink;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: darkSurface
            ? SakuColors.lime.withValues(alpha: 0.92)
            : SakuColors.lime.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.science_outlined, size: 17, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _activeDraft!.title.isNotEmpty
                  ? 'Melanjutkan dari Coba Dulu: ${_activeDraft!.title}'
                  : 'Melanjutkan rencana belanja dari Coba Dulu',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _activeDraft = null),
            icon: Icon(Icons.close_rounded, size: 17, color: foreground),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewView(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final wallets = provider.wallets;
    final activeWalletId =
        _selectedWalletId ?? (wallets.isNotEmpty ? wallets.first.id : null);
    final destinationWalletId = _selectedType == TransactionType.transfer
        ? (_selectedDestinationWalletId ??
              _pickDestinationWalletId(wallets, excludeId: activeWalletId))
        : null;

    return ReceiptReviewView(
      result: _scanResult!,
      merchantController: _merchantCtrl,
      amountController: _amountCtrl,
      discountController: _discountCtrl,
      adminFeeController: _adminFeeCtrl,
      noteController: _noteCtrl,
      amountFocusNode: _amountFocusNode,
      selectedDate: _selectedDate,
      selectedType: _selectedType,
      selectedCategoryId: _selectedCategoryId,
      wallets: provider.recordWallets,
      activeWalletId: activeWalletId,
      destinationWalletId: destinationWalletId,
      isScanning: _isScanning,
      isSaving: _isSaving,
      isManualMode: _isManualMode,
      detectionFailed: _detectionFailed,
      failedScanAttempts: _failedScanAttempts,
      animateEntrance: _animateReviewReveal,
      showScanSuccessConfetti: _showScanSuccessConfetti,
      revealEpoch: _reviewRevealEpoch,
      statusMessage: _statusMessage,
      draftBanner: _activeDraft != null
          ? _buildDraftBanner(darkSurface: false)
          : null,
      onSwitchToManual: () => _enterManualMode(keepPhoto: true),
      onRetake: _retakePhoto,
      onPickGallery: () => _scanFromDevice(ImageSource.gallery),
      onPickDate: _pickDate,
      onSelectType: _handleTypeChanged,
      onSelectCategory: (id) => setState(() => _selectedCategoryId = id),
      onSelectWallet: _handleSelectSourceWallet,
      onSelectDestinationWallet: _handleSelectDestinationWallet,
      onDiscountChanged: () => setState(() {}),
      onAdminFeeChanged: () => setState(() {}),
      onSave: _saveScannedTransaction,
    );
  }
}

class _CameraActionButton extends StatelessWidget {
  const _CameraActionButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: label,
        child: BouncyTap(
          onTap: onTap,
          scaleDown: 0.9,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Icon(
                  icon,
                  size: 21,
                  color: onTap == null ? Colors.white38 : Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: onTap == null
                      ? Colors.white38
                      : Colors.white.withValues(alpha: 0.86),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
