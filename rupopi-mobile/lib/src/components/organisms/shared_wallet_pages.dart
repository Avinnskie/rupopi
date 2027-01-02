import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/feature_environment.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/shared_wallet_report.dart';

import '../../data/category_catalog.dart';
import '../../data/cloud_sender.dart';
import '../../data/shared_wallet_model.dart';
import '../../data/transaction_model.dart';
import '../../data/user_profile_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/auth_provider.dart';
import '../providers/feature_flag_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/shared_wallet_provider.dart';
import 'shared_wallet_forms.dart';
import 'transaction_calculator_page.dart';
import 'transaction_detail_page.dart';

/// Warna tetap tiap orang, mengikuti urutan masuknya. Urutannya sudah diuji
/// supaya warna yang bersebelahan tetap beda untuk yang buta warna.
class MemberColors {
  MemberColors._();

  static const List<Color> _ordered = [
    Color(0xFFE09600),
    Color(0xFF6B4CC4),
    Color(0xFFD8553A),
    Color(0xFF1E88C0),
    Color(0xFFC9579B),
    Color(0xFF1D9258),
    Color(0xFF8C8494),
    Color(0xFF574E5E),
  ];

  static Color of(SharedWalletModel wallet, String uid) {
    final ids = [
      ...wallet.memberIds,
      ...wallet.members.keys.where((id) => !wallet.memberIds.contains(id)),
    ];
    final index = ids.indexOf(uid);
    return _ordered[(index < 0 ? 6 : index) % _ordered.length];
  }
}

const _numberStyle = TextStyle(
  color: SakuColors.ink,
  fontSize: 15,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.2,
  fontFeatures: [FontFeature.tabularFigures()],
);

const _noteStyle = TextStyle(
  color: SakuColors.inkMuted,
  fontSize: 13,
  height: 1.4,
  fontWeight: FontWeight.w500,
  fontFeatures: [FontFeature.tabularFigures()],
);

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      text,
      style: const TextStyle(
        color: SakuColors.ink,
        fontSize: 18,
        height: 1.25,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.35,
      ),
    ),
  );
}

/// Nama anggota, dengan "Kamu" untuk diri sendiri.
String _nameOf(SharedMember member, String? myId) =>
    member.id == myId ? 'Kamu' : member.name;

/// Nama depan saja, untuk kalimat dan baris yang sempit.
String _shortNameOf(SharedMember member, String? myId) =>
    _nameOf(member, myId).trim().split(RegExp(r'\s+')).first;

/// Isi dompet bersama: saldo, perbandingan pengeluaran tiap orang, hemat
/// voucher, dan catatannya.
class SharedWalletPage extends StatefulWidget {
  const SharedWalletPage({super.key, required this.walletId, this.now});

  final String walletId;

  /// Hari ini, bisa diganti saat pengujian.
  final DateTime? now;

  static Future<void> open(BuildContext context, String walletId) =>
      SakuPage.open<void>(context, (_) => SharedWalletPage(walletId: walletId));

  @override
  State<SharedWalletPage> createState() => _SharedWalletPageState();
}

class _SharedWalletPageState extends State<SharedWalletPage> {
  static const _shortList = 6;

  late DateTime _month = _thisMonth;
  bool _showAll = false;

  DateTime get _today => widget.now ?? DateTime.now();
  DateTime get _thisMonth => DateTime(_today.year, _today.month);

  void _shiftMonth(int by) => setState(() {
    _month = DateTime(_month.year, _month.month + by);
    _showAll = false;
  });

