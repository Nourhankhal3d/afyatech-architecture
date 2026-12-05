import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Administrator: list and create branches (`branches`, written by administrators only).
class BranchesScreen extends StatefulWidget {
  const BranchesScreen({super.key});

  @override
  State<BranchesScreen> createState() => _BranchesScreenState();
}

class _BranchesScreenState extends State<BranchesScreen> {
  Stream<List<Map<String, dynamic>>>? _stream;

  Future<void> _add() async {
    final name = TextEditingController();
    final address = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('New branch'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: address,
              decoration: const InputDecoration(labelText: 'Address'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    final n = name.text.trim();
    final a = address.text.trim();
    name.dispose();
    address.dispose();
    if (ok != true || !mounted) return;
    if (n.isEmpty) return showSnack(context, 'The name is required.');
    try {
      final clinics = AppScope.of(context).clinics;
      await clinics.saveBranch(clinics.newBranchId(), {
        'name': n,
        'address': a,
      });
      if (mounted) showSnack(context, 'Branch created.');
    } catch (_) {
      if (mounted) showSnack(context, errorText('permissionDenied'));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Branches')),
    floatingActionButton: FloatingActionButton(
      onPressed: _add,
      child: const Icon(Icons.add),
    ),
    body: StreamList<Map<String, dynamic>>(
      stream: _stream ??= AppScope.of(context).clinics.watchBranches(),
      emptyText: 'No branches yet.',
      itemBuilder: (context, b) => AppCard(
        child: ListTile(
          title: Text((b['name'] as String?) ?? ''),
          subtitle: Text((b['address'] as String?) ?? ''),
        ),
      ),
    ),
  );
}
