import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_dependencies.dart';

/// Shows a doctor's name from `doctors/{id}` (readable by any signed-in user).
class DoctorName extends StatelessWidget {
  const DoctorName(this.doctorId, {super.key, this.style});

  final String doctorId;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
        future: AppScope.of(context).doctors.get(doctorId),
        builder: (context, snap) =>
            Text((snap.data?['name'] as String?) ?? 'Doctor', style: style ?? const TextStyle(fontWeight: FontWeight.bold)),
      );
}