  @override
  Widget build(BuildContext context) {
    final shared = context.watch<SharedWalletProvider>();
    final finance = context.watch<FinanceProvider?>();
    final auth = context.watch<AuthProvider?>();
    final flags = context.watch<FeatureFlagProvider?>();
    final tier = auth?.planTier ?? SubscriptionTier.free;
    final expandedAccess = flags != null
        ? flags.access(RupopiFeature.sharedWalletsExpanded, accountTier: tier)
        : RupopiFeatureEnvironment.current.evaluate(
            RupopiFeature.sharedWalletsExpanded,
            tier: tier,
          );
    final wallet = shared.byId(widget.walletId);
    if (wallet == null) {
      if (shared.status == SharedWalletStatus.loading) {
        return const SakuPage(
          title: 'Dompet Bersama',
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
          ),
        );
      }
      return SakuPage(
        title: 'Dompet Bersama',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Column(
            children: [
              const Text(
                'Kamu sudah tidak ada di dompet ini, atau data sedang disinkronkan.',
                textAlign: TextAlign.center,
                style: _noteStyle,
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: shared.reconnect,
                child: const Text('Muat ulang'),
              ),
            ],
          ),
        ),
      );
    }

    final report = SharedWalletReport.from(
      wallet: wallet,
      entries: shared.entriesOf(wallet.id),
      month: _month,
    );
    final visible = _showAll
        ? report.entries
        : report.entries.take(_shortList).toList();
    final showOfflineStrip =
        (finance?.isOffline ?? false) || shared.hasPendingWrites;

    return SakuPage(
      title: wallet.name,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RoundIconButton(
            icon: Icons.sync_rounded,
            label: 'Sinkronkan dompet bersama',
            onTap: shared.reconnect,
          ),
          const SizedBox(width: 6),
          RoundIconButton(
            icon: Icons.group_outlined,
            label: 'Anggota',
            onTap: () => SharedMembersPage.open(context, wallet.id),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showOfflineStrip) ...[
            OfflineSyncBanner(
              isOffline: finance?.isOffline ?? false,
              isManualOffline: finance?.isManualOfflineMode ?? false,
              pendingCount: shared.pendingWriteCount,
              isSyncing: finance?.isSyncing ?? false,
              margin: const EdgeInsets.only(bottom: 14),
              onSyncTap: () {
                if (finance != null) {
                  finance.syncNow();
                } else {
                  shared.reconnect();
                }
              },
              onDisableOfflineTap: finance == null
                  ? null
                  : () => finance.setManualOfflineMode(false),
            ),
          ],
          _Balance(wallet: wallet, myId: shared.uid),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'Catat',
                  expand: true,
                  onPressed: () => TransactionCalculatorPage.open(
                    context,
                    initialWalletId: wallet.id,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PillButton(
                  label: 'Setor',
                  variant: PillButtonVariant.light,
                  expand: true,
                  onPressed: () => TransactionCalculatorPage.open(
                    context,
                    initialType: TransactionType.transfer,
                    initialDestinationWalletId: wallet.id,
                  ),
                ),
              ),
            ],
          ),
          if (shared.notice != null) ...[
            const SizedBox(height: 16),
            FormValidationBanner(message: shared.notice),
          ],
          if (wallet.memberIds.length == 1) ...[
            const SizedBox(height: 20),
            _InviteCard(wallet: wallet),
          ],
          if (expandedAccess.isEnvironmentEnabled) ...[
            const SizedBox(height: 16),
            SharedWalletMonitorCard(
              wallet: wallet,
              entries: shared.entriesOf(wallet.id),
              access: expandedAccess,
              now: _today,
              onTopUpAllowance: () => TransactionCalculatorPage.open(
                context,
                initialType: TransactionType.transfer,
                initialDestinationWalletId: wallet.id,
              ),
            ),
          ],
          const SizedBox(height: 18),
          _MonthStepper(
            month: _month,
            onPrevious: _month.isAfter(SharedWalletProvider.oldestMonth(_today))
                ? () => _shiftMonth(-1)
                : null,
            onNext: _month.isBefore(_thisMonth) ? () => _shiftMonth(1) : null,
          ),
          const SizedBox(height: 14),
          if (shared.isLoadingEntries(wallet.id))
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
            )
          else ...[
            _SpendingByPerson(wallet: wallet, report: report, myId: shared.uid),
            if (report.totalSpent > 0) ...[
              const SizedBox(height: 32),
              _VoucherByPerson(
                wallet: wallet,
                report: report,
                myId: shared.uid,
              ),
              const SizedBox(height: 32),
              _CategoryByPerson(wallet: wallet, report: report),
            ],
            if (report.entries.isNotEmpty) ...[
              const SizedBox(height: 32),
              const _Heading('Catatan'),
              _EntryList(wallet: wallet, entries: visible, myId: shared.uid),
              if (visible.length < report.entries.length) ...[
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: () => setState(() => _showAll = true),
                    child: Text('Lihat semua ${report.entries.length} catatan'),
                  ),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance({required this.wallet, required this.myId});

  final SharedWalletModel wallet;
  final String? myId;

  @override
  Widget build(BuildContext context) {
    final names = [for (final m in wallet.activeMembers) _shortNameOf(m, myId)]
      ..sort((a, b) => a == 'Kamu' ? -1 : (b == 'Kamu' ? 1 : 0));
    final who = switch (names.length) {
      1 => 'Baru kamu sendiri',
      2 => '${names[0]} dan ${names[1]}',
      _ => '${names[0]}, ${names[1]}, dan ${names.length - 2} lainnya',
    };
    return Column(
      children: [
        const Text('Saldo bersama', style: _noteStyle),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            SakuFormatters.rupiah(wallet.balance),
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 40,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.6,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          hint: 'Buka daftar anggota',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => SharedMembersPage.open(context, wallet.id),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  MemberAvatars(members: wallet.activeMembers),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      who,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.inkSecondary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Foto anggota yang saling bertumpuk sedikit, paling banyak empat.
class MemberAvatars extends StatelessWidget {
  const MemberAvatars({super.key, required this.members, this.size = 30});

  final List<SharedMember> members;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = members.take(4).toList();
    final step = size * 0.7;
    return SizedBox(
      width: size + step * (shown.length - 1) + 4,
      height: size + 4,
      child: Stack(
        children: [
          for (final (i, member) in shown.indexed)
            Positioned(
              left: i * step,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: SakuColors.surface,
                  shape: BoxShape.circle,
                ),
                child: UserAvatar(
                  displayName: member.name,
                  remotePhotoUrl: member.photoUrl,
                  size: size,
                  subtle: true,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.wallet});

  final SharedWalletModel wallet;

  @override
  Widget build(BuildContext context) => FormGroup(
    children: [
      FormValueRow(
        icon: Icons.person_add_alt_1_outlined,
        label: 'Belum ada yang bergabung',
        value: 'Undang orang ke dompet ini',
        onTap: () => SharedInvitePage.open(context, wallet.id),
      ),
    ],
  );
}

class _MonthStepper extends StatelessWidget {
  const _MonthStepper({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Bulan sebelumnya',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: onPrevious,
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Expanded(
        child: Text(
          SakuFormatters.monthLongLabel(month),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: SakuColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.25,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Bulan berikutnya',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: onNext,
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ],
  );
}

/// Batang yang dibagi per orang, dengan celah tipis di antaranya.
class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.parts, this.height = 18});

  final List<(Color, double)> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final visible = parts.where((p) => p.$2 > 0).toList();
    final total = visible.fold(0.0, (sum, p) => sum + p.$2);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Row(
          children: [
            for (final (i, (color, value)) in visible.indexed) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                flex: (value / total * 1000).round().clamp(12, 1000),
                child: Container(height: height, color: color),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Perbandingan pengeluaran tiap orang.
class _SpendingByPerson extends StatelessWidget {
  const _SpendingByPerson({
    required this.wallet,
    required this.report,
    required this.myId,
  });

  final SharedWalletModel wallet;
  final SharedWalletReport report;
  final String? myId;

  String get _headline {
    final spenders = report.members.where((m) => m.spent > 0).toList();
    final first = spenders.first;
    final name = _shortNameOf(first.member, myId);
    if (spenders.length == 1) {
      return 'Semua belanja bulan ini dicatat ${name == 'Kamu' ? 'kamu' : name}';
    }
    if (spenders.length == 2) {
      final gap = first.spent - spenders[1].spent;
      if (gap < 1) return 'Belanja kalian berdua sama besar';
      return '$name belanja ${SakuFormatters.rupiah(gap)} lebih banyak';
    }
    return '$name paling banyak belanja, ${(first.share * 100).round()}%';
  }

  String? get _versusLastMonth {
    final before = report.previousSpent;
    if (before <= 0) return null;
    final gap = report.totalSpent - before;
    final month = SakuFormatters.monthLongName(
      DateTime(report.month.year, report.month.month - 1).month,
    );
    if (gap.abs() < 1) return 'sama dengan $month';
    return '${SakuFormatters.rupiah(gap.abs())} '
        '${gap < 0 ? 'di bawah' : 'di atas'} $month';
  }

  @override
  Widget build(BuildContext context) {
    if (report.totalSpent <= 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 26),
        child: Text(
          'Belum ada belanja di ${SakuFormatters.monthLongLabel(report.month)}. '
          'Pilih dompet ${wallet.name} saat mencatat atau scan struk.',
          textAlign: TextAlign.center,
          style: _noteStyle,
        ),
      );
    }
    final versus = _versusLastMonth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(_headline),
        _SplitBar(
          parts: [
            for (final m in report.members)
              (MemberColors.of(wallet, m.member.id), m.spent),
          ],
        ),
        const SizedBox(height: 8),
        for (final m in report.members)
          _PersonRow(
            color: MemberColors.of(wallet, m.member.id),
            member: m.member,
            name: _nameOf(m.member, myId),
            detail: m.count == 0
                ? 'Belum mencatat belanja'
                : '${(m.share * 100).round()}%, ${m.count} belanja',
            amount: SakuFormatters.rupiah(m.spent),
            onTap: () => SharedMemberPage.open(
              context,
              walletId: wallet.id,
              memberId: m.member.id,
              month: report.month,
            ),
          ),
        const SizedBox(height: 6),
        Text(
          'Total ${SakuFormatters.rupiah(report.totalSpent)}'
          '${versus == null ? '' : ', $versus'}',
          style: _noteStyle,
        ),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.color,
    required this.member,
    required this.name,
    required this.detail,
    required this.amount,
    required this.onTap,
    this.amountColor = SakuColors.ink,
  });

  final Color color;
  final SharedMember member;
  final String name;
  final String detail;
  final String amount;
  final Color amountColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2.5),
            ),
            child: UserAvatar(
              displayName: member.name,
              remotePhotoUrl: member.photoUrl,
              size: 36,
              subtle: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.hasLeft ? '$name (sudah keluar)' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(detail, style: _noteStyle),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(amount, style: _numberStyle.copyWith(color: amountColor)),
          const SizedBox(width: 2),
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: SakuColors.inkMuted,
          ),
        ],
      ),
    ),
  );
}

