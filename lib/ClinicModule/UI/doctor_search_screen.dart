import 'package:flutter/material.dart';

/// Patient searches doctors by name or specialty (FR-029, FR-030).
/// Skeleton: layout and data binding still to be built.
class DoctorSearchScreen extends StatelessWidget {
  const DoctorSearchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('DoctorSearchScreen')),
      body: const Center(child: Text('DoctorSearchScreen')),
    );
  }
}
