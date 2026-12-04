import 'package:flutter/material.dart';

/// Receptionist scans the patient QR card (FR-095 to FR-097).
/// Skeleton: layout and data binding still to be built.
class QRScannerScreen extends StatelessWidget {
  const QRScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QRScannerScreen')),
      body: const Center(child: Text('QRScannerScreen')),
    );
  }
}