/// Siapa hemat berapa dari voucher.
class _VoucherByPerson extends StatelessWidget {
  const _VoucherByPerson({
    required this.wallet,
    required this.report,
    required this.myId,
  });

  final SharedWalletModel wallet;
  final SharedWalletReport report;
  final String? myId;

  @override
  Widget build(BuildContext context) {
    final savers = report.savers;
    if (savers.isEmpty) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading('Hemat voucher'),
          Text(
            'Belum ada voucher bulan ini. Isi potongannya saat mencatat, nanti '
            'kelihatan siapa yang paling hemat.',
            style: _noteStyle,
          ),
        ],
      );
    }
    final original = report.totalSpent + report.totalSaved;
    final percent = (report.totalSaved / original * 100).round().clamp(1, 99);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(
          'Voucher memotong ${SakuFormatters.rupiah(report.totalSaved)}',
        ),
        _SplitBar(
          height: 10,
          parts: [
            for (final m in savers)
              (MemberColors.of(wallet, m.member.id), m.saved),
          ],
        ),
        const SizedBox(height: 6),
        for (final m in savers)
          _PersonRow(
            color: MemberColors.of(wallet, m.member.id),
            member: m.member,
            name: _nameOf(m.member, myId),
            detail: '${m.voucherCount} voucher',
            amount: SakuFormatters.rupiah(m.saved),
            amountColor: SakuColors.positive,
            onTap: () => SharedMemberPage.open(
              context,
              walletId: wallet.id,
              memberId: m.member.id,
              month: report.month,
              onlyVouchers: true,
            ),
          ),
        const SizedBox(height: 6),
        Text(
          'Tanpa voucher, belanjanya ${SakuFormatters.rupiah(original)}. '
          'Jadi lebih murah $percent%.',
          style: _noteStyle,
        ),
      ],
    );
  }
}

