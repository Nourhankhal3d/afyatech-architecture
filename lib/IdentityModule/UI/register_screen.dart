import 'package:flutter/material.dart';

import 'package:afyatech_architecture/IdentityModule/Logic/register_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';

/// Patient and doctor registration (FR-001, FR-005). A doctor is created as pending and waits
/// for the administrator's verification (FR-006 to FR-010). Receptionists are provisioned by an
/// administrator and cannot register here.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _specialty = TextEditingController();
  bool _doctor = false;
  RegisterViewModel? _vm;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _vm ??= RegisterViewModel(d.auth, d.users, d.verification);
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _specialty]) {
      c.dispose();
    }
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    await _vm!.register(
      email: _email.text.trim(),
      password: _password.text,
      name: _name.text.trim(),
      asDoctor: _doctor,
      specialty: _doctor ? _specialty.text.trim() : null,
    );
    if (mounted && _vm!.done) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm!;
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? 'Required' : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Create an account')),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Form(
              key: _form,
              child: Column(
                children: [
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: required,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Enter a valid email'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                    validator: (v) => (v == null || v.length < 6)
                        ? 'At least 6 characters'
                        : null,
                  ),
                  SwitchListTile(
                    value: _doctor,
                    onChanged: (v) => setState(() => _doctor = v),
                    title: const Text('I am a doctor'),
                    subtitle: const Text(
                      'Doctor accounts are verified by an administrator.',
                    ),
                  ),
                  if (_doctor)
                    TextFormField(
                      controller: _specialty,
                      decoration: const InputDecoration(labelText: 'Specialty'),
                      validator: required,
                    ),
                ],
              ),
            ),
            if (vm.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Could not create the account. The email may already be in use.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: vm.busy ? null : _submit,
              child: vm.busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Register'),
            ),
          ],
        ),
      ),
    );
  }
}
