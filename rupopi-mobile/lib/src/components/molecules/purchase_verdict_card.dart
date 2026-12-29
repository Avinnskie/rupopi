import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/purchase_verdict.dart';

import '../atoms/index.dart';

/// Menjaga "Rp 28.000" dan tanggal tidak terpotong di ujung baris.
String _utuh(String text) => text.replaceAll(' ', '\u00A0');

extension PurchaseVerdictLook on PurchaseVerdict {
  RupiMood get mood => switch (this) {
    PurchaseVerdict.boleh => RupiMood.celebrating,
    PurchaseVerdict.pikirLagi => RupiMood.cautious,
    PurchaseVerdict.cariMurah => RupiMood.wink,
    PurchaseVerdict.tunggu => RupiMood.sleepy,
  };

  /// Latar lembut untuk kartu di dalam aplikasi.
  Color get tint => switch (this) {
    PurchaseVerdict.boleh => SakuColors.pastelSky,
    PurchaseVerdict.pikirLagi => SakuColors.pastelLavender,
    PurchaseVerdict.cariMurah => SakuColors.pastelMint,
    PurchaseVerdict.tunggu => SakuColors.softSurface,
  };

  /// Latar tegas untuk gambar yang dibagikan. Sama di mode terang dan gelap.
  Color get posterColor => switch (this) {
    PurchaseVerdict.boleh => const Color(0xFFAAE8FF),
    PurchaseVerdict.pikirLagi => const Color(0xFF6B4CC4),
    PurchaseVerdict.cariMurah => const Color(0xFF17804C),
    PurchaseVerdict.tunggu => SakuColors.onRupi,
  };

  Color get posterInk =>
      this == PurchaseVerdict.boleh ? SakuColors.onRupi : SakuColors.cream;
}

/// Putusan Rupi di dalam lembar Coba Dulu. Angkanya hanya untuk pengguna.
class PurchaseVerdictCard extends StatelessWidget {
  const PurchaseVerdictCard({
    super.key,
    required this.advice,
    required this.nextAllowanceDate,
    required this.onShare,
  });

  final PurchaseAdvice advice;
  final DateTime nextAllowanceDate;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final short = advice.remaining < 0;
    final date = SakuFormatters.shortDate(nextAllowanceDate);
    final detail = short
        ? 'Kurang ${SakuFormatters.rupiah(-advice.remaining)}'
        : 'Sisa ${SakuFormatters.rupiah(advice.remaining)}';
    final note = switch (advice.verdict) {
      PurchaseVerdict.boleh || PurchaseVerdict.pikirLagi =>
        'Sekitar ${_utuh(SakuFormatters.compactRupiah(advice.remainingPerDay))} per hari sampai ${_utuh(date)}',
      PurchaseVerdict.cariMurah =>
        'Yang masih nyaman sekitar ${_utuh(SakuFormatters.compactRupiah(advice.suggestedPrice))}',
      PurchaseVerdict.tunggu => '${advice.daysUntilAllowance} hari lagi, $date',
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: advice.verdict.tint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -10,
            bottom: -8,
            child: RupiInteractiveMascot(
              key: ValueKey(advice.verdict),
              width: 112,
              height: 98,
              mood: advice.verdict.mood,
              isStarry: advice.verdict == PurchaseVerdict.boleh,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  advice.verdict.title,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 104),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        detail,
                        style: TextStyle(
                          color: short ? SakuColors.danger : SakuColors.ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        note,
                        style: const TextStyle(
                          color: SakuColors.inkSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                BouncyTap(
                  onTap: onShare,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: SakuColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: SakuColors.border),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.ios_share_rounded,
                          size: 15,
                          color: SakuColors.ink,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'Bagikan kata Rupi',
                          style: TextStyle(
                            color: SakuColors.ink,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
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

/// Gambar 4:5 yang dibagikan. Tidak pernah memuat saldo atau sisa aman, dan
/// tidak menampilkan persentase karena bisa dipakai menebak saldo dari harga.
class PurchaseVerdictPoster extends StatelessWidget {
  const PurchaseVerdictPoster({
    super.key,
    required this.verdict,
    required this.line,
    required this.itemTitle,
    this.price,
  });

  static const Size size = Size(360, 450);

  final PurchaseVerdict verdict;
  final String line;
  final String itemTitle;

  /// Null berarti harganya disembunyikan.
  final double? price;

  @override
  Widget build(BuildContext context) {
    final ink = verdict.posterInk;
    final name = itemTitle.trim().isEmpty ? 'ini' : itemTitle.trim();

    return SizedBox.fromSize(
      size: size,
      child: ColoredBox(
        color: verdict.posterColor,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              right: -6,
              bottom: -14,
              child: RupiInteractiveMascot(
                width: 236,
                height: 206,
                mood: verdict.mood,
                isStarry: verdict == PurchaseVerdict.boleh,
                interactive: false,
                enableSound: false,
                enableAutoBlink: false,
              ),
            ),
            Positioned(
              top: 26,
              right: 24,
              left: 64,
              child: Align(
                alignment: Alignment.centerRight,
                child: _QuestionBubble(name: name, price: price),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: 126,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 88,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        _twoLines(verdict),
                        style: TextStyle(
                          color: ink,
                          fontSize: verdict == PurchaseVerdict.boleh ? 76 : 43,
                          height: 1.02,
                          fontWeight: FontWeight.w800,
                          letterSpacing: verdict == PurchaseVerdict.boleh
                              ? -3.4
                              : -1.7,
                          wordSpacing: 4,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    line,
                    maxLines: 2,
                    style: TextStyle(
                      color: ink,
                      fontSize: 16.5,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 24,
              bottom: 22,
              child: Text(
                'Rupopi',
                style: TextStyle(
                  color: ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _twoLines(PurchaseVerdict verdict) => switch (verdict) {
    PurchaseVerdict.boleh => 'Boleh!',
    PurchaseVerdict.pikirLagi => 'Boleh, tapi\npikir lagi',
    PurchaseVerdict.cariMurah => 'Cari yang\nlebih murah',
    PurchaseVerdict.tunggu => 'Tunggu\ngajian',
  };
}

/// Pertanyaan pengguna sebagai gelembung obrolan, supaya orang yang melihat
/// gambarnya tanpa konteks langsung paham.
class _QuestionBubble extends StatelessWidget {
  const _QuestionBubble({required this.name, required this.price});

  final String name;
  final double? price;

  @override
  Widget build(BuildContext context) {
    const strong = TextStyle(fontWeight: FontWeight.w800);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(22),
          topRight: Radius.circular(22),
          bottomLeft: Radius.circular(22),
          bottomRight: Radius.circular(6),
        ),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Boleh beli '),
            TextSpan(text: name, style: strong),
            if (price != null) ...[
              const TextSpan(text: ' '),
              TextSpan(
                text: _utuh(SakuFormatters.rupiah(price!)),
                style: strong,
              ),
            ],
            const TextSpan(text: ' nggak?'),
          ],
        ),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: SakuColors.onRupi,
          fontSize: 16,
          height: 1.35,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}
