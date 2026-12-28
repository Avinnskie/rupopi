import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';
import 'package:sakuflow/src/lib/balance_screenshot_parser.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';

import '../../data/user_profile_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../organisms/profile_pages.dart';
import '../organisms/wallet_balance_fields.dart';
import '../organisms/wallet_choice_view.dart';
import '../organisms/wallet_setup_pages.dart';
import '../providers/wallet_setup_controller.dart';

/// Onboarding akun baru: pilih dompet, isi saldonya, lalu dua hal kecil yang
/// membuat hitungannya pas. Setiap langkah boleh dilewati.
class FirstSetupTemplate extends StatefulWidget {
  const FirstSetupTemplate({
    super.key,
    required this.controller,
    required this.initialName,
    required this.asksName,
    required this.isSaving,
    required this.onFinish,
    this.hasGuestNotes = false,
    this.readScreenshots,
  });

  final WalletSetupController controller;

  final String initialName;

  /// Hanya kalau akunnya belum membawa nama sendiri.
  final bool asksName;
  final bool isSaving;
  final Future<void> Function(String? name) onFinish;
  final bool hasGuestNotes;
  final Future<List<BalanceReading>> Function()? readScreenshots;

  @override
  State<FirstSetupTemplate> createState() => _FirstSetupTemplateState();
}

class _FirstSetupTemplateState extends State<FirstSetupTemplate> {
  static const _quickDays = [1, 5, 10, 15, 25, 28];

  late final _name = TextEditingController(text: widget.initialName);
  String? _nameError;
  int _lastStep = 0;
  DateTime? _lastExitAttempt;

  WalletSetupController get _setup => widget.controller;

