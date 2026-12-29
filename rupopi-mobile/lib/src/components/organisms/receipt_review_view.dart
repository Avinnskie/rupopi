import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/receipt_total_finder.dart';

import '../../data/category_catalog.dart';
import '../../data/receipt_scan_result.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/form_fields.dart';

/// Minimalist, editorial-style receipt review screen with a hero editable
/// amount, compact zoomable receipt strip, hairline grouped details,
/// single-row horizontal selectors, and a sticky save bar.
class ReceiptReviewView extends StatelessWidget {
  const ReceiptReviewView({
    super.key,
    required this.result,
    required this.merchantController,
    required this.amountController,
    required this.discountController,
    this.adminFeeController,
    required this.noteController,
    required this.selectedDate,
    this.selectedType = TransactionType.expense,
    required this.selectedCategoryId,
    required this.wallets,
    required this.activeWalletId,
    this.destinationWalletId,
    required this.isScanning,
    required this.isSaving,
    this.statusMessage,
    this.draftBanner,
    this.amountFocusNode,
    this.isManualMode = false,
    this.detectionFailed = false,
    this.failedScanAttempts = 0,
    this.animateEntrance = false,
    this.showScanSuccessConfetti = false,
    this.revealEpoch = 0,
    this.onSwitchToManual,
    required this.onRetake,
    required this.onPickGallery,
    required this.onPickDate,
    this.onSelectType,
    required this.onSelectCategory,
    required this.onSelectWallet,
    this.onSelectDestinationWallet,
    required this.onDiscountChanged,
    this.onAdminFeeChanged,
    required this.onSave,
  });

  final ReceiptScanResult result;
  final TextEditingController merchantController;
  final TextEditingController amountController;
  final TextEditingController discountController;
  final TextEditingController? adminFeeController;
  final TextEditingController noteController;
  final DateTime selectedDate;
  final TransactionType selectedType;
  final String selectedCategoryId;
  final List<WalletModel> wallets;
  final String? activeWalletId;
  final String? destinationWalletId;
  final bool isScanning;
  final bool isSaving;
  final String? statusMessage;
  final Widget? draftBanner;
  final FocusNode? amountFocusNode;
  final bool isManualMode;
  final bool detectionFailed;
  final int failedScanAttempts;
  final bool animateEntrance;
  final bool showScanSuccessConfetti;
  final int revealEpoch;
  final VoidCallback? onSwitchToManual;
  final VoidCallback onRetake;
  final VoidCallback onPickGallery;
  final VoidCallback onPickDate;
  final ValueChanged<TransactionType>? onSelectType;
  final ValueChanged<String> onSelectCategory;
  final ValueChanged<String> onSelectWallet;
  final ValueChanged<String>? onSelectDestinationWallet;
  final VoidCallback onDiscountChanged;
  final VoidCallback? onAdminFeeChanged;
  final VoidCallback onSave;

