import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/components/molecules/index.dart';
import 'package:sakuflow/src/components/organisms/index.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/components/templates/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/index.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

LoggingStreakSummary _sampleStreak({
  int current = 14,
  int longest = 14,
  int total = 28,
  bool loggedToday = true,
}) {
  final today = DateTime(2027, 1, 2);
  return LoggingStreakSummary(
    currentStreakDays: current,
    longestStreakDays: longest,
    totalActiveDays: total,
    loggedToday: loggedToday,
    status: loggedToday
        ? LoggingStreakStatus.onFire
        : LoggingStreakStatus.atRisk,
    recentDays: [
      for (var i = 4; i >= 0; i--)
        StreakDayStatus(
          date: today.subtract(Duration(days: i)),
          shortLabel: 'H',
          isCompleted: i > 0 || loggedToday,
          isToday: i == 0,
        ),
    ],
    tagline: 'Rupi senang!',
  );
}

SavingsGoalModel _sampleGoal({
  double current = 3200000,
  double target = 3200000,
}) {
  return SavingsGoalModel(
    id: 'goal-headphone',
    title: 'Headphone Impian',
    targetAmount: target,
    currentAmount: current,
    deadline: DateTime(2027, 3, 1),
    colorHex: '#41CAFA',
    iconKey: 'laptop',
    contributions: [
      SavingsContribution(
        id: 'c1',
        goalId: 'goal-headphone',
        amount: current,
        contributedAt: DateTime(2026, 11, 21),
      ),
    ],
  );
}