  /// Semua dompet bisa saja dibatalkan dari halaman saldo, jadi langkahnya
  /// mengikuti isinya.
  WalletSetupStep get _step {
    final draft = _setup.draft;
    if (draft.areWalletsSaved) return WalletSetupStep.preferences;
    final step = WalletSetupStep.values[draft.step.clamp(0, 2)];
    return step == WalletSetupStep.balances && draft.wallets.isEmpty
        ? WalletSetupStep.selection
        : step;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _goTo(WalletSetupStep step) {
    if (widget.isSaving) return;
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    _setup.goTo(step);
  }

  void _next() {
    final draft = _setup.draft;
    switch (_step) {
      case WalletSetupStep.selection:
        ProductAnalytics.instance.log(
          ProductEvent.walletSelectionCompleted(
            walletCount: draft.wallets.length,
          ),
        );
        _goTo(WalletSetupStep.balances);
      case WalletSetupStep.balances:
        ProductAnalytics.instance.log(
          ProductEvent.walletBalanceSetupCompleted(
            walletCount: draft.wallets.length,
            filledCount: draft.filled.length,
          ),
        );
        _goTo(WalletSetupStep.preferences);
      case WalletSetupStep.preferences:
        unawaited(_finish());
    }
  }

  void _skip() {
    ProductAnalytics.instance.log(ProductEvent.walletSetupSkipped(_step));
    if (_step == WalletSetupStep.preferences) {
      unawaited(_finish());
    } else {
      _goTo(WalletSetupStep.preferences);
    }
  }

  Future<void> _finish() async {
    if (widget.isSaving) return;
    final name = widget.asksName ? _name.text.trim() : null;
    final error = name == null ? null : AuthValidators.validateName(name);
    if (error != null) {
      setState(() => _nameError = error);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await widget.onFinish(name);
  }

  /// Null kalau sudah di langkah pertama.
  VoidCallback? get _back {
    final hasWallets = _setup.draft.wallets.isNotEmpty;
    return switch (_step) {
      WalletSetupStep.selection => null,
      WalletSetupStep.balances => () => _goTo(WalletSetupStep.selection),
      // Dompet yang sudah tersimpan tidak dibuka lagi di sini, supaya tidak
      // terlihat bisa diubah padahal sudah jadi.
      WalletSetupStep.preferences =>
        _setup.draft.areWalletsSaved
            ? null
            : () => _goTo(
                hasWallets
                    ? WalletSetupStep.balances
                    : WalletSetupStep.selection,
              ),
    };
  }

  void _handleSystemBack() {
    if (widget.isSaving) return;
    final back = _back;
    if (back != null) return back();

    final now = DateTime.now();
    final last = _lastExitAttempt;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastExitAttempt = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Tekan sekali lagi untuk keluar. Isianmu tersimpan.'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  Future<void> _pickOtherDay() async {
    final day = await MonthDayPage.open(
      context,
      selected: _setup.draft.payday ?? 1,
    );
    if (day != null) _setup.setPayday(day);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _setup,
      builder: (context, _) {
        final step = _step;
        final isForward = step.index >= _lastStep;
        _lastStep = step.index;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _handleSystemBack();
          },
          child: Scaffold(
            backgroundColor: SakuColors.surface,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  SetupTopBar(
                    progress: (step.index + 1) / WalletSetupStep.values.length,
                    onBack: _back,
                    actionLabel: switch (step) {
                      WalletSetupStep.selection => 'Lewati',
                      WalletSetupStep.balances => 'Isi nanti',
                      WalletSetupStep.preferences => 'Lewati',
                    },
                    onAction: widget.isSaving ? null : _skip,
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 300),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: [...previous, ?current],
                      ),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween(
                            begin: Offset(isForward ? 0.06 : -0.06, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: SingleChildScrollView(
                        key: ValueKey(step),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                        child: switch (step) {
                          WalletSetupStep.selection => _buildSelection(),
                          WalletSetupStep.balances => _buildBalances(),
                          WalletSetupStep.preferences => _buildPreferences(),
                        },
                      ),
                    ),
                  ),
                  SakuPageFooter(child: _buildFooter(step)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepTitle(
          title: 'Uangmu ada di mana saja?',
          body: widget.hasGuestNotes
              ? 'Pilih semua yang kamu pakai. Dompet dari mode tamu tidak usah '
                    'dipilih lagi, nanti bisa dipindahkan.'
              : 'Pilih semua yang kamu pakai. Rupopi tidak tersambung ke bank, '
                    'jadi saldonya kamu isi sendiri.',
        ),
        WalletChoiceView(controller: _setup),
      ],
    );
  }

  Widget _buildBalances() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _StepTitle(
          title: 'Isinya berapa sekarang?',
          body:
              'Belum sempat mengecek? Biarkan kosong. Kalau uangnya memang '
              'habis, isi 0.',
        ),
        WalletSetupBalances(
          controller: _setup,
          readScreenshots: widget.readScreenshots,
        ),
      ],
    );
  }

  Widget _buildPreferences() {
    final draft = _setup.draft;
    final isOtherDay =
        draft.payday != null && !_quickDays.contains(draft.payday);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepTitle(
          title: 'Terakhir, biar pas',
          body: draft.areWalletsSaved
              ? 'Dompetmu sudah tersimpan. Tinggal ini saja.'
              : 'Boleh dilewati, dan bisa diubah kapan saja di Profil.',
        ),
        if (widget.asksName) ...[
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.person_outline_rounded,
                label: 'Nama panggilan',
                hint: 'Contoh: Sari',
                controller: _name,
                errorText: _nameError,
                onChanged: () => setState(() => _nameError = null),
                textCapitalization: TextCapitalization.words,
              ),
            ],
          ),
          const SizedBox(height: 26),
        ],
        const FieldLabel('Tanggal gajian atau kiriman rutin'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final day in _quickDays)
              ChoicePill(
                label: 'Tgl $day',
                selected: draft.payday == day,
                onTap: () => _setup.setPayday(day),
              ),
            ChoicePill(
              label: isOtherDay ? 'Tgl ${draft.payday}' : 'Lainnya',
              selected: isOtherDay,
              onTap: _pickOtherDay,
            ),
          ],
        ),
        const SizedBox(height: 28),
        const FieldLabel('Paling ingin dibantu apa?'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final goal in RupopiUsageGoalOption.catalog)
              ChoicePill(
                label: goal.label,
                selected: draft.goals.contains(goal.id),
                onTap: () => _setup.toggleGoal(goal.id),
              ),
          ],
        ),
        const SizedBox(height: 34),
        Center(
          child: RupiInteractiveMascot(
            width: 132,
            height: 116,
            mood: draft.payday != null || draft.goals.isNotEmpty
                ? RupiMood.celebrating
                : RupiMood.happy,
            isStarry: draft.payday != null,
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(WalletSetupStep step) {
    final count = _setup.draft.wallets.length;
    return switch (step) {
      WalletSetupStep.selection => PillButton(
        label: count == 0 ? 'Pilih dompetmu' : 'Lanjut ($count dompet)',
        expand: true,
        onPressed: count == 0 ? null : _next,
      ),
      WalletSetupStep.balances => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KnownBalanceTotal(entries: WalletSetupBalances.entriesOf(_setup)),
          const SizedBox(height: 12),
          PillButton(label: 'Lanjut', expand: true, onPressed: _next),
        ],
      ),
      WalletSetupStep.preferences => PillButton(
        label: widget.isSaving ? 'Menyimpan...' : 'Mulai Pakai Rupopi',
        expand: true,
        isLoading: widget.isSaving,
        onPressed: _next,
      ),
    };
  }
}

class _StepTitle extends StatelessWidget {
  const _StepTitle({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: const TextStyle(
              color: SakuColors.inkSecondary,
              fontSize: 14.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
