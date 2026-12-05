import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/widgets.dart';

/// FR-126: system monitoring. `CloudMonitoringClient` is a port only; no Cloud Monitoring
/// integration or backend function exists, so there is nothing real to show. The screen says so.
class MonitoringScreen extends StatelessWidget {
  const MonitoringScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Monitoring')),
    body: const StateView.empty(
      'System monitoring is not available yet. It needs a Cloud Monitoring integration.',
    ),
  );
}
