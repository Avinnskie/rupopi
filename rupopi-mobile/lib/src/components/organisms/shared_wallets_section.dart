import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/shared_wallet_model.dart';
import '../../data/wallet_model.dart';
import '../molecules/index.dart';
import '../providers/auth_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/shared_wallet_provider.dart';
import 'shared_wallet_forms.dart';
import 'shared_wallet_pages.dart';

const _titleStyle = TextStyle(
  color: SakuColors.ink,
  fontSize: 18,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.35,
);

/// Dompet bersama yang sudah diikuti, di atas kartu dompet pribadi. Kosong
/// sampai ada yang diikuti.
class SharedWalletsShortcut extends StatelessWidget {
  const SharedWalletsShortcut({super.key});

  @override
  Widget build(BuildContext context) {
    // Tidak terpasang di beberapa layar contoh dan pengujian.
    final wallets = context.watch<SharedWalletProvider?>()?.wallets ?? const [];
    if (wallets.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Dompet bersama', style: _titleStyle),
          const SizedBox(height: 12),
          FormGroup(
            children: [
              for (final wallet in wallets) _SharedWalletRow(wallet: wallet),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ajakan membuat atau bergabung ke dompet bersama, di bawah kartu dompet.
class SharedWalletsSection extends StatelessWidget {
  const SharedWalletsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final shared = context.watch<SharedWalletProvider?>();
    if (shared == null) return const SizedBox.shrink();

    final rows = switch (shared.status) {
      SharedWalletStatus.signedOut => [
        FormValueRow(
          icon: Icons.groups_outlined,
          label: 'Catat bareng pasangan atau teman',
          value: 'Masuk dulu untuk mulai',
          onTap: () => context.read<AuthProvider>().exitGuestToAuth(),
        ),
      ],
      SharedWalletStatus.loading => [
        const Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ),
        ),
      ],
      SharedWalletStatus.unavailable => [
        FormValueRow(
          icon: Icons.cloud_off_outlined,
          label: 'Dompet bersama belum bisa dibuka',
          value: 'Coba lagi',
          onTap: shared.reconnect,
        ),
      ],
      SharedWalletStatus.ready => [
        SettingsRow(
          icon: Icons.add_rounded,
          title: 'Buat dompet bersama',
          onTap: () => SharedWalletFormPage.open(context),
        ),
        SettingsRow(
          icon: Icons.key_rounded,
          title: 'Gabung pakai kode',
          onTap: () => SharedJoinPage.open(context),
        ),
      ],
    };

    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            shared.wallets.isEmpty ? 'Dompet bersama' : 'Tambah dompet bersama',
            style: _titleStyle,
          ),
          const SizedBox(height: 4),
          const Text(
            'Satu saldo, dicatat dari HP masing-masing.',
            style: TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),
          FormGroup(children: rows),
        ],
      ),
    );
  }
}

class _SharedWalletRow extends StatelessWidget {
  const _SharedWalletRow({required this.wallet});

  final SharedWalletModel wallet;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => SharedWalletPage.open(context, wallet.id),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: wallet.theme.gradient),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  wallet.name,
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
                Text(
                  context.watch<FinanceProvider>().isTotalWalletBalanceHidden
                      ? SakuFormatters.hiddenRupiah
                      : SakuFormatters.rupiah(wallet.balance),
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          MemberAvatars(members: wallet.activeMembers, size: 26),
          const SizedBox(width: 4),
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
