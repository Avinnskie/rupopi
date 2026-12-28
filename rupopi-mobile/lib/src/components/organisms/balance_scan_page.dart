import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/balance_scan_service.dart';
import 'package:sakuflow/src/lib/balance_screenshot_parser.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';
import 'wallet_balance_fields.dart';

/// Tombol untuk mengisi saldo dari screenshot. Tidak tampil kalau perangkatnya
/// tidak bisa membaca gambar.
class BalanceScanButton extends StatelessWidget {
  const BalanceScanButton({
    super.key,
    required this.entries,
    required this.onRead,
    this.readScreenshots,
  });

  final List<BalanceEntry> entries;
  final void Function(Map<String, double> balances) onRead;

  /// Pengganti pembaca gambar, untuk tes.
  final Future<List<BalanceReading>> Function()? readScreenshots;

  @override
  Widget build(BuildContext context) {
    if (readScreenshots == null && !BalanceScanService.isSupported) {
      return const SizedBox.shrink();
    }
    return PillButton(
      label: 'Baca dari screenshot',
      icon: Icons.image_search_rounded,
      variant: PillButtonVariant.light,
      expand: true,
      onPressed: () async {
        final balances = await SakuPage.open<Map<String, double>>(
          context,
          (_) => BalanceScanPage(
            entries: entries,
            readScreenshots:
                readScreenshots ?? BalanceScanService().pickAndRead,
          ),
        );
        if (balances != null) onRead(balances);
      },
    );
  }
}

/// Mengusulkan saldo dari screenshot aplikasi bank atau e-wallet. Tidak ada
/// angka yang dipakai sebelum dipastikan pemiliknya.
class BalanceScanPage extends StatefulWidget {
  const BalanceScanPage({
    super.key,
    required this.entries,
    required this.readScreenshots,
  });

  final List<BalanceEntry> entries;
  final Future<List<BalanceReading>> Function() readScreenshots;

  @override
  State<BalanceScanPage> createState() => _BalanceScanPageState();
}

/// Satu screenshot beserta angka dan dompet yang dipilih untuknya.
class _Match {
  _Match(this.reading, this.walletId)
    : amount = TextEditingController(
        // Yang belum meyakinkan tidak langsung diisi, supaya benar-benar
        // dilihat dulu.
        text: reading.isSure
            ? SakuFormatters.formatPlainNumber(reading.candidates.first)
            : '',
      );

  final BalanceReading reading;
  final TextEditingController amount;
  String? walletId;

  double? get value => amount.text.trim().isEmpty
      ? null
      : SakuFormatters.parseRupiahInput(amount.text);

  bool get isReady => walletId != null && value != null;
  bool get isCorrected => value != reading.candidates.firstOrNull;
}

class _BalanceScanPageState extends State<BalanceScanPage> {
  List<_Match> _matches = const [];
  bool _isReading = false;
  bool _isConfirmed = false;

  @override
  void dispose() {
    if (_matches.isNotEmpty && !_isConfirmed) {
      _log(
        _matches.every((m) => m.reading.candidates.isEmpty)
            ? BalanceScanOutcome.unreadable
            : BalanceScanOutcome.cancelled,
      );
    }
    _clear();
    super.dispose();
  }

  void _clear() {
    for (final match in _matches) {
      match.amount.dispose();
    }
  }

  void _log(BalanceScanOutcome outcome) => ProductAnalytics.instance.log(
    ProductEvent.balanceScanCompleted(
      outcome: outcome,
      imageCount: _matches.length,
      readCount: _matches.where((m) => m.reading.candidates.isNotEmpty).length,
    ),
  );

  Future<void> _read() async {
    if (_isReading) return;
    setState(() => _isReading = true);
    var readings = const <BalanceReading>[];
    var hasFailed = false;
    try {
      readings = await widget.readScreenshots();
    } catch (_) {
      hasFailed = true;
    }
    if (!mounted) return;
    setState(() {
      _isReading = false;
      if (readings.isEmpty) return;
      _clear();
      _matches = _pairUp(readings);
    });
    if (hasFailed) {
      SakuToast.warning(
        context,
        title: 'Screenshot belum bisa dibuka',
        subtitle: 'Coba lagi, atau ketik saldonya sendiri.',
      );
    }
  }

  /// Dompet hanya diusulkan kalau namanya cocok dan tidak ada kembarannya.
  List<_Match> _pairUp(List<BalanceReading> readings) {
    final used = <String>{};
    return [
      for (final reading in readings)
        _Match(reading, () {
          final preset = reading.preset;
          final fits = widget.entries.where((e) => e.preset == preset);
          final isAlone = preset != null && fits.length == 1;
          return isAlone && used.add(fits.single.id) ? fits.single.id : null;
        }()),
    ];
  }

  void _assign(_Match match, String walletId) {
    HapticFeedback.selectionClick();
    setState(() {
      final isSame = match.walletId == walletId;
      // Satu dompet hanya dari satu screenshot.
      for (final other in _matches) {
        if (other.walletId == walletId) other.walletId = null;
      }
      match.walletId = isSame ? null : walletId;
    });
  }

