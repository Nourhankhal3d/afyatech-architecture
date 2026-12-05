import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-125: the latest audit entries (administrators only; the Security Rules refuse everyone else).
class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  Stream<List<Map<String, dynamic>>>? _stream;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Audit log')),
    body: StreamList<Map<String, dynamic>>(
      stream: _stream ??= AppScope.of(context).auditLogs.watchRecent(),
      emptyText: 'The audit log is empty.',
      itemBuilder: (context, e) => AppCard(
        child: ListTile(
          title: Text(
            '${e['action'] ?? ''}${e['allowed'] == false ? ' (denied)' : ''}',
          ),
          subtitle: Text(
            '${e['actorRole'] ?? e['actorId'] ?? ''} • ${toDate(e['at']) != null ? formatDateTime(toDate(e['at'])!) : ''}',
          ),
        ),
      ),
    ),
  );
}
