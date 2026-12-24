import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/back_navigation_controller.dart';

import '../components/templates/index.dart';

class ScannerPage extends StatelessWidget {
  const ScannerPage({
    super.key,
    required this.onReceiptSaved,
    this.onBack,
    this.backController,
  });

  final VoidCallback onReceiptSaved;
  final VoidCallback? onBack;
  final BackInterceptController? backController;

  @override
  Widget build(BuildContext context) {
    return ScannerTemplate(
      onReceiptSaved: onReceiptSaved,
      onBack: onBack,
      backController: backController,
    );
  }
}
