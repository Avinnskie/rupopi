import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/home_widget_sync_service.dart';

import '../components/providers/index.dart';

/// Keluar dari akun dan mengosongkan jejaknya di HP ini: catatan, widget di
/// layar utama, dan notifikasi yang sudah dijadwalkan.
Future<void> signOutAndClear(BuildContext context) async {
  final finance = context.read<FinanceProvider>();
  final splitBills = context.read<SplitBillProvider?>();
  final beta = context.read<BetaAccessProvider?>();
  final auth = context.read<AuthProvider>();
  final notifications = context.read<NotificationProvider>();
  finance.clearSessionState();
  splitBills?.clearSessionState();
  await auth.signOut();
  if (auth.isSignedInCloud) return;
  await beta?.syncForUser(null, isFirebaseReady: auth.isFirebaseReady);
  await clearTraces(notifications);
}

/// Dipakai juga setelah akunnya dihapus.
Future<void> clearTraces(NotificationProvider notifications) async {
  await notifications.clearForSignOut();
  await HomeWidgetSyncService.instance.clear();
}
