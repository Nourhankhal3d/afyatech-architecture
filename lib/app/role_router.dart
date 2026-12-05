import 'package:flutter/material.dart';

import 'package:afyatech_architecture/AuditModule/UI/admin_console_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/doctor_home_screen.dart';
import 'package:afyatech_architecture/BookingModule/UI/reception_home_screen.dart';
import 'package:afyatech_architecture/IdentityModule/UI/login_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/patient_home_screen.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Signed out -> login. Signed in -> the home screen of the role stored in `users/{uid}`.
/// The role comes from the server's record; a user without one gets a message, not a guess.
class RoleRouter extends StatelessWidget {
  const RoleRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    return StreamBuilder<String?>(
      stream: deps.auth.uidChanges,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting)
          return const Scaffold(body: StateView.loading());
        final uid = snap.data;
        if (uid == null) return const LoginScreen();
        return FutureBuilder<Map<String, dynamic>?>(
          key: ValueKey(uid),
          future: deps.users.get(uid),
          builder: (context, user) {
            if (user.connectionState != ConnectionState.done)
              return const Scaffold(body: StateView.loading());
            if (user.hasError)
              return _Blocked(message: errorText(user.error!), deps: deps);
            final session = Session.fromUser(uid, user.data);
            if (session == null) {
              return _Blocked(
                message:
                    'This account has no role yet. Contact an administrator.',
                deps: deps,
              );
            }
            return switch (session.role) {
              'patient' => PatientHomeScreen(session: session),
              'doctor' => DoctorHomeScreen(session: session),
              'receptionist' => ReceptionHomeScreen(session: session),
              'administrator' => AdminConsoleScreen(session: session),
              _ => _Blocked(message: 'Unknown role.', deps: deps),
            };
          },
        );
      },
    );
  }
}

class _Blocked extends StatelessWidget {
  const _Blocked({required this.message, required this.deps});

  final String message;
  final AppDependencies deps;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AfyaTech')),
    body: Column(
      children: [
        Expanded(child: StateView.error(message)),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: deps.auth.signOut,
            child: const Text('Sign out'),
          ),
        ),
      ],
    ),
  );
}
