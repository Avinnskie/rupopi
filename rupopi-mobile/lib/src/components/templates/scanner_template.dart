import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/back_navigation_controller.dart';

import '../organisms/index.dart';

class ScannerTemplate extends StatelessWidget {
  const ScannerTemplate({
    super.key,
    this.onReceiptSaved,
    this.onBack,
    this.backController,
  });

  final VoidCallback? onReceiptSaved;
  final VoidCallback? onBack;
  final BackInterceptController? backController;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: ReceiptScannerPanel(
        onSaved: onReceiptSaved,
        onBack: onBack,
        backController: backController,
      ),
    );
  }
}
