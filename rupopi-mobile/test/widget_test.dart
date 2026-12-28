import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/main.dart';
import 'package:sakuflow/src/components/atoms/app_text_field.dart';
import 'package:sakuflow/src/components/atoms/circle_action_button.dart';
import 'package:sakuflow/src/components/atoms/confetti_burst.dart';
import 'package:sakuflow/src/components/atoms/rupi_rive_mascot.dart';
import 'package:sakuflow/src/components/atoms/segmented_pill.dart';
import 'package:sakuflow/src/components/atoms/slide_to_confirm_button.dart';
import 'package:sakuflow/src/components/molecules/budget_progress_card.dart';
import 'package:sakuflow/src/components/molecules/home_hero_carousel.dart';
import 'package:sakuflow/src/components/molecules/insight_progress_chart.dart';
import 'package:sakuflow/src/components/molecules/logging_streak_card.dart';
import 'package:sakuflow/src/components/molecules/receipt_scan_analyzer_overlay.dart';
import 'package:sakuflow/src/components/organisms/floating_nav_dock.dart';
import 'package:sakuflow/src/components/organisms/receipt_review_view.dart';
import 'package:sakuflow/src/components/organisms/success_confirmation_overlay.dart';
import 'package:sakuflow/src/components/organisms/transaction_calculator_page.dart';
import 'package:sakuflow/src/components/organisms/voice_expense_page.dart';
import 'package:sakuflow/src/components/providers/finance_provider.dart';
import 'package:sakuflow/src/components/templates/planning_template.dart';
import 'package:sakuflow/src/data/budget_model.dart';
import 'package:sakuflow/src/data/receipt_scan_result.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/data/wallet_model.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';
import 'package:sakuflow/src/lib/voice_speech_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'RupopiApp renders all 5 tabs, 4 hero slides, and Planning Titipan cleanly at 360x780 with zero overflow',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      // Compact phone viewport (360x780 logical px) to catch any Row overflow
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();

      expect(find.textContaining('Halo,'), findsOneWidget);
      expect(find.byTooltip('Cari transaksi'), findsNothing);
      expect(find.text('Total saldo'), findsOneWidget);
      expect(find.textContaining('Dompet ('), findsOneWidget);
      expect(find.text('Insight'), findsOneWidget);
      expect(find.text('Transaksi'), findsOneWidget);
      expect(find.text('Lihat semua'), findsOneWidget);
      expect(find.text('HARI INI'), findsNothing);
      expect(find.text('Isi Saldo'), findsOneWidget);
      expect(find.text('Catat'), findsOneWidget);
      expect(find.text('Nabung'), findsOneWidget);
      expect(find.text('Lainnya'), findsOneWidget);

      // Verify Beranda quick actions use custom Rupopi Feature IP icons
      final actionButtons = tester
          .widgetList<CircleActionButton>(find.byType(CircleActionButton))
          .toList();
      expect(
        actionButtons
            .firstWhere((b) => b.label == 'Isi Saldo')
            .assetPath,
        RupopiAssets.featIsiSaldo,
      );
      expect(
        actionButtons.firstWhere((b) => b.label == 'Catat').assetPath,
        RupopiAssets.featCatat,
      );
      expect(
        actionButtons.firstWhere((b) => b.label == 'Nabung').assetPath,
        RupopiAssets.featNabung,
      );

      // Verify Rencana navbar item uses piggy bank icon and quick Mic button sits on navbar
      expect(FloatingNavDock.items[1].label, 'Rencana');
      expect(FloatingNavDock.items[1].icon, Icons.savings_outlined);
      expect(FloatingNavDock.items[1].activeIcon, Icons.savings_rounded);
      expect(find.byTooltip('Catat Suara'), findsOneWidget);

      // Tap Lainnya -> opens 08B Semua Menu showcasing all 18 Feature IP icons
      await tester.tap(find.text('Lainnya'));
      await tester.pumpAndSettle();
      expect(find.text('Semua Menu'), findsOneWidget);
      expect(find.text('Transaksi'), findsOneWidget);
      expect(find.text('Perencanaan'), findsOneWidget);
      expect(find.text('Ringkasan & akun'), findsOneWidget);
      expect(find.text('Coba Dulu'), findsOneWidget);
      expect(find.text('Susun Ulang'), findsOneWidget);
      expect(find.text('Pindai struk'), findsOneWidget);
      expect(find.text('Catat suara'), findsOneWidget);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Total saldo'), findsOneWidget);

      // Tap Insight CTA on main hero card -> opens unified Insight page (Statistik + Riwayat)
      await tester.tap(find.text('Insight'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingNavDock), findsNothing);
      expect(find.text('Statistik'), findsOneWidget);
      expect(find.text('Riwayat'), findsOneWidget);
      expect(find.byType(InsightProgressChart), findsOneWidget);
      expect(find.text('Pengeluaran'), findsWidgets);
      expect(find.text('Pemasukan'), findsWidgets);
      expect(find.text('Sisa'), findsWidgets);

      // Tap a figure -> the running line follows that figure
      await tester.tap(find.text('Pemasukan').first);
      await tester.pumpAndSettle();
      expect(find.byType(InsightProgressChart), findsOneWidget);
      await tester.tap(find.text('Pengeluaran').first);
      await tester.pumpAndSettle();

      // Step one month back and forward without leaving the page
      final thisMonth = SakuFormatters.monthLongLabel(DateTime.now());
      expect(find.text(thisMonth), findsWidgets);
      await tester.tap(find.byTooltip('Periode sebelumnya'));
      await tester.pumpAndSettle();
      final now = DateTime.now();
      expect(
        find.text(
          SakuFormatters.monthLongLabel(DateTime(now.year, now.month - 1)),
        ),
        findsWidgets,
      );
      await tester.tap(find.byTooltip('Periode berikutnya'));
      await tester.pumpAndSettle();

      // Pick a period on its own page
      await tester.tap(find.byTooltip('Pilih periode'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih Periode'), findsOneWidget);
      expect(find.text('Dari tanggal sampai tanggal'), findsOneWidget);
      await tester.tap(find.text('7 Hari Terakhir'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih Periode'), findsNothing);
      expect(find.byType(InsightProgressChart), findsOneWidget);

      // Switch to Riwayat and filter Pemasukan -> card MUST stay pinned at the top (never centered)
      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Cari'), findsOneWidget);
      await tester.tap(find.text('Pengeluaran').first);
      await tester.pumpAndSettle();
      final riwayatCardTop = tester.getTopLeft(find.text('Transaksi')).dy;
      expect(riwayatCardTop, lessThan(260));

      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Total saldo'), findsOneWidget);

      // Tap Lihat semua on Beranda history card -> opens Insight directly on Riwayat tab
      await tester.ensureVisible(find.text('Lihat semua'));
      await tester.tap(find.text('Lihat semua'));
      await tester.pumpAndSettle();
      expect(find.text('Insight'), findsOneWidget);
      expect(find.text('Cari'), findsOneWidget);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Total saldo'), findsOneWidget);

      // Swipe hero container across Sisa Aman, Tabungan, and Budget & Tagihan slides
      await tester.ensureVisible(find.byType(PageView));
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sisa Aman'), findsAtLeastNWidgets(1));

      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(find.text('Progress Rencana Tabungan'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(find.text('Budget & Tagihan Bulan Ini'), findsOneWidget);

      // Tap indicator dot to jump back to Saldo slide
      await tester.tap(find.byTooltip('Lihat Saldo'));
      await tester.pumpAndSettle();
      expect(find.text('Total saldo'), findsOneWidget);

      // Rencana tab (verify 4 tabs including Titipan, top-anchored header, per-tab badges, + pinned bottom dock)
      await tester.tap(find.byTooltip('Rencana'));
      await tester.pumpAndSettle();
      expect(find.text('Perencanaan'), findsOneWidget);
      expect(find.textContaining('Peringatan'), findsNothing);
      final perencanaanTop = tester.getTopLeft(find.text('Perencanaan')).dy;
      expect(perencanaanTop, lessThan(40));
      await tester.tap(find.text('Titipan'));
      await tester.pumpAndSettle();
      expect(find.text('Uang Titipan'), findsOneWidget);
      final dockRect = tester.getRect(find.byType(FloatingNavDock));
      expect(dockRect.bottom, greaterThanOrEqualTo(760));

      // Scan AI tab: navbar hidden, top Back button beside title, Foto & Galeri right-aligned
      await tester.tap(find.byTooltip('Scan AI'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingNavDock), findsNothing);
      expect(find.byTooltip('Kembali'), findsOneWidget);
      expect(find.text('AI Scan Struk'), findsOneWidget);
      expect(find.byTooltip('Ambil Foto Struk'), findsOneWidget);
      expect(find.text('Galeri'), findsOneWidget);

      final backRect = tester.getRect(find.byTooltip('Kembali'));
      final titleRect = tester.getRect(find.text('AI Scan Struk'));
      expect(backRect.right, lessThanOrEqualTo(titleRect.left));

      final fotoRect = tester.getRect(find.byTooltip('Ambil Foto Struk'));
      final galeriRect = tester.getRect(
        find.byTooltip('Pilih foto struk dari Galeri'),
      );
      expect(fotoRect.center.dx, closeTo(180.0, 2.0));
      expect(galeriRect.left, greaterThan(fotoRect.right));
      expect(galeriRect.right, greaterThan(310));
      expect(find.byTooltip('Input manual tanpa scan'), findsNothing);
      expect(find.text('Manual'), findsNothing);

      // Tap top Back button to leave Scan AI -> returns to Rencana and restores navbar
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingNavDock), findsOneWidget);
      expect(find.text('Perencanaan'), findsOneWidget);

      // Dompet tab
      await tester.tap(find.byTooltip('Dompet'));
      await tester.pumpAndSettle();
      expect(find.text('Dompet & Kartu'), findsOneWidget);

      // Profil tab (replaces Analitik in bottom navbar, embedded without back arrow)
      await tester.tap(find.byTooltip('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Profil'), findsNWidgets(2));
      expect(find.text('Simpan catatanmu lebih aman'), findsOneWidget);
      expect(find.textContaining('Sinkron'), findsNothing);
      expect(find.textContaining('Cloud'), findsNothing);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SuccessConfirmationOverlay animates confetti and rolling amount',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: SuccessConfirmationOverlay(
            amount: 150000,
            title: 'Pemasukan Tercatat',
            subtitle: 'Gaji - Rekening Utama',
          ),
        ),
      );

      // Mid-launch (before all reveal animations complete): hint MUST stay hidden
      await tester.pump(const Duration(milliseconds: 500));
      final hintFinder = find.text('Tekan dimana saja untuk kembali');
      expect(hintFinder, findsOneWidget);
      final midOpacity = tester.widget<Opacity>(
        find.ancestor(of: hintFinder, matching: find.byType(Opacity)).first,
      );
      expect(midOpacity.opacity, equals(0.0));

      // Advance past full 2400ms 08E Duolingo-style reveal + 520ms hint fade-in
      await tester.pump(const Duration(milliseconds: 1950));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Pemasukan Tercatat'), findsOneWidget);
      expect(hintFinder, findsOneWidget);
      final finalOpacity = tester.widget<Opacity>(
        find.ancestor(of: hintFinder, matching: find.byType(Opacity)).first,
      );
      expect(finalOpacity.opacity, greaterThan(0.6));
      final mascotFinder = find.byType(RupiInteractiveMascot);
      expect(mascotFinder, findsOneWidget);

      // Verify centered horizontally at 360px logical width (center x == 180)
      final checkCenter = tester.getCenter(find.byIcon(Icons.check_rounded));
      final mascotCenter = tester.getCenter(mascotFinder);
      final amountCenter = tester.getCenter(find.text('Rp 150.000'));
      final titleCenter = tester.getCenter(find.text('Pemasukan Tercatat'));
      final subtitleCenter = tester.getCenter(
        find.text('Gaji - Rekening Utama'),
      );
      final closeCenter = tester.getCenter(hintFinder);

      expect(checkCenter.dx, closeTo(180.0, 2.0));
      expect(mascotCenter.dx, closeTo(180.0, 2.0));
      expect(amountCenter.dx, closeTo(180.0, 2.0));
      expect(titleCenter.dx, closeTo(180.0, 2.0));
      expect(subtitleCenter.dx, closeTo(180.0, 2.0));
      expect(closeCenter.dx, closeTo(180.0, 2.0));

      // Tapping Rupi directly after reveal triggers interactive jump (stays on screen)
      await tester.tap(mascotFinder);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Pemasukan Tercatat'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'RupiInteractiveMascot responds to poke-jump and Beranda hide-balance shy mode',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();

      final mascotFinder = find.descendant(
        of: find.byType(HomeHeroCarousel),
        matching: find.byType(RupiInteractiveMascot),
      );
      expect(mascotFinder, findsOneWidget);
      expect(tester.widget<RupiInteractiveMascot>(mascotFinder).isShy, isFalse);

      // Poke Rupi directly -> triggers playful bounce + sparkle without errors
      await tester.tap(mascotFinder);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 900));

      // Toggle balance visibility on hero card -> Rupi enters shy peek-a-boo mode
      await tester.tap(find.byIcon(Icons.visibility_outlined).first);
      await tester.pumpAndSettle();
      expect(tester.widget<RupiInteractiveMascot>(mascotFinder).isShy, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Wallet cards support per-card and master balance hide/unhide toggles',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SakuFlowApp());
      await tester.pumpAndSettle();

      // Switch to Dompet tab
      await tester.tap(find.byTooltip('Dompet'));
      await tester.pumpAndSettle();

      expect(find.text('Dompet & Kartu'), findsOneWidget);
      expect(find.text('Rp ******'), findsNothing);

      // Verify Total Saldo Aktif amount aligns flush-left with its label
      // while the master hide toggle stays pinned to the right.
      final labelRect = tester.getRect(find.text('Total Saldo Aktif'));
      final toggleRect = tester.getRect(
        find.byTooltip('Sembunyikan semua saldo'),
      );
      final totalAmountRect = tester.getRect(find.text('Rp 23.700.000'));
      expect(totalAmountRect.left, closeTo(labelRect.left, 2.0));
      expect(toggleRect.right, greaterThan(300));

      // Hide only the first wallet card balance
      final firstHideBtn = find.byTooltip('Sembunyikan saldo Rekening BCA');
      final fallbackFirstBtn = find.byIcon(Icons.visibility_rounded).first;
      await tester.tap(
        firstHideBtn.evaluate().isNotEmpty ? firstHideBtn : fallbackFirstBtn,
      );
      await tester.pumpAndSettle();

      // Exactly one card should now be hidden
      expect(find.text('Rp ******'), findsOneWidget);

      // Unhide that single card again
      await tester.tap(find.byIcon(Icons.visibility_off_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('Rp ******'), findsNothing);

      // Master hide toggle hides Total Saldo Aktif + all wallet cards
      await tester.tap(find.byTooltip('Sembunyikan semua saldo'));
      await tester.pumpAndSettle();
      expect(find.text('Rp ******'), findsAtLeastNWidgets(4));

      // Master unhide toggle reveals all balances again
      await tester.tap(find.byTooltip('Tampilkan semua saldo'));
      await tester.pumpAndSettle();
      expect(find.text('Rp ******'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppTextField(isCurrency: true) auto-formats 5000000 to 5.000.000',
    (WidgetTester tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppTextField(
              controller: ctrl,
              label: 'Nominal Target (Rp)',
              isCurrency: true,
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), '5000000');
      await tester.pump();
      expect(ctrl.text, '5.000.000');
      expect(find.text('5.000.000'), findsOneWidget);
    },
  );

  testWidgets(
    'System back button walks back through inner states & tab history instead of closing app',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();
      expect(find.text('Total saldo'), findsOneWidget);

      // Beranda -> Rencana -> Dompet -> Profil -> Scan AI
      await tester.tap(find.byTooltip('Rencana'));
      await tester.pumpAndSettle();
      expect(find.text('Perencanaan'), findsOneWidget);

      await tester.tap(find.byTooltip('Dompet'));
      await tester.pumpAndSettle();
      expect(find.text('Dompet & Kartu'), findsOneWidget);

      await tester.tap(find.byTooltip('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Simpan catatanmu lebih aman'), findsOneWidget);

      await tester.tap(find.byTooltip('Scan AI'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Ambil Foto Struk'), findsOneWidget);
      expect(find.byType(FloatingNavDock), findsNothing);

      // Back #1: Scan AI -> Profil (navbar reappears)
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Simpan catatanmu lebih aman'), findsOneWidget);
      expect(find.byType(FloatingNavDock), findsOneWidget);

      // Back #2: Profil -> Dompet
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Dompet & Kartu'), findsOneWidget);

      // Back #3: Dompet -> Rencana
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Perencanaan'), findsOneWidget);

      // Switch to Titipan sub-tab, then Back steps back to Tabungan first
      await tester.tap(find.text('Titipan'));
      await tester.pumpAndSettle();
      expect(find.text('Uang Titipan'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Target Menabung'), findsOneWidget);

      // Back #4: Rencana -> Beranda
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Total saldo'), findsOneWidget);

      // Back #5 on root Beranda: shows double-back exit confirmation SnackBar
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.text('Tekan kembali sekali lagi untuk keluar dari Rupopi'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Minimalist ReceiptReviewView renders hero amount, sticky save CTA, and details with zero overflow at 360x780',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final merchantCtrl = TextEditingController(text: 'Kopi Kenangan');
      final amountCtrl = TextEditingController(text: '93.500');
      final discountCtrl = TextEditingController(text: '15.000');
      final noteCtrl = TextEditingController(text: 'Hemat voucher');
      addTearDown(() {
        merchantCtrl.dispose();
        amountCtrl.dispose();
        discountCtrl.dispose();
        noteCtrl.dispose();
      });

      var saved = false;
      var retaken = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReceiptReviewView(
              result: ReceiptScanResult(
                merchant: 'Kopi Kenangan',
                totalAmount: 93500,
                discountAmount: 15000,
                categoryId: 'food',
                detectedDate: DateTime(2026, 12, 15),
                items: const [
                  ReceiptLineItem(
                    name: 'Kopi Kenangan Mantan',
                    quantity: 1,
                    price: 29000,
                  ),
                ],
                rawText: 'KOPI KENANGAN\nTOTAL 93.500',
                confidence: 0.94,
              ),
              merchantController: merchantCtrl,
              amountController: amountCtrl,
              discountController: discountCtrl,
              noteController: noteCtrl,
              selectedDate: DateTime(2026, 12, 15),
              selectedCategoryId: 'food',
              wallets: const [
                WalletModel(
                  id: 'w1',
                  name: 'Rekening Utama',
                  type: WalletType.bank,
                  accountSuffix: '0001',
                  balance: 1000000,
                  theme: WalletCardTheme.yellow,
                ),
              ],
              activeWalletId: 'w1',
              isScanning: false,
              isSaving: false,
              onRetake: () => retaken = true,
              onPickGallery: () {},
              onPickDate: () {},
              onSelectCategory: (_) {},
              onSelectWallet: (_) {},
              onDiscountChanged: () {},
              onSave: () => saved = true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Tinjau Struk'), findsOneWidget);
      expect(find.text('Total belanja'), findsOneWidget);
      expect(find.text('Hemat Rp 15.000 dari voucher'), findsOneWidget);
      expect(find.text('Kategori'), findsOneWidget);
      expect(find.text('Bayar dari'), findsOneWidget);
      expect(find.text('Geser untuk simpan'), findsOneWidget);
      expect(find.text('Lihat teks mentah OCR'), findsNothing);
      expect(find.text('Salah deteksi? Input manual'), findsNothing);
      expect(find.byTooltip('Ubah nominal'), findsOneWidget);
      final amountFieldRect = tester.getRect(find.byType(TextField).first);
      final pencilRect = tester.getRect(find.byTooltip('Ubah nominal'));
      expect(pencilRect.left, greaterThanOrEqualTo(amountFieldRect.right));

      // Verify sticky slide-to-confirm button stays pinned near bottom of 780px viewport
      final saveRect = tester.getRect(find.byType(SlideToConfirmButton));
      expect(saveRect.bottom, greaterThan(700));

      // Verify hero amount auto-formats live with thousand dots
      await tester.enterText(find.byType(TextField).first, '143500');
      await tester.pump();
      expect(amountCtrl.text, '143.500');

      await tester.drag(
        find.byType(SlideToConfirmButton),
        const Offset(320, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(saved, isTrue);

      await tester.tap(find.byTooltip('Foto Ulang'));
      expect(retaken, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ReceiptReviewView shows failed-detection recovery banner with Foto Ulang and Input Manual fallback',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final merchantCtrl = TextEditingController();
      final amountCtrl = TextEditingController();
      final discountCtrl = TextEditingController();
      final noteCtrl = TextEditingController();
      addTearDown(() {
        merchantCtrl.dispose();
        amountCtrl.dispose();
        discountCtrl.dispose();
        noteCtrl.dispose();
      });

      var switchedManual = false;
      var retaken = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReceiptReviewView(
              result: ReceiptScanResult(
                merchant: 'Struk Belanja',
                totalAmount: 0,
                categoryId: 'groceries',
                detectedDate: DateTime(2026, 12, 17),
                items: const [],
                rawText: '',
                confidence: 0.35,
              ),
              merchantController: merchantCtrl,
              amountController: amountCtrl,
              discountController: discountCtrl,
              noteController: noteCtrl,
              selectedDate: DateTime(2026, 12, 17),
              selectedCategoryId: 'groceries',
              wallets: const [
                WalletModel(
                  id: 'w1',
                  name: 'Rekening Utama',
                  type: WalletType.bank,
                  accountSuffix: '0001',
                  balance: 1000000,
                  theme: WalletCardTheme.yellow,
                ),
              ],
              activeWalletId: 'w1',
              isScanning: false,
              isSaving: false,
              detectionFailed: true,
              failedScanAttempts: 2,
              onSwitchToManual: () => switchedManual = true,
              onRetake: () => retaken = true,
              onPickGallery: () {},
              onPickDate: () {},
              onSelectCategory: (_) {},
              onSelectWallet: (_) {},
              onDiscountChanged: () {},
              onSave: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(
        find.text('Deteksi AI beberapa kali belum terbaca'),
        findsOneWidget,
      );
      expect(find.text('Foto Ulang'), findsOneWidget);
      expect(find.text('Input Manual'), findsOneWidget);

      await tester.tap(find.text('Input Manual'));
      expect(switchedManual, isTrue);

      await tester.tap(find.text('Foto Ulang'));
      expect(retaken, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ReceiptScanAnalyzerOverlay animates ping-pong sweep and right-to-left white wipe reveal at 360x780',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var wiped = false;
      var cancelled = false;
      var completing = false;
      late StateSetter setHostState;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return ReceiptScanAnalyzerOverlay(
                  isCompleting: completing,
                  onWipeComplete: () => wiped = true,
                  onCancel: () => cancelled = true,
                );
              },
            ),
          ),
        ),
      );

      // Pump through zoom-settle entrance and mid-sweep
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('AI Scan Struk'), findsOneWidget);
      expect(find.text('Memindai struk...'), findsOneWidget);
      expect(find.byTooltip('Batalkan pemindaian'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 900));
      expect(wiped, isFalse);

      // Trigger right-to-left white curtain wipe
      setHostState(() => completing = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(wiped, isFalse);

      // Finish 420ms white wipe -> fires onWipeComplete callback
      await tester.pump(const Duration(milliseconds: 260));
      expect(wiped, isTrue);
      expect(cancelled, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ReceiptReviewView reveals digitized receipt with non-blocking ConfettiBurst after scan wipe',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final merchantCtrl = TextEditingController(text: 'MR.D.I.Y.');
      final amountCtrl = TextEditingController(text: '125.000');
      final discountCtrl = TextEditingController();
      final noteCtrl = TextEditingController(text: '6 item terdeteksi');
      addTearDown(() {
        merchantCtrl.dispose();
        amountCtrl.dispose();
        discountCtrl.dispose();
        noteCtrl.dispose();
      });

      var saved = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReceiptReviewView(
              result: ReceiptScanResult(
                merchant: 'MR.D.I.Y.',
                totalAmount: 125000,
                categoryId: 'shopping',
                detectedDate: DateTime(2026, 12, 16),
                items: const [
                  ReceiptLineItem(
                    name: 'Men Sandals 81-5',
                    quantity: 1,
                    price: 62000,
                  ),
                ],
                rawText: 'MR.D.I.Y.\nTotal Incl. PPN Rp 125.000',
                confidence: 0.96,
              ),
              merchantController: merchantCtrl,
              amountController: amountCtrl,
              discountController: discountCtrl,
              noteController: noteCtrl,
              selectedDate: DateTime(2026, 12, 16),
              selectedCategoryId: 'shopping',
              wallets: const [
                WalletModel(
                  id: 'w1',
                  name: 'Rekening Utama',
                  type: WalletType.bank,
                  accountSuffix: '0001',
                  balance: 1000000,
                  theme: WalletCardTheme.yellow,
                ),
              ],
              activeWalletId: 'w1',
              isScanning: false,
              isSaving: false,
              animateEntrance: true,
              showScanSuccessConfetti: true,
              revealEpoch: 1,
              onRetake: () {},
              onPickGallery: () {},
              onPickDate: () {},
              onSelectCategory: (_) {},
              onSelectWallet: (_) {},
              onDiscountChanged: () {},
              onSave: () => saved = true,
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(ConfettiBurst), findsOneWidget);
      expect(find.text('Tinjau Struk'), findsOneWidget);

      // Verify ConfettiBurst is non-blocking so user can slide to save immediately
      await tester.drag(
        find.byType(SlideToConfirmButton),
        const Offset(320, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(saved, isTrue);

      await tester.pump(const Duration(milliseconds: 2200));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Minimalist Isi Saldo, Catat, Nabung, Susun Ulang, and Coba Dulu open as full pages at 360x780 with zero overflow',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();

      // 1. Open Catat (Pengeluaran) -> open WalletPickerPage -> toggle Voucher -> switch Pemasukan & Transfer
      await tester.tap(find.text('Catat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Geser untuk catat'), findsOneWidget);
      expect(find.text('Voucher'), findsOneWidget);
      // Verify category & submit buttons on the page contain no inline Material icons
      expect(
        find.descendant(
          of: find.byType(TransactionCalculatorPage),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(TransactionCalculatorPage),
          matching: find.byIcon(Icons.local_offer_outlined),
        ),
        findsNothing,
      );

      // Tap wallet row -> opens WalletPickerPage as a full page
      await tester.ensureVisible(find.text('Dari dompet'));
      await tester.tap(find.text('Dari dompet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Pilih Dompet'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      await tester.tap(find.text('Dompet Tunai').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Pilih Dompet'), findsNothing);

      await tester.tap(find.text('Voucher'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Hemat Rp'), findsOneWidget);

      await tester.tap(find.text('Pemasukan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Geser untuk isi saldo'), findsOneWidget);

      await tester.tap(find.text('Transfer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Geser untuk transfer'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Open Tujuan Transfer -> source wallet ('Dompet Tunai') excluded, 'Orang Lain' available
      await tester.ensureVisible(find.text('Ke'));
      await tester.tap(find.text('Ke'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Tujuan Transfer'), findsOneWidget);
      expect(find.text('Orang Lain'), findsOneWidget);
      expect(find.text('Kirim ke rekening / e-wallet lain'), findsOneWidget);
      await tester.tap(find.text('Orang Lain'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      // Verify inline recipient field renders cleanly without overflow at 360x780
      expect(find.text('Orang Lain'), findsOneWidget);
      expect(find.text('Nama penerima (opsional)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Fill recipient, note, nominal Rp 100rb and slide to confirm external transfer
      final sheetFields = find.byType(TextField);
      await tester.enterText(sheetFields.first, 'Budi');
      await tester.enterText(sheetFields.at(1), 'Patungan makan');
      await tester.ensureVisible(find.text('Rp 100rb'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Rp 100rb'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.drag(
        find.byType(SlideToConfirmButton),
        const Offset(320, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2600));
      expect(find.text('Transfer Keluar Tercatat'), findsOneWidget);
      expect(find.textContaining('→ Budi'), findsOneWidget);

      // Dismiss confirmation overlay -> verify 'Transfer ke Budi' appears in Beranda
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Transfer ke Budi'), findsOneWidget);

      // 1b. Tap 'Transfer ke Budi' on Beranda -> opens the Transaction Detail page
      await tester.ensureVisible(find.text('Transfer ke Budi'));
      await tester.tap(find.text('Transfer ke Budi'));
      await tester.pumpAndSettle();
      expect(find.text('Dari Dompet'), findsOneWidget);
      expect(find.text('Penerima'), findsOneWidget);
      expect(find.text('Budi'), findsOneWidget);
      expect(find.text('Transfer ke Orang Lain'), findsOneWidget);
      expect(find.text('Patungan makan'), findsOneWidget);
      expect(find.text('Tipe'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Hapus asks first, and Batal keeps the transaction
      await tester.tap(find.text('Hapus Transaksi'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus transaksi ini?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Detail Transaksi'), findsOneWidget);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Transfer ke Budi'), findsOneWidget);

      // 2. Open Lainnya -> Coba Dulu -> type price & see live verdict
      await tester.ensureVisible(find.text('Lainnya'));
      await tester.tap(find.text('Lainnya'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coba Dulu'));
      await tester.pumpAndSettle();
      expect(find.text('Harga barang'), findsOneWidget);
      expect(find.text('Hitungan sisa aman'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '120000');
      await tester.pumpAndSettle();
      expect(find.text('Scan Struk'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Back returns to Semua Menu, where the feature was opened from
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Semua Menu'), findsOneWidget);

      // 3. Susun Ulang -> verify clean grouped layout
      await tester.tap(find.text('Susun Ulang'));
      await tester.pumpAndSettle();
      expect(find.text('Simulasi penyesuaian sebelum disimpan'), findsOneWidget);
      expect(find.text('Kiriman mundur'), findsOneWidget);
      expect(find.text('Biaya mendadak'), findsOneWidget);
      await tester.tap(find.text('+3h'));
      await tester.pumpAndSettle();
      expect(find.text('Simpan Perubahan'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Total saldo'), findsOneWidget);

      // 4. Nabung -> open the Setor page and the Target Baru page
      await tester.tap(find.text('Nabung'));
      await tester.pumpAndSettle();
      expect(find.text('Target Menabung'), findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Setor').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Nominal setoran'), findsOneWidget);
      expect(find.text('Geser untuk setor'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Target Baru'));
      await tester.tap(find.text('Target Baru'));
      await tester.pumpAndSettle();
      expect(find.text('Nominal target'), findsOneWidget);
      expect(find.text('Simpan Target'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  test('InsightDateFilter accurately matches month and custom date ranges', () {
    final novFilter = InsightDateFilter.forMonth(2026, 11, DateTime(2026, 12, 15));
    expect(novFilter.chipLabel, 'Nov 2026');
    expect(novFilter.matches(DateTime(2026, 11, 1, 0, 1)), isTrue);
    expect(novFilter.matches(DateTime(2026, 11, 30, 23, 59)), isTrue);
    expect(novFilter.matches(DateTime(2026, 12, 1)), isFalse);

    final custom = InsightDateFilter.customRange(
      DateTime(2026, 12, 5),
      DateTime(2026, 12, 15),
    );
    expect(custom.chipLabel, '5-15 Des');
    expect(custom.matches(DateTime(2026, 12, 4)), isFalse);
    expect(custom.matches(DateTime(2026, 12, 5, 8, 0)), isTrue);
    expect(custom.matches(DateTime(2026, 12, 15, 22, 0)), isTrue);
    expect(custom.matches(DateTime(2026, 12, 16)), isFalse);

    const all = InsightDateFilter.allTime();
    expect(all.chipLabel, 'Semua');
    expect(all.matches(DateTime(2020, 1, 1)), isTrue);
  });

  test(
    'FinanceProvider accurately tracks external transfers vs internal transfers on add and delete',
    () async {
      SharedPreferences.setMockInitialValues({});
      final provider = FinanceProvider();
      await provider.initialize();

      final src = provider.wallets.first;
      final other = provider.wallets[1];
      final initialSrcBalance = src.balance;
      final initialOtherBalance = other.balance;
      final initialTotal = provider.totalBalance;
      final initialExpense = provider.currentMonthExpense;

      // 1. External transfer (Orang Lain) deducts source wallet, reduces total, counts as outflow
      final externalTx = await provider.addTransaction(
        walletId: src.id,
        destinationWalletId: null,
        title: 'Transfer ke Budi',
        merchant: 'Budi',
        note: 'Patungan makan',
        categoryId: 'other_expense',
        type: TransactionType.transfer,
        amount: 150000,
      );
      expect(externalTx.isExternalTransfer, isTrue);
      expect(externalTx.isNetOutflow, isTrue);
      expect(provider.walletsById[src.id]!.balance, initialSrcBalance - 150000);
      expect(provider.walletsById[other.id]!.balance, initialOtherBalance);
      expect(provider.totalBalance, initialTotal - 150000);
      expect(provider.currentMonthExpense, initialExpense + 150000);

      // 2. Internal self-transfer moves balance between wallets without inflating expense
      final internalTx = await provider.addTransaction(
        walletId: src.id,
        destinationWalletId: other.id,
        title: 'Transfer ke ${other.name}',
        categoryId: 'other_expense',
        type: TransactionType.transfer,
        amount: 200000,
      );
      expect(internalTx.isExternalTransfer, isFalse);
      expect(internalTx.isNetOutflow, isFalse);
      expect(
        provider.walletsById[src.id]!.balance,
        initialSrcBalance - 150000 - 200000,
      );
      expect(
        provider.walletsById[other.id]!.balance,
        initialOtherBalance + 200000,
      );
      expect(provider.totalBalance, initialTotal - 150000);
      expect(provider.currentMonthExpense, initialExpense + 150000);

      // 3. Deleting external transfer cleanly refunds source wallet & restores total/expense
      await provider.deleteTransaction(externalTx.id);
      expect(provider.walletsById[src.id]!.balance, initialSrcBalance - 200000);
      expect(
        provider.walletsById[other.id]!.balance,
        initialOtherBalance + 200000,
      );
      expect(provider.totalBalance, initialTotal);
      expect(provider.currentMonthExpense, initialExpense);
    },
  );

  testWidgets(
    'SegmentedPill per-tab alert badges & BudgetProgressCard render cleanly with zero overflow at 360x780',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var selected = PlanningTab.budgets;
      final exceededBudget = BudgetModel(
        id: 'b_food',
        categoryId: 'food',
        limitAmount: 400000,
        monthKey: '2026-12',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.white,
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: StatefulBuilder(
                builder: (context, setState) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SegmentedPill<PlanningTab>(
                        selected: selected,
                        onChanged: (next) => setState(() => selected = next),
                        badges: const {
                          PlanningTab.savings: 1,
                          PlanningTab.budgets: 2,
                          PlanningTab.bills: 3,
                          PlanningTab.entrusted: 1,
                        },
                        items: const [
                          (value: PlanningTab.savings, label: 'Tabungan'),
                          (value: PlanningTab.budgets, label: 'Budget'),
                          (value: PlanningTab.bills, label: 'Tagihan'),
                          (value: PlanningTab.entrusted, label: 'Titipan'),
                        ],
                      ),
                      const SizedBox(height: 16),
                      BudgetProgressCard(
                        budget: exceededBudget,
                        spent: 539527369,
                        onEdit: () {},
                        onDelete: () {},
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify per-tab badge numbers render inside tabs without overflow
      expect(find.bySemanticsLabel('1 peringatan pada Tabungan'), findsOneWidget);
      expect(find.bySemanticsLabel('2 peringatan pada Budget'), findsOneWidget);
      expect(find.bySemanticsLabel('3 peringatan pada Tagihan'), findsOneWidget);
      expect(find.bySemanticsLabel('1 peringatan pada Titipan'), findsOneWidget);

      // Verify BudgetProgressCard renders long category title cleanly on 1 line
      final titleText = tester.widget<Text>(find.text('Makanan & Minuman'));
      expect(titleText.maxLines, 1);
      final titleRect = tester.getRect(find.text('Makanan & Minuman'));
      expect(titleRect.width, greaterThan(115));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'All required inputs show validation alerts when submitted empty',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();

      // 1. Catat (TransactionCalculatorPage) empty nominal -> slide triggers alert
      await tester.tap(find.text('Catat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.drag(
        find.byType(SlideToConfirmButton),
        const Offset(320, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Nominal perlu diisi terlebih dahulu.'), findsOneWidget);
      expect(find.text('Nominal perlu diisi'), findsOneWidget);
      // Leave the page cleanly
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // 2. Nabung -> Target Baru empty submit -> shows inline + toast alert
      await tester.tap(find.text('Nabung'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Target Baru'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Target'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.text('Nominal target dan nama target perlu diisi.'),
        findsAtLeastNWidgets(1),
      );
      // Fill nominal only -> alerts specifically for Nama Target
      await tester.enterText(find.byType(TextField).first, '7000000');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Target'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.text('Tulis nama target tabunganmu terlebih dahulu.'),
        findsAtLeastNWidgets(1),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // 3. Setor Tabungan empty slide -> shows inline + toast alert
      await tester.tap(find.text('Setor').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.drag(
        find.byType(SlideToConfirmButton),
        const Offset(320, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.text('Nominal setoran perlu diisi terlebih dahulu.'),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // 4. Budget -> Atur Limit empty submit -> shows inline + toast alert
      await tester.tap(find.text('Budget'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Atur Limit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Budget'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Limit pengeluaran perlu diisi'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Let any active toast timer settle cleanly
      await tester.pump(const Duration(milliseconds: 2600));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Savings goals can be edited/adjusted and all 4 Planning tabs stay strictly top-anchored on tall viewport',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1236, 2745);
      tester.view.devicePixelRatio = 3.0;
      tester.view.padding = const FakeViewPadding(top: 150, bottom: 102);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Rencana'));
      await tester.pumpAndSettle();

      // 1. Tap first savings goal card -> opens its page with Edit, Hapus, Setor Tabungan
      await tester.tap(find.text('Dana Darurat 6 Bulan'));
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Hapus'), findsOneWidget);
      expect(find.text('Setor Tabungan'), findsOneWidget);

      // Tap Edit -> adjust target amount, title, and collected amount
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Target'), findsOneWidget);
      expect(find.text('Terkumpul Saat Ini'), findsOneWidget);
      expect(find.text('Simpan Perubahan'), findsOneWidget);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '25000000');
      await tester.enterText(fields.at(1), 'Dana Darurat Adjusted');
      await tester.enterText(fields.at(2), '12500000');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.pumpAndSettle();

      // Saving returns to the goal page, already showing the new numbers
      expect(find.text('Edit Target'), findsNothing);
      expect(find.text('Dana Darurat Adjusted'), findsWidgets);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Dana Darurat Adjusted'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);

      // 2. Verify all 4 Planning tabs stay strictly pinned to the top (not vertically centered)
      final tabunganTop = tester.getTopLeft(find.text('Perencanaan')).dy;
      expect(tabunganTop, lessThan(80));

      for (final tab in ['Budget', 'Tagihan', 'Titipan']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        final tabTop = tester.getTopLeft(find.text('Perencanaan')).dy;
        expect(tabTop, closeTo(tabunganTop, 1.0));
      }

      // Let toast timer finish cleanly
      await tester.pump(const Duration(milliseconds: 2600));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Interactive Dompet page renders expressive multi-mood Rupi mascot, filter pills, and card reactions at 360x780',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Dompet'));
      await tester.pumpAndSettle();

      // Hero Rupi + 4 demo per-wallet mini Rupis rendered cleanly
      expect(find.byType(RupiInteractiveMascot), findsNWidgets(5));

      // Poke Hero Rupi -> cycles to Wink ("Usil") then Celebrating ("Berbinar")
      await tester.tap(find.byType(RupiInteractiveMascot).first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Usil'), findsOneWidget);

      await tester.tap(find.byType(RupiInteractiveMascot).first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Berbinar'), findsOneWidget);

      // Freeze first wallet -> Rupi reacts with Chilly ("Dingin")
      await tester.tap(find.byTooltip('Bekukan dompet').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Dingin'), findsOneWidget);
      expect(find.text('DIBEKUKAN'), findsOneWidget);

      // Filter by E-Wallet -> shows only E-Wallet cards cleanly
      await tester.tap(find.text('E-Wallet').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Semua (4)'), findsOneWidget);

      // Reset to Semua and let reaction timers finish cleanly
      await tester.tap(find.text('Semua (4)'));
      await tester.pump(const Duration(milliseconds: 4200));
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'FinancePlannerEngine.computeLoggingStreak handles onFire, atRisk, freshStart, and broken states accurately',
    () {
      final now = DateTime(2026, 12, 18, 11, 30);

      TransactionModel txOn(DateTime date, String id) => TransactionModel(
            id: id,
            title: 'Test $id',
            amount: 25000,
            type: TransactionType.expense,
            categoryId: 'food',
            walletId: 'w1',
            occurredAt: date,
          );

      // 1. Fresh start (0 transactions)
      final fresh = FinancePlannerEngine.computeLoggingStreak(
        transactions: const [],
        now: now,
      );
      expect(fresh.status, LoggingStreakStatus.freshStart);
      expect(fresh.currentStreakDays, 0);
      expect(fresh.longestStreakDays, 0);
      expect(fresh.recentDays.length, 5);
      expect(fresh.recentDays.last.isToday, isTrue);

      // 2. On fire (3 consecutive days including today + duplicate same-day tx)
      final onFire = FinancePlannerEngine.computeLoggingStreak(
        transactions: [
          txOn(DateTime(2026, 12, 18, 9, 0), 't1'),
          txOn(DateTime(2026, 12, 18, 10, 0), 't2'),
          txOn(DateTime(2026, 12, 17, 14, 0), 't3'),
          txOn(DateTime(2026, 12, 16, 19, 0), 't4'),
        ],
        now: now,
      );
      expect(onFire.status, LoggingStreakStatus.onFire);
      expect(onFire.currentStreakDays, 3);
      expect(onFire.longestStreakDays, 3);
      expect(onFire.loggedToday, isTrue);

      // 3. At risk (logged yesterday & day before, not today yet)
      final atRisk = FinancePlannerEngine.computeLoggingStreak(
        transactions: [
          txOn(DateTime(2026, 12, 17, 18, 0), 't1'),
          txOn(DateTime(2026, 12, 16, 12, 0), 't2'),
        ],
        now: now,
      );
      expect(atRisk.status, LoggingStreakStatus.atRisk);
      expect(atRisk.currentStreakDays, 2);
      expect(atRisk.loggedToday, isFalse);

      // 4. Broken (had a 2-day run 3-4 days ago, missed yesterday & today)
      final broken = FinancePlannerEngine.computeLoggingStreak(
        transactions: [
          txOn(DateTime(2026, 12, 15, 11, 0), 't1'),
          txOn(DateTime(2026, 12, 14, 9, 0), 't2'),
        ],
        now: now,
      );
      expect(broken.status, LoggingStreakStatus.broken);
      expect(broken.currentStreakDays, 0);
      expect(broken.longestStreakDays, 2);
      expect(broken.totalActiveDays, 2);
    },
  );

  testWidgets(
    'LoggingStreakCard & StreakDetailPage render all 4 expressive mood states cleanly at 360x780',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();

      // Streak card renders cleanly on Beranda
      final cardFinder = find.byType(LoggingStreakCard);
      expect(cardFinder, findsOneWidget);
      await tester.ensureVisible(cardFinder);
      await tester.pumpAndSettle();

      // Tap left side of the streak card -> opens StreakDetailPage
      final cardLeft = tester.getTopLeft(cardFinder) + const Offset(48, 48);
      await tester.tapAt(cardLeft);
      await tester.pumpAndSettle();

      expect(find.text('Streak Catat'), findsOneWidget);
      expect(find.text('Ekspresi kartu'), findsOneWidget);

      // Preview all 4 mood themes cleanly with zero overflow
      for (final label in ['Aktif', 'Hampir Putus', 'Mulai', 'Putus']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ReceiptReviewView supports Pengeluaran, Top Up (Cash -> E-Wallet + admin fee), and Isi Saldo cleanly at 360x780',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final merchantCtrl = TextEditingController(
        text: 'Top Up DANA - Alfamart',
      );
      final amountCtrl = TextEditingController(text: '100.000');
      final discountCtrl = TextEditingController();
      final adminFeeCtrl = TextEditingController(text: '2.000');
      final noteCtrl = TextEditingController(
        text: 'Top up terdeteksi dari struk',
      );
      addTearDown(merchantCtrl.dispose);
      addTearDown(amountCtrl.dispose);
      addTearDown(discountCtrl.dispose);
      addTearDown(adminFeeCtrl.dispose);
      addTearDown(noteCtrl.dispose);

      const wallets = [
        WalletModel(
          id: 'w-cash',
          name: 'Dompet Tunai',
          type: WalletType.cash,
          accountSuffix: 'CASH',
          balance: 500000,
          theme: WalletCardTheme.blue,
        ),
        WalletModel(
          id: 'w-ewallet',
          name: 'E-Wallet',
          type: WalletType.ewallet,
          accountSuffix: '0002',
          balance: 25000,
          theme: WalletCardTheme.mint,
        ),
      ];

      var selectedType = TransactionType.transfer;
      var selectedCat = 'other_expense';
      var sourceWalletId = 'w-cash';
      var destWalletId = 'w-ewallet';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return ReceiptReviewView(
                  result: ReceiptScanResult(
                    merchant: 'Top Up DANA - Alfamart',
                    totalAmount: 100000,
                    adminFee: 2000,
                    categoryId: 'other_expense',
                    detectedDate: DateTime(2026, 12, 18, 12, 37),
                    items: const [],
                    rawText: 'TOPUP DANA (BI SNAP)',
                    confidence: 0.95,
                    detectedType: TransactionType.transfer,
                    suggestedSourceWalletType: WalletType.cash,
                    suggestedDestinationWalletType: WalletType.ewallet,
                    suggestedDestinationHint: 'DANA',
                  ),
                  merchantController: merchantCtrl,
                  amountController: amountCtrl,
                  discountController: discountCtrl,
                  adminFeeController: adminFeeCtrl,
                  noteController: noteCtrl,
                  selectedDate: DateTime(2026, 12, 18, 12, 37),
                  selectedType: selectedType,
                  selectedCategoryId: selectedCat,
                  wallets: wallets,
                  activeWalletId: sourceWalletId,
                  destinationWalletId: destWalletId,
                  isScanning: false,
                  isSaving: false,
                  onRetake: () {},
                  onPickGallery: () {},
                  onPickDate: () {},
                  onSelectType: (t) => setState(() => selectedType = t),
                  onSelectCategory: (c) => setState(() => selectedCat = c),
                  onSelectWallet: (w) => setState(() => sourceWalletId = w),
                  onSelectDestinationWallet: (w) =>
                      setState(() => destWalletId = w),
                  onDiscountChanged: () {},
                  onAdminFeeChanged: () => setState(() {}),
                  onSave: () {},
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Top Up mode renders source -> destination wallet selectors, admin fee, and live impact summary
      expect(find.text('Nominal top up'), findsOneWidget);
      expect(find.text('Dari dompet'), findsOneWidget);
      expect(find.text('KE DOMPET (TOP UP)'), findsOneWidget);
      expect(find.text('Biaya Admin'), findsOneWidget);
      expect(find.text('Geser untuk top up'), findsOneWidget);
      expect(find.textContaining('Dompet Tunai (-Rp 102rb)'), findsOneWidget);
      expect(find.textContaining('E-Wallet (+Rp 100rb)'), findsOneWidget);

      // Switch to Isi Saldo mode -> switches hero, wallet label, income categories & CTA
      await tester.tap(find.text('Isi Saldo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Total masuk'), findsOneWidget);
      expect(find.text('Masuk ke'), findsOneWidget);
      expect(find.text('Geser untuk isi saldo'), findsOneWidget);

      // Switch back to Pengeluaran mode
      await tester.tap(find.text('Pengeluaran'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Total belanja'), findsOneWidget);
      expect(find.text('Bayar dari'), findsOneWidget);
      expect(find.text('Geser untuk simpan'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'VoiceExpensePage parses live Indonesian speech, saves transaction, and renders cleanly at 360x780',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final provider = FinanceProvider();
      await provider.initialize();
      final initialCount = provider.transactions.length;
      final fakeSpeech = _FakeVoiceSpeechClient();

      await tester.pumpWidget(
        ChangeNotifierProvider<FinanceProvider>.value(
          value: provider,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => VoiceExpensePage.open(
                      ctx,
                      speechClient: fakeSpeech,
                      autoStart: true,
                    ),
                    child: const Text('Buka Suara'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka Suara'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Catat Suara'), findsOneWidget);
      expect(find.text('Mendengarkan...'), findsOneWidget);
      expect(find.byTooltip('Berhenti merekam'), findsOneWidget);

      // Tap active Mic pulse button to pause, then tap again to animate back into listening
      await tester.tap(find.byTooltip('Berhenti merekam'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byTooltip('Mulai bicara'), findsOneWidget);

      await tester.tap(find.byTooltip('Mulai bicara'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byTooltip('Berhenti merekam'), findsOneWidget);

      // Simulate live speech recognition partial + final result
      fakeSpeech.emitSoundLevel(0.75);
      await tester.pump(const Duration(milliseconds: 120));
      fakeSpeech.emitResult('Kopi kenangan 28rb e-wallet', isFinal: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Siap disimpan, cek dulu ya'), findsOneWidget);
      expect(find.text('Pengeluaran'), findsOneWidget);
      expect(find.text('Simpan Rp 28.000'), findsOneWidget);

      // Save transaction via primary CTA
      await tester.tap(find.text('Simpan Rp 28.000'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(provider.transactions.length, initialCount + 1);
      final saved = provider.transactions.first;
      expect(saved.amount, 28000);
      expect(saved.title, 'Kopi Kenangan');
      expect(saved.categoryId, 'food');
      expect(saved.type, TransactionType.expense);
      expect(find.byType(SuccessConfirmationOverlay), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SlideToConfirmButton requires rightward slide gesture like Google Play and snaps back on tap or partial drag',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var confirmCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SlideToConfirmButton(
                  label: 'Geser untuk isi saldo',
                  onConfirmed: () => confirmCount++,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Geser untuk isi saldo'), findsOneWidget);

      // Tap without dragging plays nudge hint and must NOT trigger confirmation
      await tester.tap(find.byType(SlideToConfirmButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 420));
      expect(confirmCount, 0);

      // Partial drag (< threshold) must spring back and NOT trigger confirmation
      await tester.drag(
        find.byType(SlideToConfirmButton),
        const Offset(80, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(confirmCount, 0);

      // Full slide left-to-right confirms exactly once
      await tester.drag(
        find.byType(SlideToConfirmButton),
        const Offset(320, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(confirmCount, 1);
      expect(tester.takeException(), isNull);
    },
  );
}

class _FakeVoiceSpeechClient implements VoiceSpeechClient {
  VoiceResultCallback? _onResult;
  ValueChanged<double>? _onSoundLevel;

  @override
  Future<bool> initialize({
    required ValueChanged<String> onStatus,
    required ValueChanged<String> onError,
  }) async {
    return true;
  }

  @override
  Future<bool> startListening({
    required VoiceResultCallback onResult,
    required ValueChanged<double> onSoundLevel,
    List<String> phrases = const [],
    Duration Function(String words)? pauseAfter,
  }) async {
    _onResult = onResult;
    _onSoundLevel = onSoundLevel;
    return true;
  }

  void emitResult(String words, {bool isFinal = false}) {
    _onResult?.call(words, isFinal: isFinal);
  }

  void emitSoundLevel(double level) {
    _onSoundLevel?.call(level);
  }

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> cancelListening() async {}
}
