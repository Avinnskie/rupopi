import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'entrusted_fund_pages.dart';

/// "Uang Titipan" section inside Perencanaan: earmarks funds held in user's
/// wallets that belong to roommates, group cash, events, or family errands so
/// Safe-to-Spend never accidentally counts them as personal spending money.
class EntrustedFundsSection extends StatelessWidget {
  const EntrustedFundsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final funds = provider.entrustedFunds;
    final walletsById = provider.walletsById;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Uang Titipan',
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            PillButton(
              label: 'Catat Titipan',
              icon: Icons.add_rounded,
              variant: PillButtonVariant.darkSolid,
              compact: true,
              onPressed: () => EntrustedFundFormPage.open(context),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Info banner showing total entrusted held
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: SakuColors.pastelLavender.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  RupopiAssets.featTitipan,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dititipkan Aktif: ${SakuFormatters.rupiah(provider.totalEntrustedHeld)}',
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Tetap tampil di saldo rekening, tapi dikecualikan dari Sisa Aman belanja & statistik pribadi.',
                      style: TextStyle(
                        color: SakuColors.inkSecondary,
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (funds.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
            child: Center(
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      RupopiAssets.featTitipan,
                      width: 54,
                      height: 54,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Belum ada catatan uang titipan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tandai patungan kos, uang kas, dana acara, atau titipan belanja agar tidak tercampur saldo pribadimu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...funds.map(
            (fund) => EntrustedFundCard(
              fund: fund,
              walletName: walletsById[fund.walletId]?.name ?? 'Dompet',
              onRelease: () => EntrustedFundReleasePage.open(context, fund),
              onDelete: () => provider.deleteEntrustedFund(fund.id),
            ),
          ),
      ],
    );
  }
}
