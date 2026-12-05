import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-123: the doctor's subscription invoices, as written by the server.
class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key, required this.session});

  final Session session;

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  Stream<List<Map<String, dynamic>>>? _stream;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Invoices')),
        body: StreamList<Map<String, dynamic>>(
          stream: _stream ??= AppScope.of(context).invoices.watchFor(widget.session.uid),
          emptyText: 'You have no invoices yet.',
          itemBuilder: (context, i) => AppCard(
            child: ListTile(
              title: Text(formatMoney((i['amountPiasters'] as num).toInt())),
              subtitle: Text('${toDate(i['periodStart']) != null ? formatDateTime(toDate(i['periodStart'])!) : ''} → ${toDate(i['periodEnd']) != null ? formatDateTime(toDate(i['periodEnd'])!) : ''}'),
            ),
          ),
        ),
      );
}
