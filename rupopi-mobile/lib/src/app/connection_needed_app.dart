import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../components/molecules/rupi_loading_view.dart';

/// Pengganti seluruh aplikasi saat versi web belum tersambung.
///
/// Tanpa sambungan, yang terbuka adalah contoh data mode tamu, dan pemilik akun
/// bisa mengira catatannya hilang.
class ConnectionNeededApp extends StatelessWidget {
  const ConnectionNeededApp({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Rupopi',
    debugShowCheckedModeBanner: false,
    theme: SakuTheme.buildTheme(),
    home: Scaffold(
      body: RupiLoadingView(
        message:
            'Rupopi di browser butuh internet. Catatanmu aman, coba lagi '
            'setelah tersambung.',
        onRetry: onRetry,
      ),
    ),
  );
}
