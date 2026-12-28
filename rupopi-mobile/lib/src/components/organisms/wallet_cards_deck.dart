import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'shared_wallets_section.dart';
import 'transaction_calculator_page.dart';
import 'wallet_pages.dart';
import 'wallet_setup_pages.dart';

class WalletCardsDeck extends StatefulWidget {
  const WalletCardsDeck({super.key});

  @override
  State<WalletCardsDeck> createState() => _WalletCardsDeckState();
}

class _WalletCardsDeckState extends State<WalletCardsDeck> {
  final RupiMascotController _rupiCtrl = RupiMascotController();

  WalletType? _filterType;
  String? _highlightedWalletId;
  RupiMood? _overrideMood;
  String? _reactionText;
  Timer? _reactionTimer;
  int _pokeCycleIndex = 0;

  static const _pokeShowcase = <(RupiMood, String)>[
    (RupiMood.wink, 'Hehe geli! Mau atur dompet?'),
    (RupiMood.celebrating, 'Yeay! Semua dompet siap!'),
    (RupiMood.proud, 'Mode sultan aktif nih!'),
    (RupiMood.happy, 'Rupi siap jaga saldomu'),
    (RupiMood.shy, 'Ssst... mode rahasia aktif'),
    (RupiMood.chilly, 'Brrr... dingin banget!'),
    (RupiMood.sleepy, 'Zzz... istirahat sebentar'),
    (RupiMood.cautious, 'Hati-hati jajan hari ini ya'),
  ];

  @override
  void dispose() {
    _reactionTimer?.cancel();
    _rupiCtrl.dispose();
    super.dispose();
  }

  void _triggerReaction(
    RupiMood mood,
    String message, {
    bool jump = true,
    Offset? look,
    Duration duration = const Duration(seconds: 4),
  }) {
    _reactionTimer?.cancel();
    setState(() {
      _overrideMood = mood;
      _reactionText = message;
    });
    if (look != null) {
      _rupiCtrl.setLook(look);
    }
    if (jump) {
      _rupiCtrl.jump();
    } else {
      _rupiCtrl.blink();
    }
    _reactionTimer = Timer(duration, () {
      if (!mounted) return;
      setState(() {
        _overrideMood = null;
        _reactionText = null;
      });
      _rupiCtrl.setLook(Offset.zero);
    });
  }

  void _cycleRupiMood() {
    final (mood, line) = _pokeShowcase[_pokeCycleIndex % _pokeShowcase.length];
    _pokeCycleIndex++;
    _triggerReaction(mood, line, jump: true);
  }

  RupiMood _ambientMood(FinanceProvider provider) {
    if (provider.isTotalWalletBalanceHidden) return RupiMood.shy;
    final wallets = provider.wallets;
    if (wallets.isEmpty) return RupiMood.cautious;
    if (provider.activeWallets.isEmpty) return RupiMood.sleepy;
    if (provider.activeWallets.every((w) => w.isFrozen)) {
      return RupiMood.chilly;
    }
    if (provider.safeToSpendSummary.hasNoBalance) return RupiMood.sleepy;
    if (provider.totalBalance <= 0) return RupiMood.cautious;
    if (provider.totalBalance >= 10000000) return RupiMood.proud;
    return RupiMood.happy;
  }

  String _ambientLine(FinanceProvider provider, RupiMood mood) {
    return switch (mood) {
      RupiMood.shy => 'Ssst, saldo aman rahasia!',
      RupiMood.chilly => 'Semua dompet sedang dibekukan',
      RupiMood.sleepy =>
        provider.activeWallets.isEmpty
            ? 'Semua dompet sedang nonaktif'
            : 'Yuk isi saldonya dulu',
      RupiMood.cautious => 'Yuk isi saldo dompetmu dulu',
      RupiMood.proud => 'Mantap! Dompetmu sehat banget',
      RupiMood.celebrating => 'Dompet makin rapi & siap dipakai',
      RupiMood.wink => 'Ketuk Rupi untuk ganti ekspresi!',
      RupiMood.happy => 'Ketuk Rupi atau kartu untuk interaksi',
    };
  }

