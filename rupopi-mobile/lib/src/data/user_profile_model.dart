import 'package:cloud_firestore/cloud_firestore.dart';

enum SubscriptionTier { free, pro }

extension SubscriptionTierX on SubscriptionTier {
  String get code => name;

  String get label => this == SubscriptionTier.pro ? 'Rupopi Pro' : 'Rupopi Free';

  String get tagline => this == SubscriptionTier.pro
      ? 'Fitur pintar dan ruang bersama tanpa batas'
      : 'Semua fitur utama gratis dipakai setiap hari';

  static SubscriptionTier fromCode(String? value) {
    return value == 'pro' ? SubscriptionTier.pro : SubscriptionTier.free;
  }
}

/// Structured onboarding intent options used to tailor Rupopi & guide product
/// development based on real user needs.
class RupopiUsageGoalOption {
  const RupopiUsageGoalOption({
    required this.id,
    required this.label,
    required this.subtitle,
  });

  final String id;
  final String label;
  final String subtitle;

  static const List<RupopiUsageGoalOption> catalog = [
    RupopiUsageGoalOption(
      id: 'daily_tracking',
      label: 'Catat harian & struk',
      subtitle: 'Scan struk & pantau pengeluaran',
    ),
    RupopiUsageGoalOption(
      id: 'saving_goals',
      label: 'Fokus menabung',
      subtitle: 'Kejar target tabungan lebih rutin',
    ),
    RupopiUsageGoalOption(
      id: 'budget_control',
      label: 'Kontrol jajan & budget',
      subtitle: 'Biar nggak boncos sebelum gajian',
    ),
    RupopiUsageGoalOption(
      id: 'multi_wallet',
      label: 'Kelola banyak dompet',
      subtitle: 'Pantau tunai, bank & e-wallet sekaligus',
    ),
    RupopiUsageGoalOption(
      id: 'entrusted_shared',
      label: 'Uang titipan & patungan',
      subtitle: 'Pisahkan kas, kos, atau dana acara',
    ),
    RupopiUsageGoalOption(
      id: 'side_business',
      label: 'Uang usaha & freelance',
      subtitle: 'Pisahkan pemasukan proyek & pribadi',
    ),
  ];

  static String labelForId(String id) {
    for (final item in catalog) {
      if (item.id == id) return item.label;
    }
    return id;
  }
}

/// SaaS user profile stored at `/users/{uid}` in Cloud Firestore.
/// Note: `planTier` is read-only from the client in `firestore.rules` (always
/// `'free'` on client create; upgraded to `'pro'` only via server/billing webhook).
class UserProfileModel {
  const UserProfileModel({
    required this.uid,
    required this.fullName,
    this.email,
    this.photoUrl,
    this.currency = 'IDR',
    this.monthlyIncomeTarget = 0,
    this.allowanceCycleDay = 1,
    this.authProvider = 'password',
    this.planTier = SubscriptionTier.free,
    this.onboardingCompleted = false,
    this.usageGoals = const [],
    this.customGoalNote,
    this.createdAt,
    this.lastLoginAt,
  });

  final String uid;
  final String fullName;
  final String? email;
  final String? photoUrl;
  final String currency;
  final double monthlyIncomeTarget;
  final int allowanceCycleDay;
  final String authProvider; // 'google' | 'password'
  final SubscriptionTier planTier;
  final bool onboardingCompleted;
  final List<String> usageGoals;
  final String? customGoalNote;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;

  bool get isPro => planTier == SubscriptionTier.pro;

  UserProfileModel copyWith({
    String? fullName,
    String? email,
    String? photoUrl,
    String? currency,
    double? monthlyIncomeTarget,
    int? allowanceCycleDay,
    String? authProvider,
    SubscriptionTier? planTier,
    bool? onboardingCompleted,
    List<String>? usageGoals,
    String? customGoalNote,
    bool clearCustomGoalNote = false,
    DateTime? createdAt,
    DateTime? lastLoginAt,
  }) {
    return UserProfileModel(
      uid: uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      currency: currency ?? this.currency,
      monthlyIncomeTarget: monthlyIncomeTarget ?? this.monthlyIncomeTarget,
      allowanceCycleDay: allowanceCycleDay ?? this.allowanceCycleDay,
      authProvider: authProvider ?? this.authProvider,
      planTier: planTier ?? this.planTier,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      usageGoals: usageGoals ?? this.usageGoals,
      customGoalNote: clearCustomGoalNote
          ? null
          : (customGoalNote ?? this.customGoalNote),
      createdAt: createdAt ?? this.createdAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
    );
  }