/// Kategori terbesar, dibagi menurut siapa yang belanja.
class _CategoryByPerson extends StatelessWidget {
  const _CategoryByPerson({required this.wallet, required this.report});

  final SharedWalletModel wallet;
  final SharedWalletReport report;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Heading('Habis untuk apa'),
      for (final item in report.categories.take(5))
        _CategoryLine(
          categoryId: item.categoryId,
          total: item.total,
          parts: [
            for (final m in report.members)
              (
                MemberColors.of(wallet, m.member.id),
                item.byMember[m.member.id] ?? 0,
              ),
          ],
          fill: item.total / report.categories.first.total,
        ),
    ],
  );
}

class _CategoryLine extends StatelessWidget {
  const _CategoryLine({
    required this.categoryId,
    required this.total,
    required this.parts,
    required this.fill,
  });

  final String categoryId;
  final double total;
  final List<(Color, double)> parts;

  /// Panjang batang dibanding kategori terbesar, 0 sampai 1.
  final double fill;

  @override
  Widget build(BuildContext context) {
    final category = CategoryCatalog.byId(categoryId);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          CategoryAvatar(
            icon: category.icon,
            color: category.color,
            assetPath: category.assetPath,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SakuColors.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(SakuFormatters.rupiah(total), style: _numberStyle),
                  ],
                ),
                const SizedBox(height: 7),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: fill.clamp(0.04, 1),
                    child: _SplitBar(parts: parts, height: 7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryList extends StatelessWidget {
  const _EntryList({
    required this.wallet,
    required this.entries,
    required this.myId,
    this.showAuthor = true,
  });

  final SharedWalletModel wallet;
  final List<SharedEntry> entries;
  final String? myId;

  /// Matikan kalau semua catatannya memang dari satu orang.
  final bool showAuthor;

  Future<void> _delete(BuildContext context, String entryId) async {
    try {
      await context.read<FinanceProvider>().deleteSharedEntry(
        wallet.id,
        entryId,
      );
    } on SaveFailure catch (failure) {
      if (!context.mounted) return;
      SakuToast.warning(
        context,
        title: 'Belum terhapus',
        subtitle: failure.message,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, entry) in entries.indexed) ...[
        if (i > 0)
          const Divider(height: 1, indent: 58, color: SakuColors.border),
        TransactionRow(
          transaction: entry.transaction,
          byline: showAuthor
              ? _shortNameOf(wallet.member(entry.createdBy), myId)
              : null,
          bylineColor: showAuthor
              ? MemberColors.of(wallet, entry.createdBy)
              : null,
          showPlainType: false,
          onTap: () => TransactionDetailPage.open(
            context,
            transaction: entry.transaction,
            walletsById: context.read<FinanceProvider>().walletsById,
            recordedBy: _nameOf(wallet.member(entry.createdBy), myId),
            onDelete:
                context.read<SharedWalletProvider>().canRemove(wallet.id, entry)
                ? (id) => _delete(context, id)
                : null,
          ),
        ),
      ],
    ],
  );
}

/// Satu orang di dompet bersama selama sebulan.
class SharedMemberPage extends StatefulWidget {
  const SharedMemberPage({
    super.key,
    required this.walletId,
    required this.memberId,
    required this.month,
    this.onlyVouchers = false,
  });