  Color _moodTint(RupiMood mood) {
    return switch (mood) {
      RupiMood.shy => SakuColors.pastelPeach,
      RupiMood.chilly => SakuColors.pastelSky,
      RupiMood.sleepy => SakuColors.pastelLavender,
      RupiMood.cautious => SakuColors.pastelLemon,
      RupiMood.proud => SakuColors.limeSoft,
      RupiMood.celebrating => SakuColors.pastelSky,
      RupiMood.wink => SakuColors.limeSoft,
      RupiMood.happy => SakuColors.pastelSky,
    };
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final allWallets = provider.wallets;
    final visibleWallets = _filterType == null
        ? allWallets
        : allWallets.where((w) => w.type == _filterType).toList();

    final ambientMood = _ambientMood(provider);
    final activeMood = provider.isTotalWalletBalanceHidden
        ? (_overrideMood == RupiMood.shy || _overrideMood == null
            ? RupiMood.shy
            : _overrideMood!)
        : (_overrideMood ?? ambientMood);
    final bubbleMessage = _reactionText ?? _ambientLine(provider, activeMood);

    // Compute positive active total for balance share bars & card share badges
    final activePositiveTotal = allWallets
        .where((w) => w.isActive && w.isBalanceKnown && w.balance > 0)
        .fold<double>(0.0, (sum, w) => sum + w.balance);
    final positiveActiveWallets = allWallets
        .where((w) => w.isActive && w.isBalanceKnown && w.balance > 0)
        .toList();

    final totalLabel = provider.safeToSpendSummary.hasNoBalance
        ? WalletModel.unfilledLabel
        : SakuFormatters.rupiah(provider.totalBalance);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 118),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dompet & Kartu',
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Kelola Tunai, Rekening Bank & E-Wallet',
                      style: TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              PillButton(
                label: 'Tambah',
                icon: Icons.add_rounded,
                variant: PillButtonVariant.darkSolid,
                compact: true,
                onPressed: () => _addWallet(),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Luminous Pure-White Hero Card matching Beranda signature design:
          // soft top-right sky/mood radial aura, bold flush-left balance,
          // soft pastel pill, clean bottom-left pills, and big peeking Rupi!
          Container(
            height: 212,
            decoration: BoxDecoration(
              color: SakuColors.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: SakuColors.border, width: 1),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF29222E).withValues(alpha: 0.055),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(27),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  // Top-right luminous sky/mood aura + bottom-right soft mint glow
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(0.95, -0.75),
                            radius: 1.15,
                            colors: [
                              _moodTint(activeMood),
                              _moodTint(activeMood).withValues(alpha: 0.36),
                              const Color(0x00FFFFFF),
                            ],
                            stops: const [0.0, 0.45, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(0.85, 1.05),
                            radius: 0.85,
                            colors: [
                              Color(0x99FFEBC2),
                              Color(0x00FFFFFF),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Big tilted interactive Rupi peeking directly from bottom-right corner!
                  // Placed behind the padded content layer (matching HomeHeroCarousel) so
                  // bottom-left pills never clip while Rupi in bottom-right receives taps cleanly.
                  Positioned(
                    right: -16,
                    bottom: -10,
                    child: Transform.rotate(
                      angle: 0.16,
                      child: RupiInteractiveMascot(
                        width: 148,
                        height: 130,
                        mood: activeMood,
                        isShy: activeMood == RupiMood.shy,
                        isStarry: activeMood == RupiMood.celebrating,
                        controller: _rupiCtrl,
                        onPoke: _cycleRupiMood,
                      ),
                    ),
                  ),

                  // Editorial left-aligned Hero content
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Row: Flush-left Total Saldo Aktif | Flush-right bare eye toggle
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Total Saldo Aktif',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: SakuColors.inkSecondary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SakuColors.positive
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${provider.activeWallets.length}/${allWallets.length}',
                                      style: const TextStyle(
                                        color: SakuColors.positive,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: provider.isTotalWalletBalanceHidden
                                  ? 'Tampilkan semua saldo'
                                  : 'Sembunyikan semua saldo',
                              child: InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  final willHide =
                                      !provider.isTotalWalletBalanceHidden;
                                  provider.toggleAllWalletBalancesHidden();
                                  _triggerReaction(
                                    willHide ? RupiMood.shy : RupiMood.wink,
                                    willHide
                                        ? 'Ssst, semua saldo disembunyikan!'
                                        : 'Sip, semua saldo ditampilkan!',
                                    jump: !willHide,
                                  );
                                },
                                borderRadius: BorderRadius.circular(999),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    provider.isTotalWalletBalanceHidden
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 20,
                                    color: SakuColors.ink,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        // Big crisp flush-left Hero Balance (matching Beranda 31px)
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          layoutBuilder: (currentChild, previousChildren) =>
                              Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              ...previousChildren,
                              ?currentChild,
                            ],
                          ),
                          child: Align(
                            key: ValueKey<String>(
                              provider.isTotalWalletBalanceHidden
                                  ? 'total_hidden'
                                  : 'total_$totalLabel',
                            ),
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                provider.isTotalWalletBalanceHidden
                                    ? 'Rp ******'
                                    : totalLabel,
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 31,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing:
                                      provider.isTotalWalletBalanceHidden
                                          ? 2.0
                                          : -0.9,
                                  height: 1.08,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Soft lavender reaction / entrusted pill right under balance
                        Padding(
                          padding: const EdgeInsets.only(right: 48),
                          child: GestureDetector(
                            onTap: _cycleRupiMood,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeOutCubic,
                              layoutBuilder: (currentChild, previousChildren) =>
                                  Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  ...previousChildren,
                                  ?currentChild,
                                ],
                              ),
                              child: Container(
                                key: ValueKey<String>(
                                  '${activeMood.name}_$bubbleMessage',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xECFBF2E2),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      provider.totalEntrustedHeld > 0 &&
                                              _reactionText == null
                                          ? Icons.handshake_outlined
                                          : Icons.auto_awesome_outlined,
                                      size: 13.5,
                                      color: SakuColors.ink,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        provider.totalEntrustedHeld > 0 &&
                                                _reactionText == null
                                            ? (provider
                                                    .isTotalWalletBalanceHidden
                                                ? 'Termasuk uang titipan Rp ******'
                                                : 'Titipan ${SakuFormatters.compactRupiah(provider.totalEntrustedHeld)} - Pribadi ${SakuFormatters.compactRupiah(provider.totalPersonalBalance)}')
                                            : bubbleMessage,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: SakuColors.ink,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 14,
                                      color: SakuColors.inkSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),

                        // Bottom-left Signature Pill Pair (White Outlined + Dark Ink Solid)
                        Padding(
                          padding: const EdgeInsets.only(right: 68),
                          child: Row(
                            children: [
                              Flexible(
                                child: PillButton(
                                  label: 'Transfer',
                                  icon: Icons.swap_horiz_rounded,
                                  variant: PillButtonVariant.light,
                                  compact: true,
                                  onPressed: () {
                                    _triggerReaction(
                                      RupiMood.celebrating,
                                      'Siap atur transfer dompet!',
                                    );
                                    TransactionCalculatorPage.open(
                                      context,
                                      initialType: TransactionType.transfer,
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: PillButton(
                                  label: activeMood.label,
                                  icon: Icons.mood_rounded,
                                  variant: PillButtonVariant.darkSolid,
                                  compact: true,
                                  onPressed: _cycleRupiMood,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Slim Interactive Wallet Balance Share Bar right below Hero Card
          if (positiveActiveWallets.isNotEmpty &&
              !provider.isTotalWalletBalanceHidden) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 7,
                child: Row(
                  children: [
                    for (var i = 0; i < positiveActiveWallets.length; i++) ...[
                      if (i > 0) const SizedBox(width: 3),
                      Expanded(
                        flex: ((positiveActiveWallets[i].balance /
                                    activePositiveTotal) *
                                1000)
                            .round()
                            .clamp(45, 1000),
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            final w = positiveActiveWallets[i];
                            final share =
                                ((w.balance / activePositiveTotal) * 100)
                                    .round();
                            final isSame = _highlightedWalletId == w.id;
                            setState(() {
                              _highlightedWalletId = isSame ? null : w.id;
                              if (!isSame &&
                                  _filterType != null &&
                                  _filterType != w.type) {
                                _filterType = null;
                              }
                            });
                            if (!isSame) {
                              _triggerReaction(
                                w.isFrozen
                                    ? RupiMood.chilly
                                    : share >= 50
                                        ? RupiMood.proud
                                        : RupiMood.happy,
                                '${w.name} memegang $share% saldomu',
                                look: const Offset(0, 0.7),
                              );
                            }
                          },
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 200),
                            opacity: _highlightedWalletId == null ||
                                    _highlightedWalletId ==
                                        positiveActiveWallets[i].id
                                ? 1.0
                                : 0.32,
                            child: Container(
                              color: positiveActiveWallets[i].isFrozen
                                  ? const Color(0xFF64748B)
                                  : positiveActiveWallets[i].theme.accentColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),

          IncompleteBalanceNote(
            margin: const EdgeInsets.only(bottom: 12),
            isCompact: true,
            unfilled: provider.unfilledWallets.length,
            onTap: () => WalletBalancesPage.open(context),
          ),
          const SharedWalletsShortcut(),

          // Slim Interactive Wallet Type Filter Bar
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _WalletFilterPill(
                  label: 'Semua (${allWallets.length})',
                  selected: _filterType == null,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _filterType = null;
                      _highlightedWalletId = null;
                    });
                  },
                ),
                _WalletFilterPill(
                  label: 'Bank',
                  selected: _filterType == WalletType.bank,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _filterType = WalletType.bank;
                      _highlightedWalletId = null;
                    });
                    _triggerReaction(
                      RupiMood.proud,
                      'Menampilkan rekening bank',
                      jump: false,
                      look: const Offset(0, 0.5),
                    );
                  },
                ),
                _WalletFilterPill(
                  label: 'E-Wallet',
                  selected: _filterType == WalletType.ewallet,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _filterType = WalletType.ewallet;
                      _highlightedWalletId = null;
                    });
                    _triggerReaction(
                      RupiMood.wink,
                      'Menampilkan e-wallet aktif',
                      jump: false,
                      look: const Offset(0, 0.5),
                    );
                  },
                ),
                _WalletFilterPill(
                  label: 'Tunai',
                  selected: _filterType == WalletType.cash,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _filterType = WalletType.cash;
                      _highlightedWalletId = null;
                    });
                    _triggerReaction(
                      RupiMood.happy,
                      'Menampilkan dompet tunai',
                      jump: false,
                      look: const Offset(0, 0.5),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (visibleWallets.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
              decoration: BoxDecoration(
                color: SakuColors.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: SakuColors.border),
              ),
              child: Column(
                children: [
                  const RupiInteractiveMascot(
                    width: 72,
                    height: 62,
                    mood: RupiMood.cautious,
                    enableAutoBlink: false,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Belum ada dompet di kategori ini',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tambah dompet baru atau lihat semua kategori.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            )
          else
            ...visibleWallets.map((wallet) {
              final share = (wallet.isActive &&
                      wallet.isBalanceKnown &&
                      wallet.balance > 0 &&
                      activePositiveTotal > 0)
                  ? ((wallet.balance / activePositiveTotal) * 100).round()
                  : null;
              return DigitalWalletCard(
                wallet: wallet,
                isBalanceHidden: provider.isWalletBalanceHidden(wallet.id),
                isHighlighted: _highlightedWalletId == wallet.id,
                sharePercent: share,
                onToggleBalanceVisibility: () {
                  final willHide = !provider.isWalletBalanceHidden(wallet.id);
                  provider.toggleWalletBalanceHidden(wallet.id);
                  _triggerReaction(
                    willHide ? RupiMood.shy : RupiMood.wink,
                    willHide
                        ? 'Saldo ${wallet.name} disembunyikan'
                        : 'Saldo ${wallet.name} ditampilkan',
                    jump: !willHide,
                  );
                },
                onToggleFreeze: () {
                  final willFreeze = !wallet.isFrozen;
                  unawaited(
                    trySaving(
                      context,
                      () => provider.toggleWalletFreeze(wallet.id),
                    ),
                  );
                  _triggerReaction(
                    willFreeze ? RupiMood.chilly : RupiMood.celebrating,
                    willFreeze
                        ? 'Brrr... ${wallet.name} dibekukan!'
                        : 'Yeay, ${wallet.name} cair lagi!',
                  );
                },
                onToggleActive: (v) {
                  provider.toggleWalletActive(wallet.id, v);
                  _triggerReaction(
                    v ? RupiMood.happy : RupiMood.sleepy,
                    v
                        ? '${wallet.name} aktif kembali!'
                        : 'Zzz... ${wallet.name} dinonaktifkan',
                    jump: v,
                  );
                },
                onTransferTap: () {
                  _triggerReaction(
                    RupiMood.celebrating,
                    'Siap transfer dari ${wallet.name}!',
                    jump: true,
                  );
                  TransactionCalculatorPage.open(
                    context,
                    initialType: TransactionType.transfer,
                    initialWalletId: wallet.id,
                  );
                },
                onDetailsTap: () => WalletDetailPage.open(context, wallet),
                onMascotPoke: (cardMood) {
                  _triggerReaction(
                    RupiMood.wink,
                    'Halo dari Rupi di ${wallet.name}!',
                    jump: true,
                  );
                },
              );
            }),
          const SharedWalletsSection(),
        ],
      ),
    );
  }

  Future<void> _addWallet() async {
    final name = await WalletFormPage.open(context);
    if (name == null || !mounted) return;
    _triggerReaction(RupiMood.celebrating, 'Yeay! $name siap dipakai!');
  }
}

class _WalletFilterPill extends StatelessWidget {
  const _WalletFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: BouncyTap(
        onTap: onTap,
        scaleDown: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? SakuColors.ink : SakuColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? SakuColors.ink : SakuColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : SakuColors.inkSecondary,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