  static List<String> _sanitizeGoals(List<String> raw) {
    final seen = <String>{};
    final out = <String>[];
    for (final g in raw) {
      final clean = g.trim();
      if (clean.isEmpty || clean.length > 40) continue;
      if (seen.add(clean)) {
        out.add(clean);
        if (out.length >= 10) break;
      }
    }
    return out;
  }

  static String? _sanitizeNote(String? raw) {
    if (raw == null) return null;
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    return clean.length > 240 ? clean.substring(0, 240) : clean;
  }

  static String _normalizeAuthProvider(String raw) {
    if (raw == 'google' || raw == 'apple') return raw;
    return 'password';
  }

  /// Payload for creating a brand-new user doc (includes immutable `createdAt`
  /// and client-allowed `planTier: 'free'`).
  Map<String, dynamic> toFirestoreCreate() {
    final cleanGoals = _sanitizeGoals(usageGoals);
    final cleanNote = _sanitizeNote(customGoalNote);
    return {
      'fullName': fullName.trim().isEmpty ? 'Pengguna Rupopi' : fullName.trim(),
      'email': email,
      'photoUrl': photoUrl,
      'currency': currency,
      'monthlyIncomeTarget': monthlyIncomeTarget < 0 ? 0 : monthlyIncomeTarget,
      'allowanceCycleDay': allowanceCycleDay.clamp(1, 31),
      'authProvider': _normalizeAuthProvider(authProvider),
      'planTier': 'free',
      'onboardingCompleted': onboardingCompleted,
      if (cleanGoals.isNotEmpty) 'usageGoals': cleanGoals,
      if (cleanNote != null) 'customGoalNote': cleanNote,
      'createdAt': FieldValue.serverTimestamp(),
      'lastLoginAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Payload for updating an existing user doc (never mutates `planTier` or
  /// existing `createdAt` so Firestore SaaS security rules remain satisfied).
  Map<String, dynamic> toFirestoreUpdate({
    bool includeLastLogin = false,
    bool includeGoalFields = true,
  }) {
    final cleanGoals = _sanitizeGoals(usageGoals);
    final cleanNote = _sanitizeNote(customGoalNote);
    return {
      'fullName': fullName.trim().isEmpty ? 'Pengguna Rupopi' : fullName.trim(),
      'email': email,
      'photoUrl': photoUrl,
      'currency': currency,
      'monthlyIncomeTarget': monthlyIncomeTarget < 0 ? 0 : monthlyIncomeTarget,
      'allowanceCycleDay': allowanceCycleDay.clamp(1, 31),
      'authProvider': _normalizeAuthProvider(authProvider),
      'onboardingCompleted': onboardingCompleted,
      if (includeGoalFields) 'usageGoals': cleanGoals,
      if (includeGoalFields) 'customGoalNote': cleanNote,
      if (includeLastLogin) 'lastLoginAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory UserProfileModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    DateTime? parseTs(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw);
      return null;
    }

    final rawGoals = data['usageGoals'];
    final parsedGoals = rawGoals is List
        ? _sanitizeGoals(
            rawGoals.whereType<String>().toList(),
          )
        : const <String>[];

    return UserProfileModel(
      uid: doc.id,
      fullName: (data['fullName'] as String?)?.trim().isNotEmpty == true
          ? (data['fullName'] as String).trim()
          : 'Pengguna Rupopi',
      email: data['email'] as String?,
      photoUrl: data['photoUrl'] as String?,
      currency: data['currency'] as String? ?? 'IDR',
      monthlyIncomeTarget:
          (data['monthlyIncomeTarget'] as num?)?.toDouble() ?? 0,
      allowanceCycleDay:
          ((data['allowanceCycleDay'] as num?)?.toInt() ?? 1).clamp(1, 31),
      authProvider: data['authProvider'] as String? ?? 'password',
      planTier: SubscriptionTierX.fromCode(data['planTier'] as String?),
      onboardingCompleted: data['onboardingCompleted'] as bool? ?? false,
      usageGoals: parsedGoals,
      customGoalNote: _sanitizeNote(data['customGoalNote'] as String?),
      createdAt: parseTs(data['createdAt']),
      lastLoginAt: parseTs(data['lastLoginAt']),
    );
  }
}
