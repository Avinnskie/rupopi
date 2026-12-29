import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'savings_goal_pages.dart';

class SavingsGoalsSection extends StatelessWidget {
  const SavingsGoalsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final goals = provider.savingsGoals;
    final totalCollected = provider.totalSavingsCollected;
    final totalTarget = provider.totalSavingsTarget;
    final overallPct = totalTarget > 0
        ? ((totalCollected / totalTarget).clamp(0.0, 1.0) * 100).round()
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Target Menabung',
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (goals.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      'Terkumpul ${SakuFormatters.compactRupiah(totalCollected)} dari ${SakuFormatters.compactRupiah(totalTarget)} ($overallPct%)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            BouncyTap(
              onTap: () => SavingsGoalFormPage.open(context),
              scaleDown: 0.95,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: SakuColors.inkFill,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 15, color: SakuColors.lime),
                    SizedBox(width: 4),
                    Text(
                      'Target Baru',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (goals.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            decoration: BoxDecoration(
              color: SakuColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SakuColors.border),
            ),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    RupopiAssets.featNabung,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Belum ada target',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Mulai sisihkan dana secara rutin untuk tujuanmu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 14),
                PillButton(
                  label: 'Buat Target',
                  icon: Icons.add_rounded,
                  variant: PillButtonVariant.darkSolid,
                  compact: true,
                  onPressed: () => SavingsGoalFormPage.open(context),
                ),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: SakuColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SakuColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < goals.length; i++) ...[
                  SavingsGoalCard(
                    goal: goals[i],
                    embedded: true,
                    onDeposit: () => SavingsDepositPage.open(context, goals[i]),
                    onTap: () => SavingsGoalPage.open(context, goals[i]),
                  ),
                  if (i < goals.length - 1)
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
    );
  }
}
