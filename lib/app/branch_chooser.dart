import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Lists branches (optionally only [onlyIds], for a receptionist's own branches) and opens
/// [builder] for the chosen one.
class BranchChooser extends StatefulWidget {
  const BranchChooser({
    super.key,
    required this.title,
    required this.builder,
    this.onlyIds,
  });

  final String title;
  final Widget Function(String branchId) builder;
  final List<String>? onlyIds;

  @override
  State<BranchChooser> createState() => _BranchChooserState();
}

class _BranchChooserState extends State<BranchChooser> {
  Stream<List<Map<String, dynamic>>>? _stream;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: StreamList<Map<String, dynamic>>(
      stream: _stream ??= AppScope.of(context).clinics.watchBranches(),
      emptyText: 'No branches exist yet. An administrator creates them.',
      transform: (all) => [
        for (final b in all)
          if (widget.onlyIds == null || widget.onlyIds!.contains(b['id'])) b,
      ],
      itemBuilder: (context, b) => AppCard(
        child: ListTile(
          title: Text((b['name'] as String?) ?? b['id'] as String),
          subtitle: Text((b['address'] as String?) ?? ''),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => widget.builder(b['id'] as String),
            ),
          ),
        ),
      ),
    ),
  );
}
