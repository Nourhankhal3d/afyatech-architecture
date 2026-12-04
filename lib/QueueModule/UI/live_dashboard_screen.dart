import 'package:flutter/material.dart';

/// Receptionist live queue: call next, mark late, move to priority (FR-080 to FR-083).
/// Skeleton: layout and data binding still to be built.
class LiveDashboardScreen extends StatelessWidget {
  const LiveDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LiveDashboardScreen')),
      body: const Center(child: Text('LiveDashboardScreen')),
    );
  }
}
