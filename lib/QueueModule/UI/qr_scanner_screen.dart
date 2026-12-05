import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/widgets.dart';

/// QR check-in. Not built: it needs a camera/QR package and a decision on what the QR code
/// contains and who shows it; no requirement fixes either. Check-in works through the queue
/// screen (patient) and BranchBookingsScreen (receptionist). Not linked from any screen.
class QrScannerScreen extends StatelessWidget {
  const QrScannerScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scan QR code')),
        body: const StateView.empty('QR check-in is not available yet.'),
      );
}
