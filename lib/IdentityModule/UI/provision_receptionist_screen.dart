import 'package:flutter/material.dart';

import 'package:afyatech_architecture/IdentityModule/Logic/admin_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// SEC-1: an administrator gives an existing account the receptionist role and its branches
/// (callable `provisionReceptionistFn`; the server checks the caller and the branches).
class ProvisionReceptionistScreen extends StatefulWidget {
  const ProvisionReceptionistScreen({super.key});

  @override
  State<ProvisionReceptionistScreen> createState() =>
      _ProvisionReceptionistScreenState();
}

class _ProvisionReceptionistScreenState
    extends State<ProvisionReceptionistScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _selected = <String>{};
  AdminViewModel? _vm;
  Stream<List<Map<String, dynamic>>>? _branches;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _vm ??= AdminViewModel(d.verification, d.staff);
    _branches ??= d.clinics.watchBranches();
  }

  @override
  void dispose() {
    _email.dispose();
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_selected.isEmpty)
      return showSnack(context, 'Choose at least one branch.');
    await _vm!.provisionReceptionist(_email.text.trim(), _selected.toList());
    if (mounted)
      showSnack(
        context,
        _vm!.error == null
            ? 'Receptionist provisioned.'
            : errorText(_vm!.error!),
      );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add receptionist')),
    body: ListenableBuilder(
      listenable: _vm!,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Form(
            key: _form,
            child: TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Account email'),
              validator: (v) => (v == null || !v.contains('@'))
                  ? 'Enter a valid email'
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _branches,
            builder: (context, snap) {
              if (snap.hasError) return StateView.error(errorText(snap.error!));
              if (!snap.hasData) return const StateView.loading();
              if (snap.data!.isEmpty)
                return const StateView.empty('Create a branch first.');
              return AppCard(
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final b in snap.data!)
                      FilterChip(
                        label: Text(
                          (b['name'] as String?) ?? b['id'] as String,
                        ),
                        selected: _selected.contains(b['id']),
                        onSelected: (v) => setState(
                          () => v
                              ? _selected.add(b['id'] as String)
                              : _selected.remove(b['id']),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          FilledButton(
            onPressed: _vm!.busy ? null : _submit,
            child: _vm!.busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Provision'),
          ),
        ],
      ),
    ),
  );
}
