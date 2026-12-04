import 'package:flutter/material.dart';

/// Patient sees queue number, patients ahead and expected entry time (FR-066 to FR-068).
/// Skeleton: layout and data binding still to be built.
class QueueStatusScreen extends StatelessWidget {
  const QueueStatusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QueueStatusScreen')),
      body: const Center(child: Text('QueueStatusScreen')),
    );
  }
}