List<TransactionModel> _sampleTransactions() {
  final base = DateTime(2027, 1, 2, 12, 0);
  return [
    TransactionModel(
      id: 'tx-1',
      walletId: 'starter-bank',
      title: 'Makan Siang',
      categoryId: 'food',
      type: TransactionType.expense,
      amount: 1200000,
      discountAmount: 120000,
      occurredAt: base,
    ),
    TransactionModel(
      id: 'tx-2',
      walletId: 'starter-bank',
      title: 'KRL & Ojek',
      categoryId: 'transport',
      type: TransactionType.expense,
      amount: 450000,
      discountAmount: 30000,
      occurredAt: base.subtract(const Duration(days: 1)),
    ),
    TransactionModel(
      id: 'tx-3',
      walletId: 'starter-bank',
      title: 'Belanja Bulanan',
      categoryId: 'shopping',
      type: TransactionType.expense,
      amount: 750000,
      occurredAt: base.subtract(const Duration(days: 2)),
    ),
  ];
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  group('SocialSharePayload & Mode Privasi', () {
    test('fromStreak memetakan rekor dan aktivitas harian dari recentDays', () {
      final payload = SocialSharePayload.fromStreak(
        _sampleStreak(current: 14, longest: 14, total: 28, loggedToday: true),
        now: DateTime(2027, 1, 2),
      );

      expect(payload.kind, ShareCardKind.streak);
      expect(payload.eyebrow, 'REKOR BARU');
      expect(payload.metricPrimary, '14');
      expect(payload.activeWeekDays, hasLength(7));
      expect(payload.activeWeekDays.where((d) => d).length, greaterThanOrEqualTo(5));
      expect(payload.recommendedStyle, ShareCardStyle.haloKrim);
      expect(payload.footerTagline, 'Catat bareng Rupi');
    });

    test('fromSavingsGoal menyembunyikan nominal Rupiah sepenuhnya di Mode Privasi', () {
      final achieved = SocialSharePayload.fromSavingsGoal(
        _sampleGoal(current: 3200000, target: 3200000),
        now: DateTime(2027, 1, 2),
      );

      expect(achieved.eyebrow, 'WISHLIST TERCAPAI');
      expect(achieved.displayPrimary(hideAmounts: false), contains('Rp'));
      expect(achieved.displayPrimary(hideAmounts: true), '100%');
      expect(achieved.displayPrimary(hideAmounts: true), isNot(contains('Rp')));
      expect(achieved.displaySubtitle(hideAmounts: true), isNot(contains('Rp')));
      expect(achieved.shareCaption(hideAmounts: true), isNot(contains('Rp')));
      expect(achieved.recommendedStyle, ShareCardStyle.popOutSky);
      expect(achieved.footerTagline, 'Nabung bareng Rupi');
    });

    test('fromSpendingRecap menghitung top kategori, hemat voucher, dan privasi bebas Rp', () {
      final payload = SocialSharePayload.fromSpendingRecap(
        filter: InsightDateFilter.forMonth(2027, 1, DateTime(2027, 1, 2)),
        transactions: _sampleTransactions(),
        totalBudgetLimit: 3000000,
        streakDays: 14,
        activeGoalCount: 3,
        onTrackGoalCount: 2,
      );

      expect(payload.kind, ShareCardKind.spendingRecap);
      expect(payload.topCategories, hasLength(3));
      expect(payload.topCategories.first.categoryId, 'food');
      expect(payload.highlightBadge, contains('Hemat'));
      expect(payload.displayPrimary(hideAmounts: false), contains('Rp'));
      expect(payload.displayPrimary(hideAmounts: true), isNot(contains('Rp')));
      expect(payload.displaySubtitle(hideAmounts: true), isNot(contains('Rp')));
      expect(payload.shareCaption(hideAmounts: true), isNot(contains('Rp')));
      expect(payload.footerTagline, 'Terkendali bareng Rupi');
    });
  });

  group('SocialSharePoster — 5 Gaya × 2 Rasio × Mode Privasi', () {
    testWidgets('semua gaya poster merender bersih tanpa overflow atau exception', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final payloads = [
        SocialSharePayload.fromStreak(_sampleStreak()),
        SocialSharePayload.fromSavingsGoal(_sampleGoal()),
        SocialSharePayload.fromSpendingRecap(
          filter: InsightDateFilter.forMonth(2027, 1, DateTime(2027, 1, 2)),
          transactions: _sampleTransactions(),
          totalBudgetLimit: 3000000,
          streakDays: 14,
          activeGoalCount: 3,
          onTrackGoalCount: 2,
        ),
      ];

      for (final style in ShareCardStyle.values) {
        for (final aspect in ShareCardAspect.values) {
          for (final backdropMood in [
            ShareBackdropMood.auto,
            ShareBackdropMood.sage,
          ]) {
            for (final hideAmounts in [false, true]) {
              final payload = switch (style) {
                ShareCardStyle.haloKrim =>
                  hideAmounts ? payloads[2] : payloads[0],
                ShareCardStyle.popOutSky =>
                  backdropMood == ShareBackdropMood.sage
                      ? payloads[0]
                      : payloads[1],
                ShareCardStyle.mejaHijau =>
                  backdropMood == ShareBackdropMood.sage
                      ? payloads[0]
                      : payloads[2],
                ShareCardStyle.editorialGrid => payloads[1],
                ShareCardStyle.curvedNotch => payloads[2],
              };

              await tester.pumpWidget(
                MaterialApp(
                  home: Scaffold(
                    body: SingleChildScrollView(
                      child: Center(
                        child: SocialSharePoster(
                          payload: payload,
                          style: style,
                          aspect: aspect,
                          backdropMood: backdropMood,
                          hideAmounts: hideAmounts,
                          curvedNotchNight:
                              style == ShareCardStyle.curvedNotch &&
                              hideAmounts,
                        ),
                      ),
                    ),
                  ),
                ),
              );
              await tester.pump(const Duration(milliseconds: 40));
              expect(
                tester.takeException(),
                isNull,
                reason:
                    'Gagal render $style ($aspect, bg=$backdropMood, hide=$hideAmounts)',
              );
            }
          }
        }
      }
    });
  });

  group('SocialShareStudioPage & Entrypoints', () {
    testWidgets('studio interaktif mengganti gaya, rasio 9:16, privasi, dan ekspresi Rupi', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final payload = SocialSharePayload.fromSavingsGoal(_sampleGoal());

      await tester.pumpWidget(
        MaterialApp(
          home: SocialShareStudioPage(payload: payload),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.text('Bagikan Progres'), findsOneWidget);
      expect(find.text('4:5'), findsOneWidget);
      expect(find.text('9:16'), findsOneWidget);
      expect(find.text('Sembunyikan nominal'), findsOneWidget);
      expect(find.text('IG Story'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Simpan'), findsOneWidget);
      expect(find.text('Lainnya'), findsOneWidget);

      // Ganti latar ke Sage (bulatan warna ala Spotify)
      await tester.tap(find.byTooltip('Latar Sage'));
      await tester.pump(const Duration(milliseconds: 100));

      // Aktifkan Mode Privasi -> angka Rp disembunyikan dan label berubah
      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Nominal disembunyikan'), findsOneWidget);

      // Ganti rasio ke 4:5 Feed lalu kembali ke 9:16 Story
      await tester.tap(find.text('4:5'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.text('9:16'));
      await tester.pump(const Duration(milliseconds: 120));

      // Ganti gaya ke Notch -> muncul sub-pilihan Terang / Malam
      await tester.ensureVisible(find.text('Notch'));
      await tester.tap(find.text('Notch'));
      await tester.pumpAndSettle();
      expect(find.text('Terang'), findsOneWidget);
      expect(find.text('Malam'), findsOneWidget);
      await tester.tap(find.text('Malam'));
      await tester.pump(const Duration(milliseconds: 120));

      // Ganti ekspresi maskot Rupi ke Bangga
      await tester.ensureVisible(find.text('Bangga'));
      await tester.tap(find.text('Bangga'));
      await tester.pump(const Duration(milliseconds: 120));

      expect(tester.takeException(), isNull);
    });

    testWidgets('StreakDetailPage & SavingsGoalPage membuka SocialShareStudioPage', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      // 1. StreakDetailPage saat sudah catat hari ini menampilkan Bagikan Streak
      await tester.pumpWidget(
        MaterialApp(
          home: StreakDetailPage(streak: _sampleStreak(loggedToday: true)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('Bagikan Streak'), findsOneWidget);
      await tester.tap(find.text('Bagikan Streak'));
      await tester.pumpAndSettle();
      expect(find.byType(SocialShareStudioPage), findsOneWidget);

      // 2. SavingsGoalPage saat target tercapai menampilkan Bagikan Pencapaian
      final cloud = FakeCloud();
      final phone = await cloud.newPhone();
      await phone.auth.createUserWithEmailAndPassword(
        email: 'sharegoal@contoh.id',
        password: 'rahasia123',
      );
      final provider = FinanceProvider(
        repository: FinanceRepository(
          firestore: phone.firestore,
          auth: phone.auth,
        ),
      );
      await provider.initialize();
      final achievedGoal = await provider.addSavingsGoal(
        title: 'Sepatu Lari',
        targetAmount: 1500000,
        initialAmount: 1500000,
        colorHex: '#FFC546',
        iconKey: 'savings',
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: SavingsGoalPage(goal: achievedGoal),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('Bagikan Pencapaian'), findsOneWidget);
      await tester.tap(find.text('Bagikan Pencapaian'));
      await tester.pumpAndSettle();
      expect(find.byType(SocialShareStudioPage), findsOneWidget);
    });

    testWidgets('InsightTemplate menampilkan tombol bagikan rekap bila tersedia', (
      tester,
    ) async {
      var shared = false;
      final cloud = FakeCloud();
      final phone = await cloud.newPhone();
      final provider = FinanceProvider(
        repository: FinanceRepository(
          firestore: phone.firestore,
          auth: phone.auth,
        ),
      );
      await provider.initialize();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: InsightTemplate(
              activeTab: InsightTab.history,
              onTabChanged: (_) {},
              dateFilter: InsightDateFilter.forMonth(
                2027,
                1,
                DateTime(2027, 1, 2),
              ),
              onDateFilterChanged: (_) {},
              transactions: const [],
              walletsById: const {},
              onDeleteTransaction: (_) {},
              onShareRecap: () => shared = true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));

      final shareBtn = find.bySemanticsLabel('Bagikan rekap');
      expect(shareBtn, findsOneWidget);
      await tester.tap(shareBtn);
      await tester.pump();
      expect(shared, isTrue);
    });
  });

  group('Wishlist (Coba Dulu) ↔ Nabung', () {
    test('saveWishlistAndStartSaving menghubungkan wishlist ke target tabungan secara idempoten', () async {
      final cloud = FakeCloud();
      final phone = await cloud.newPhone();
      await phone.auth.createUserWithEmailAndPassword(
        email: 'wishlist@contoh.id',
        password: 'rahasia123',
      );
      final provider = FinanceProvider(
        repository: FinanceRepository(
          firestore: phone.firestore,
          auth: phone.auth,
        ),
      );
      await provider.initialize();
      await provider.updateWalletBalance('starter-bank', 5000000);

      final result = await provider.saveWishlistAndStartSaving(
        title: 'Kamera Mirrorless',
        categoryId: 'shopping',
        price: 4500000,
        alternativePrice: 3200000,
        reviewDate: DateTime(2027, 4, 1),
      );

      expect(result.wishlist.title, 'Kamera Mirrorless');
      expect(result.goal.title, 'Kamera Mirrorless');
      expect(result.goal.targetAmount, 3200000);
      expect(
        result.goal.note,
        contains(FinanceProvider.wishlistLinkTag(result.wishlist.id)),
      );
      expect(result.goal.note!.length, lessThanOrEqualTo(400));

      // Lookup mengembalikan target yang terhubung
      final linked = provider.linkedSavingsGoalFor(result.wishlist);
      expect(linked?.id, result.goal.id);

      // Idempoten: memanggil startSavingForWishlist lagi tidak menduplikasi target
      final sameGoal = await provider.startSavingForWishlist(result.wishlist);
      expect(sameGoal.id, result.goal.id);
      expect(
        provider.savingsGoals.where((g) => g.title == 'Kamera Mirrorless'),
        hasLength(1),
      );

      // Setor sampai 100% -> status tercapai
      await provider.contributeToSavingsGoal(
        goalId: result.goal.id,
        walletId: 'starter-bank',
        amount: 3200000,
      );
      final updatedLinked = provider.linkedSavingsGoalFor(result.wishlist);
      expect(updatedLinked?.isCompleted, isTrue);
    });

    testWidgets('PlanningTemplate menampilkan aksi Nabung -> % -> Bagikan untuk Wishlist', (
      tester,
    ) async {
      final cloud = FakeCloud();
      final phone = await cloud.newPhone();
      final provider = FinanceProvider(
        repository: FinanceRepository(
          firestore: phone.firestore,
          auth: phone.auth,
        ),
      );
      await provider.initialize();

      final wishlistUnlinked = PlannedPurchaseModel(
        id: 'w-1',
        title: 'Keyboard Mekanik',
        categoryId: 'shopping',
        price: 850000,
        reviewDate: DateTime(2027, 2, 1),
        createdAt: DateTime(2027, 1, 2),
      );
      final wishlistAchieved = PlannedPurchaseModel(
        id: 'w-2',
        title: 'Headphone Impian',
        categoryId: 'shopping',
        price: 3200000,
        reviewDate: DateTime(2027, 2, 1),
        createdAt: DateTime(2027, 1, 2),
      );
      final achievedGoal = _sampleGoal(current: 3200000, target: 3200000);

      PlannedPurchaseModel? startedItem;
      SavingsGoalModel? sharedGoal;

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: Scaffold(
              body: PlanningTemplate(
                activeTab: PlanningTab.savings,
                onTabChanged: (_) {},
                totalSavingsCollected: 3200000,
                totalSavingsTarget: 3200000,
                safeToSpendSummary: provider.safeToSpendSummary,
                plannedPurchases: [wishlistUnlinked, wishlistAchieved],
                onPickAllowanceDate: () {},
                onTryFirstTap: () {},
                onReplanTap: () {},
                onFillBalancesTap: () {},
                onScanPlannedPurchase: (_) {},
                onDeletePlannedPurchase: (_) {},
                linkedGoalForWishlist: (item) =>
                    item.id == wishlistAchieved.id ? achievedGoal : null,
                onStartSavingWishlist: (item) => startedItem = item,
                onOpenLinkedGoal: (_) {},
                onShareGoalAchieved: (goal) => sharedGoal = goal,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.text('Wishlist & Rencana Belanja'), findsOneWidget);
      expect(find.text('Nabung'), findsOneWidget);
      expect(find.text('Bagikan'), findsOneWidget);

      await tester.ensureVisible(find.text('Nabung'));
      await tester.tap(find.text('Nabung'));
      await tester.pump();
      expect(startedItem?.id, 'w-1');

      await tester.ensureVisible(find.text('Bagikan'));
      await tester.tap(find.text('Bagikan'));
      await tester.pump();
      expect(sharedGoal?.id, achievedGoal.id);
    });

    testWidgets('TryFirstSimulatorPage menyediakan tombol Nabung untuk Wishlist yang membuka Target Tabungan', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final cloud = FakeCloud();
      final phone = await cloud.newPhone();
      await phone.auth.createUserWithEmailAndPassword(
        email: 'coba@contoh.id',
        password: 'rahasia123',
      );
      final provider = FinanceProvider(
        repository: FinanceRepository(
          firestore: phone.firestore,
          auth: phone.auth,
        ),
      );
      await provider.initialize();
      await provider.updateWalletBalance('starter-bank', 1000000);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: TryFirstSimulatorPage(
              onContinueToScan: () {},
              initialTitle: 'Monitor 4K',
              initialPrice: 2800000,
              initialCategoryId: 'shopping',
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Coba Dulu'), findsOneWidget);
      expect(find.text('Nabung untuk Wishlist'), findsOneWidget);

      await tester.tap(find.text('Nabung untuk Wishlist'));
      await tester.pumpAndSettle();

      expect(find.byType(SavingsGoalPage), findsOneWidget);
      expect(
        provider.savingsGoals.any((g) => g.title == 'Monitor 4K'),
        isTrue,
      );
      expect(
        provider.activePlannedPurchases.any((p) => p.title == 'Monitor 4K'),
        isTrue,
      );
    });
  });

  group('RupopiFeatureEnvironment — Pembaruan Ide Fitur Gratis & Premium', () {
    test('socialShareCards gratis selamanya, notificationAutoCapture pro, wishlistToSavings gratis s.d. 3', () {
      const prodEnv = RupopiFeatureEnvironment(closedBetaUnlockAll: false);

      // Share card sosmed selalu gratis
      final shareFree = prodEnv.evaluate(
        RupopiFeature.socialShareCards,
        tier: SubscriptionTier.free,
      );
      expect(shareFree.isProFeature, isFalse);
      expect(shareFree.isAllowed, isTrue);

      // Wishlist -> Nabung gratis hingga 3 wishlist aktif, Pro unlimited
      final wishlistFree = prodEnv.evaluate(
        RupopiFeature.wishlistToSavings,
        tier: SubscriptionTier.free,
      );
      final wishlistPro = prodEnv.evaluate(
        RupopiFeature.wishlistToSavings,
        tier: SubscriptionTier.pro,
      );
      expect(wishlistFree.isAllowed, isTrue);
      expect(
        wishlistFree.freeQuotaLimit,
        RupopiFeatureEnvironment.freeMaxActiveWishlists,
      );
      expect(wishlistPro.freeQuotaLimit, isNull);

      // Auto-catat notifikasi adalah fitur Pro
      final notifFree = prodEnv.evaluate(
        RupopiFeature.notificationAutoCapture,
        tier: SubscriptionTier.free,
      );
      final notifPro = prodEnv.evaluate(
        RupopiFeature.notificationAutoCapture,
        tier: SubscriptionTier.pro,
      );
      expect(notifFree.isProFeature, isTrue);
      expect(notifFree.isAllowed, isFalse);
      expect(notifPro.isAllowed, isTrue);

      // Dompet bersama mencakup pantau partner & uang saku anak
      final sharedFree = prodEnv.evaluate(
        RupopiFeature.sharedWalletsExpanded,
        tier: SubscriptionTier.free,
      );
      expect(sharedFree.upgradePitch!.toLowerCase(), contains('partner'));
      expect(sharedFree.upgradePitch!.toLowerCase(), contains('anak'));
    });
  });
}