  void _openFullReceiptPhoto(BuildContext context, String path) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) {
        return Stack(
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.5,
              child: Center(child: Image.file(File(path), fit: BoxFit.contain)),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: BouncyTap(
                    onTap: () => Navigator.of(ctx).pop(),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage =
        result.imagePath != null && File(result.imagePath!).existsSync();
    final discountValue = SakuFormatters.parseRupiahInput(
      discountController.text,
    );
    final adminFeeValue = adminFeeController != null
        ? SakuFormatters.parseRupiahInput(adminFeeController!.text)
        : 0.0;
    final isTopUp = selectedType == TransactionType.transfer;
    final isIncome = selectedType == TransactionType.income;
    final isExpense = selectedType == TransactionType.expense;

    final sourceWallet = wallets
        .where((w) => w.id == activeWalletId)
        .firstOrNull;
    final destWallet = wallets
        .where((w) => w.id == destinationWalletId)
        .firstOrNull;

    final heroLabel = isTopUp
        ? 'Nominal top up'
        : isIncome
            ? 'Total masuk'
            : 'Total belanja';
    final saveButtonLabel = isTopUp
        ? 'Geser untuk top up'
        : isIncome
            ? 'Geser untuk isi saldo'
            : 'Geser untuk simpan';

    final content = SafeArea(
      bottom: false,
      child: Column(
        children: [
            // 1. Minimalist Top App Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(
                children: [
                  _MinimalIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: isManualMode ? 'Kembali ke Kamera' : 'Foto Ulang',
                    onTap: isSaving ? null : onRetake,
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isManualMode ? 'Input Manual' : 'Tinjau Struk',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 1),
                      ],
                    ),
                  ),
                  _MinimalIconButton(
                    icon: Icons.photo_library_outlined,
                    tooltip: 'Pilih dari Galeri',
                    isLoading: isScanning,
                    onTap: (isScanning || isSaving) ? null : onPickGallery,
                  ),
                ],
              ),
            ),

            // 2. Scrollable Minimalist Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (detectionFailed && !isManualMode) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: SakuColors.pastelPeach.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: SakuColors.warning.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: SakuColors.warning.withValues(
                                      alpha: 0.14,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.document_scanner_outlined,
                                    size: 17,
                                    color: SakuColors.warning,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        failedScanAttempts >= 2
                                            ? 'Deteksi AI beberapa kali belum terbaca'
                                            : 'Struk belum terbaca otomatis',
                                        style: const TextStyle(
                                          color: SakuColors.ink,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      const Text(
                                        'Kamu bisa foto ulang dengan pencahayaan lebih jelas, atau lanjutkan isi nominal & detail secara manual.',
                                        style: TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontSize: 12,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: isSaving ? null : onRetake,
                                    icon: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 16,
                                    ),
                                    label: const Text(
                                      'Foto Ulang',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: SakuColors.ink,
                                      backgroundColor: SakuColors.surface,
                                      side: const BorderSide(
                                        color: SakuColors.border,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                if (onSwitchToManual != null) ...[
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: isSaving
                                          ? null
                                          : onSwitchToManual,
                                      icon: const Icon(
                                        Icons.edit_note_rounded,
                                        size: 17,
                                        color: SakuColors.lime,
                                      ),
                                      label: const Text(
                                        'Input Manual',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: SakuColors.inkFill,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                          horizontal: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (statusMessage != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: SakuColors.pastelPeach,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          statusMessage!,
                          style: const TextStyle(
                            color: SakuColors.warning,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (draftBanner != null) ...[
                      draftBanner!,
                      const SizedBox(height: 12),
                    ],

                    // Clean 3-Way Transaction Mode Switcher (Pengeluaran / Top Up / Isi Saldo)
                    if (onSelectType != null) ...[
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: SakuColors.softSurface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          children: const [
                            (TransactionType.expense, 'Pengeluaran'),
                            (TransactionType.transfer, 'Top Up'),
                            (TransactionType.income, 'Isi Saldo'),
                          ].map((option) {
                            final isSel = selectedType == option.$1;
                            return Expanded(
                              child: GestureDetector(
                                onTap: isSaving
                                    ? null
                                    : () {
                                        HapticFeedback.selectionClick();
                                        onSelectType!(option.$1);
                                      },
                                behavior: HitTestBehavior.opaque,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 6,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isSel
                                        ? SakuColors.inkFill
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    option.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isSel
                                          ? Colors.white
                                          : SakuColors.inkSecondary,
                                      fontSize: 12,
                                      fontWeight: isSel
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // Hero Editable Amount
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Column(
                        children: [
                          Text(
                            heroLabel,
                            style: const TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    const Text(
                                      'Rp',
                                      style: TextStyle(
                                        color: SakuColors.inkMuted,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: IntrinsicWidth(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            minWidth: 72,
                                            maxWidth: 232,
                                          ),
                                          child: TextField(
                                            controller: amountController,
                                            focusNode: amountFocusNode,
                                            textAlign: TextAlign.center,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: false,
                                                ),
                                            inputFormatters:
                                                <TextInputFormatter>[
                                                  RupiahInputFormatter(),
                                                ],
                                            style: const TextStyle(
                                              color: SakuColors.ink,
                                              fontSize: 38,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -1.2,
                                              height: 1.1,
                                            ),
                                            decoration: InputDecoration(
                                              hintText: '0',
                                              hintStyle: TextStyle(
                                                color: SakuColors.inkMuted
                                                    .withValues(alpha: 0.45),
                                                fontSize: 38,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -1.2,
                                              ),
                                              isDense: true,
                                              contentPadding: EdgeInsets.zero,
                                              border: InputBorder.none,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Tooltip(
                                message: 'Ubah nominal',
                                child: Semantics(
                                  button: true,
                                  label: 'Ubah nominal',
                                  child: BouncyTap(
                                    onTap: isSaving
                                        ? null
                                        : () {
                                            if (amountFocusNode != null) {
                                              amountFocusNode!.requestFocus();
                                              amountController.selection =
                                                  TextSelection.collapsed(
                                                    offset: amountController
                                                        .text
                                                        .length,
                                                  );
                                            }
                                          },
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: const BoxDecoration(
                                        color: SakuColors.softSurface,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                        color: SakuColors.inkMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (isExpense && !isManualMode && !detectionFailed)
                            _TotalEvidence(
                              result: result,
                              controller: amountController,
                              enabled: !isSaving,
                            ),
                          if (isExpense && discountValue > 0) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: SakuColors.pastelMint.withValues(
                                  alpha: 0.7,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: SakuColors.positive,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Hemat ${SakuFormatters.rupiah(discountValue)} dari voucher',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: SakuColors.positive,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (isTopUp && adminFeeValue > 0) ...[
                            const SizedBox(height: 8),
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: amountController,
                              builder: (_, amtValue, _) {
                                final liveAmount =
                                    SakuFormatters.parseRupiahInput(
                                  amtValue.text,
                                );
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SakuColors.softSurface,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Total bayar ${SakuFormatters.rupiah(liveAmount + adminFeeValue)} (admin ${SakuFormatters.compactRupiah(adminFeeValue)})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: SakuColors.inkSecondary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Compact Zoomable Receipt Photo Strip
                    if (hasImage) ...[
                      InkWell(
                        onTap: () =>
                            _openFullReceiptPhoto(context, result.imagePath!),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: SakuColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: SakuColors.border),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Image.file(
                                    File(result.imagePath!),
                                    fit: BoxFit.cover,
                                    cacheWidth: 240,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Foto Struk',
                                      style: TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(height: 1),
                                    Text(
                                      'Ketuk untuk perbesar',
                                      style: TextStyle(
                                        color: SakuColors.inkMuted,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: isSaving ? null : onRetake,
                                style: TextButton.styleFrom(
                                  foregroundColor: SakuColors.ink,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text(
                                  'Foto ulang',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Clean Hairline Grouped Details Card
                    Container(
                      decoration: BoxDecoration(
                        color: SakuColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: SakuColors.border),
                      ),
                      child: Column(
                        children: [
                          _MinimalFieldRow(
                            icon: isTopUp
                                ? Icons.swap_horiz_rounded
                                : isIncome
                                    ? Icons.south_west_rounded
                                    : Icons.storefront_outlined,
                            label: isTopUp
                                ? 'Judul Top Up'
                                : isIncome
                                    ? 'Sumber Dana'
                                    : 'Merchant',
                            child: TextField(
                              controller: merchantController,
                              style: const TextStyle(
                                color: SakuColors.ink,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                hintText: isTopUp
                                    ? 'Contoh: Top Up DANA - Alfamart'
                                    : isIncome
                                        ? 'Contoh: Top Up / Transfer Masuk'
                                        : 'Nama toko / merchant',
                                hintStyle: const TextStyle(
                                  color: SakuColors.inkMuted,
                                  fontWeight: FontWeight.w400,
                                ),
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                          const Divider(
                            height: 1,
                            indent: 48,
                            color: SakuColors.border,
                          ),
                          InkWell(
                            onTap: onPickDate,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today_outlined,
                                    size: 18,
                                    color: SakuColors.inkMuted,
                                  ),
                                  const SizedBox(width: 14),
                                  const Expanded(
                                    child: Text(
                                      'Tanggal',
                                      style: TextStyle(
                                        color: SakuColors.inkMuted,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    SakuFormatters.shortDate(selectedDate),
                                    style: const TextStyle(
                                      color: SakuColors.ink,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: SakuColors.inkMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (isExpense) ...[
                            const Divider(
                              height: 1,
                              indent: 48,
                              color: SakuColors.border,
                            ),
                            _MinimalFieldRow(
                              icon: Icons.local_offer_outlined,
                              label: 'Hemat Voucher',
                              child: Row(
                                children: [
                                  const Text(
                                    'Rp ',
                                    style: TextStyle(
                                      color: SakuColors.inkMuted,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: discountController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: false,
                                          ),
                                      inputFormatters: <TextInputFormatter>[
                                        RupiahInputFormatter(),
                                      ],
                                      onChanged: (_) => onDiscountChanged(),
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText: '0 (opsional)',
                                        hintStyle: TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else if (isTopUp &&
                              adminFeeController != null) ...[
                            const Divider(
                              height: 1,
                              indent: 48,
                              color: SakuColors.border,
                            ),
                            _MinimalFieldRow(
                              icon: Icons.receipt_outlined,
                              label: 'Biaya Admin',
                              child: Row(
                                children: [
                                  const Text(
                                    'Rp ',
                                    style: TextStyle(
                                      color: SakuColors.inkMuted,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: adminFeeController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: false,
                                          ),
                                      inputFormatters: <TextInputFormatter>[
                                        RupiahInputFormatter(),
                                      ],
                                      onChanged: (_) =>
                                          onAdminFeeChanged?.call(),
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText: '0 (gratis)',
                                        hintStyle: TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const Divider(
                            height: 1,
                            indent: 48,
                            color: SakuColors.border,
                          ),
                          _MinimalFieldRow(
                            icon: Icons.notes_rounded,
                            label: 'Catatan',
                            child: TextField(
                              controller: noteController,
                              style: const TextStyle(
                                color: SakuColors.ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Tambahkan catatan singkat...',
                                hintStyle: TextStyle(
                                  color: SakuColors.inkMuted,
                                  fontWeight: FontWeight.w400,
                                ),
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Minimalist Single-Row Category Selector (Expense / Income only)
                    if (!isTopUp) ...[
                      const _MinimalSectionLabel('Kategori'),
                      const SizedBox(height: 9),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: (isIncome
                                  ? CategoryCatalog.incomeCategories
                                  : CategoryCatalog.expenseCategories
                                      .where((c) => c.id != 'savings_out'))
                              .map((cat) {
                                final isSel = cat.id == selectedCategoryId;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: BouncyTap(
                                    onTap: () => onSelectCategory(cat.id),
                                    scaleDown: 0.94,
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 13,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSel
                                            ? SakuColors.inkFill
                                            : SakuColors.surface,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: isSel
                                              ? SakuColors.ink
                                              : SakuColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        cat.label,
                                        style: TextStyle(
                                          color: isSel
                                              ? Colors.white
                                              : SakuColors.ink,
                                          fontSize: 12.5,
                                          fontWeight: isSel
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              })
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],

                    // Minimalist Single-Row Primary Wallet Selector
                    _MinimalSectionLabel(
                      isTopUp
                          ? 'Dari dompet'
                          : isIncome
                              ? 'Masuk ke'
                              : 'Bayar dari',
                    ),
                    const SizedBox(height: 9),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: wallets.map((w) {
                          final isSel = w.id == activeWalletId;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: BouncyTap(
                              onTap: () => onSelectWallet(w.id),
                              scaleDown: 0.94,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? SakuColors.inkFill
                                      : SakuColors.surface,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isSel
                                        ? SakuColors.ink
                                        : SakuColors.border,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (w.isShared)
                                      Icon(
                                        Icons.groups_rounded,
                                        size: 15,
                                        color: isSel ? SakuColors.lime : SakuColors.ink,
                                        semanticLabel: 'Dompet bersama',
                                      )
                                    else
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: isSel
                                              ? SakuColors.lime
                                              : w.theme.accentColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    const SizedBox(width: 7),
                                    Text(
                                      w.name,
                                      style: TextStyle(
                                        color: isSel
                                            ? Colors.white
                                            : SakuColors.ink,
                                        fontSize: 12.5,
                                        fontWeight: isSel
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    // Destination Wallet Selector (Top Up mode)
                    if (isTopUp && onSelectDestinationWallet != null) ...[
                      const SizedBox(height: 16),
                      const _MinimalSectionLabel('KE DOMPET (TOP UP)'),
                      const SizedBox(height: 9),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: wallets.map((w) {
                            final isSel = w.id == destinationWalletId;
                            final isSameAsSource = w.id == activeWalletId;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: BouncyTap(
                                onTap: () => onSelectDestinationWallet!(w.id),
                                scaleDown: 0.94,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSel
                                        ? SakuColors.inkFill
                                        : SakuColors.surface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: isSel
                                          ? SakuColors.ink
                                          : SakuColors.border,
                                    ),
                                  ),
                                  child: Opacity(
                                    opacity: isSameAsSource && !isSel
                                        ? 0.48
                                        : 1.0,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (w.isShared)
                                          Icon(
                                            Icons.groups_rounded,
                                            size: 15,
                                            color: isSel ? SakuColors.lime : SakuColors.ink,
                                            semanticLabel: 'Dompet bersama',
                                          )
                                        else
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: isSel
                                                  ? SakuColors.lime
                                                  : w.theme.accentColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        const SizedBox(width: 7),
                                        Text(
                                          w.name,
                                          style: TextStyle(
                                            color: isSel
                                                ? Colors.white
                                                : SakuColors.ink,
                                            fontSize: 12.5,
                                            fontWeight: isSel
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      if (sourceWallet != null &&
                          destWallet != null &&
                          sourceWallet.id != destWallet.id)
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: amountController,
                          builder: (_, amtValue, _) {
                            final liveAmount = SakuFormatters.parseRupiahInput(
                              amtValue.text,
                            );
                            if (liveAmount <= 0) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: SakuColors.subtleSurface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: SakuColors.border),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.swap_horiz_rounded,
                                      size: 16,
                                      color: SakuColors.inkSecondary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${sourceWallet.name} (-${SakuFormatters.compactRupiah(liveAmount + adminFeeValue)}) → ${destWallet.name} (+${SakuFormatters.compactRupiah(liveAmount)})',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: SakuColors.inkSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    ],

                    // Optional Detected Line Items
                    if (result.items.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _MinimalSectionLabel(
                        'Rincian item (${result.items.length})',
                      ),
                      const SizedBox(height: 9),
                      Container(
                        decoration: BoxDecoration(
                          color: SakuColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: SakuColors.border),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < result.items.length; i++) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${result.items[i].quantity}× ${result.items[i].name}',
                                        style: const TextStyle(
                                          color: SakuColors.ink,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      SakuFormatters.rupiah(
                                        result.items[i].price,
                                      ),
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (i < result.items.length - 1)
                                const Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: SakuColors.border,
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // 3. Sticky Minimalist Save Footer
            Container(
              decoration: const BoxDecoration(
                color: SakuColors.canvas,
                border: Border(top: BorderSide(color: SakuColors.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  child: SlideToConfirmButton(
                    label: saveButtonLabel,
                    isLoading: isSaving,
                    onConfirmed: onSave,
                  ),
                ),
              ),
            ),
          ],
        ),
    );

    return ColoredBox(
      color: SakuColors.canvas,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (animateEntrance)
            TweenAnimationBuilder<double>(
              key: ValueKey<int>(revealEpoch),
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) {
                return Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, 14 * (1 - value)),
                    child: child,
                  ),
                );
              },
              child: content,
            )
          else
            content,
          if (showScanSuccessConfetti)
            Positioned.fill(
              child: ConfettiBurst(
                key: ValueKey<String>('scan-confetti-$revealEpoch'),
                particleCount: 56,
                duration: const Duration(milliseconds: 2200),
                originFraction: const Offset(0.5, 0.25),
              ),
            ),
        ],
      ),
    );
  }
}

class _MinimalIconButton extends StatelessWidget {
  const _MinimalIconButton({
    required this.icon,
    required this.tooltip,
    this.isLoading = false,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: BouncyTap(
          onTap: onTap,
          scaleDown: 0.9,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: SakuColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: SakuColors.border),
            ),
            child: isLoading
                ? const Center(
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: SakuColors.ink,
                      ),
                    ),
                  )
                : Icon(
                    icon,
                    size: 19,
                    color: onTap == null ? SakuColors.inkMuted : SakuColors.ink,
                  ),
          ),
        ),
      ),
    );
  }
}

class _MinimalFieldRow extends StatelessWidget {
  const _MinimalFieldRow({
    required this.icon,
    required this.label,
    required this.child,
  });

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: SakuColors.inkMuted),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bukti di balik totalnya. Kalau belum terbukti, angka lain dari struk
/// ditawarkan supaya cukup diketuk, bukan diketik ulang.
class _TotalEvidence extends StatelessWidget {
  const _TotalEvidence({
    required this.result,
    required this.controller,
    required this.enabled,
  });

  final ReceiptScanResult result;
  final TextEditingController controller;
  final bool enabled;

  String get _proof => switch (result.totalCheck) {
    ReceiptTotalCheck.matchesChange => 'Cocok dengan uang dan kembaliannya',
    ReceiptTotalCheck.matchesItems =>
      'Cocok dengan jumlah ${result.items.length} barang',
    ReceiptTotalCheck.matchesBreakdown => 'Cocok dengan rincian di struk',
    _ => 'Cocok dengan baris pembayarannya',
  };

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final current = SakuFormatters.parseRupiahInput(value.text);
        if (result.totalCheck.isProven) {
          if (current != result.totalAmount) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 16,
                  color: SakuColors.positive,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    _proof,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: SakuColors.positive,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final read = [result.totalAmount, ...result.alternativeTotals];
        // Nominal yang diketik sendiri tidak perlu disanggah.
        if (!read.contains(current)) return const SizedBox.shrink();
        final choices = read.where((v) => v != current).take(3).toList();
        if (choices.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              const Text(
                'Bukan ini totalnya? Pilih dari struk:',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final choice in choices)
                    ChoicePill(
                      label: SakuFormatters.rupiah(choice),
                      selected: false,
                      onTap: () {
                        if (!enabled) return;
                        HapticFeedback.selectionClick();
                        controller.text = SakuFormatters.formatPlainNumber(
                          choice,
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MinimalSectionLabel extends StatelessWidget {
  const _MinimalSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(
        text,
        style: const TextStyle(
          color: SakuColors.inkSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