  void _confirm() {
    final ready = _matches.where((m) => m.isReady).toList();
    _isConfirmed = true;
    _log(
      ready.any((m) => m.isCorrected)
          ? BalanceScanOutcome.corrected
          : BalanceScanOutcome.confirmed,
    );
    Navigator.of(context).pop({for (final m in ready) m.walletId!: m.value!});
  }

  @override
  Widget build(BuildContext context) {
    final ready = _matches.where((m) => m.isReady).length;
    return SakuPage(
      title: 'Baca dari Screenshot',
      footer: _matches.isEmpty
          ? PillButton(
              label: _isReading ? 'Membaca...' : 'Pilih screenshot',
              icon: Icons.photo_library_outlined,
              expand: true,
              isLoading: _isReading,
              onPressed: _read,
            )
          : PillButton(
              label: ready == 0
                  ? 'Pilih dompet dan angkanya dulu'
                  : 'Sudah kucek, pakai $ready saldo',
              expand: true,
              onPressed: ready == 0 ? null : _confirm,
            ),
      child: _matches.isEmpty ? const _ScanIntro() : _buildMatches(),
    );
  }

  /// Gambarnya tidak ditampilkan lagi, jadi nama aplikasinya ikut disebut.
  String _titleOf(int index, BalanceReading reading) {
    final number = _matches.length == 1 ? '' : ' ${index + 1}';
    final preset = reading.preset;
    return preset == null
        ? 'Screenshot$number'
        : 'Screenshot$number, sepertinya ${preset.label}';
  }

  Widget _buildMatches() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageIntro(
          leading: RupiInteractiveMascot(
            width: 84,
            height: 74,
            mood: RupiMood.cautious,
          ),
          title: 'Cek angkanya dulu, ya',
          subtitle:
              'Rupi bisa salah baca. Samakan dengan aplikasi aslinya sebelum '
              'dipakai.',
        ),
        const SizedBox(height: 22),
        for (final (i, match) in _matches.indexed) ...[
          if (i > 0) const SizedBox(height: 14),
          _MatchCard(
            title: _titleOf(i, match.reading),
            match: match,
            entries: widget.entries,
            onChanged: () => setState(() {}),
            onAssign: (id) => _assign(match, id),
          ),
        ],
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: _isReading ? null : _read,
          icon: const Icon(Icons.photo_library_outlined, size: 18),
          label: const Text('Pilih screenshot lain'),
        ),
      ],
    );
  }
}

class _ScanIntro extends StatelessWidget {
  const _ScanIntro();

  @override
  Widget build(BuildContext context) {
    Widget step(int number, String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '$number',
              style: const TextStyle(
                color: SakuColors.rupiDeep,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        const PageIntro(
          leading: RupiInteractiveMascot(
            width: 104,
            height: 92,
            mood: RupiMood.wink,
          ),
          title: 'Tidak perlu menghafal saldonya',
          subtitle: 'Rupi bantu menyalin angkanya dari screenshot.',
        ),
        const SizedBox(height: 22),
        FormGroup(
          indent: 42,
          children: [
            step(
              1,
              'Buka aplikasi bank atau e-wallet, lalu tampilkan saldonya.',
            ),
            step(2, 'Ambil screenshot. Boleh dari beberapa aplikasi.'),
            step(3, 'Pilih semuanya di sini, lalu cek angkanya.'),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'Gambarnya dibaca di HP ini saja, tidak disimpan dan tidak dikirim '
          'ke mana pun. Tidak semua tampilan bisa terbaca.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: SakuColors.inkMuted,
            fontSize: 13,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({
    required this.title,
    required this.match,
    required this.entries,
    required this.onChanged,
    required this.onAssign,
  });

  final String title;
  final _Match match;
  final List<BalanceEntry> entries;
  final VoidCallback onChanged;
  final ValueChanged<String> onAssign;

  @override
  Widget build(BuildContext context) {
    final reading = match.reading;
    final note = reading.isHidden
        ? 'Saldonya sedang disembunyikan di aplikasinya. Tampilkan dulu, atau '
              'ketik di sini.'
        : reading.candidates.isEmpty
        ? 'Angkanya belum terbaca. Ketik saja di sini.'
        : reading.isSure
        ? null
        : 'Rupi belum yakin. Pilih atau ketik angka yang benar.';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: match.isReady ? SakuColors.ink : SakuColors.border,
          width: match.isReady ? 1.6 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AmountField(
            controller: match.amount,
            label: title,
            helper: note,
            presets: reading.isSure
                ? const []
                : [
                    for (final value in reading.candidates.take(3))
                      (label: SakuFormatters.rupiah(value), value: value),
                  ],
            onChanged: onChanged,
          ),
          const SizedBox(height: 14),
          const FieldLabel('Ini saldo dompet yang mana?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in entries)
                ChoicePill(
                  label: entry.name,
                  dot: entry.color,
                  selected: match.walletId == entry.id,
                  onTap: () => onAssign(entry.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