  final String walletId;
  final String memberId;
  final DateTime month;
  final bool onlyVouchers;

  static Future<void> open(
    BuildContext context, {
    required String walletId,
    required String memberId,
    required DateTime month,
    bool onlyVouchers = false,
  }) => SakuPage.open<void>(
    context,
    (_) => SharedMemberPage(
      walletId: walletId,
      memberId: memberId,
      month: month,
      onlyVouchers: onlyVouchers,
    ),
  );

  @override
  State<SharedMemberPage> createState() => _SharedMemberPageState();
}

class _SharedMemberPageState extends State<SharedMemberPage> {
  late bool _onlyVouchers = widget.onlyVouchers;

  @override
  Widget build(BuildContext context) {
    final shared = context.watch<SharedWalletProvider>();
    final wallet = shared.byId(widget.walletId);
    if (wallet == null) {
      return const SakuPage(title: 'Anggota', child: SizedBox.shrink());
    }
    if (shared.isLoadingEntries(wallet.id)) {
      return const SakuPage(
        title: 'Anggota',
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final report = SharedWalletReport.from(
      wallet: wallet,
      entries: shared.entriesOf(wallet.id),
      month: widget.month,
    );
    final member = wallet.member(widget.memberId);
    final data = report.members
        .where((m) => m.member.id == widget.memberId)
        .firstOrNull;
    final color = MemberColors.of(wallet, widget.memberId);
    final mine = [
      for (final e in report.entries)
        if (e.createdBy == widget.memberId) e,
    ];
    final listed = _onlyVouchers
        ? mine.where((e) => e.transaction.discountAmount > 0).toList()
        : mine;
    final categories = [
      for (final c in report.categories)
        if ((c.byMember[widget.memberId] ?? 0) > 0)
          (c.categoryId, c.byMember[widget.memberId]!),
    ]..sort((a, b) => b.$2.compareTo(a.$2));

    return SakuPage(
      title: _nameOf(member, shared.uid),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${wallet.name}, ${SakuFormatters.monthLongLabel(widget.month)}',
            textAlign: TextAlign.center,
            style: _noteStyle,
          ),
          const SizedBox(height: 16),
          FormGroup(
            indent: 16,
            children: [
              DetailRow(
                label: 'Belanja',
                value: SakuFormatters.rupiah(data?.spent ?? 0),
              ),
              DetailRow(
                label: 'Bagian dari total',
                value: '${((data?.share ?? 0) * 100).round()}%',
              ),
              DetailRow(
                label: 'Hemat voucher',
                value: SakuFormatters.rupiah(data?.saved ?? 0),
                valueColor: (data?.saved ?? 0) > 0
                    ? SakuColors.positive
                    : SakuColors.ink,
              ),
              DetailRow(
                label: 'Uang yang disetor',
                value: SakuFormatters.rupiah(data?.deposited ?? 0),
              ),
            ],
          ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: 30),
            const _Heading('Habis untuk apa'),
            for (final (id, amount) in categories.take(5))
              _CategoryLine(
                categoryId: id,
                total: amount,
                parts: [(color, amount)],
                fill: amount / categories.first.$2,
              ),
          ],
          const SizedBox(height: 30),
          const _Heading('Catatan'),
          SegmentedPill<bool>(
            selected: _onlyVouchers,
            onChanged: (next) => setState(() => _onlyVouchers = next),
            items: const [
              (value: false, label: 'Semua'),
              (value: true, label: 'Pakai voucher'),
            ],
          ),
          const SizedBox(height: 8),
          if (listed.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(
                _onlyVouchers
                    ? 'Belum ada belanja pakai voucher bulan ini.'
                    : 'Belum ada catatan bulan ini.',
                textAlign: TextAlign.center,
                style: _noteStyle,
              ),
            )
          else
            _EntryList(
              wallet: wallet,
              entries: listed,
              myId: shared.uid,
              showAuthor: false,
            ),
        ],
      ),
    );
  }
}
