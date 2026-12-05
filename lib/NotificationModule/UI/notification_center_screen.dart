import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/widgets.dart';

/// FR-072 to FR-077: the notification list. Nothing can be listed yet: the data model has no
/// per-user notification collection, and no push or SMS provider (FCM, SMS gateway) exists to
/// send them. `notification_logs` is an administrator-only delivery log (FR-127), not an inbox.
/// This screen says so instead of showing invented items.
class NotificationCenterScreen extends StatelessWidget {
  const NotificationCenterScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: const StateView.empty(
      'Notifications are not available yet. They need a push and SMS provider to be set up.',
    ),
  );
}
