import 'package:flutter/material.dart';

import 'package:afyatech_architecture/IdentityModule/Logic/register_view_model.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';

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

  bool _hide = true;

  @override
  Widget build(BuildContext context) {
    final vm = _vm!;
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? 'Required' : null;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: vm,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              children: [
                const SizedBox(height: 16),
                const AppLogo(size: 80),
                const SizedBox(height: 12),
                const Text(
                  'Afya Tech',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkTeal,
                  ),
                ),
                const Text(
                  'Your Health, Our Priority',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
                const SizedBox(height: 24),
                PillTabs(
                  left: 'Login',
                  right: 'Sign Up',
                  rightActive: true,
                  onLeft: () => Navigator.of(context).maybePop(),
                  onRight: () {},
                ),
                const SizedBox(height: 24),
                Form(
                  key: _form,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _name,
                        decoration: pillDecoration(
                          'Enter your full name',
                          Icons.person_outline,
                        ),
                        validator: required,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: pillDecoration(
                          'Enter your email',
                          Icons.email_outlined,
                        ),
                        validator: (v) => (v == null || !v.contains('@'))
                            ? 'Enter a valid email'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        obscureText: _hide,
                        decoration: pillDecoration(
                          'Create a password',
                          Icons.lock_outline,
                          suffix: IconButton(
                            icon: Icon(
                              _hide ? Icons.visibility_off : Icons.visibility,
                              color: Colors.grey,
                            ),
                            onPressed: () => setState(() => _hide = !_hide),
                          ),
                        ),
                        validator: (v) => (v == null || v.length < 6)
                            ? 'At least 6 characters'
                            : null,
                      ),
                      SwitchListTile(
                        value: _doctor,
                        activeThumbColor: AppColors.darkTeal,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (v) => setState(() => _doctor = v),
                        title: const Text('I am a doctor'),
                        subtitle: const Text(
                          'Doctor accounts are verified by an administrator.',
                        ),
                      ),
                      if (_doctor)
                        TextFormField(
                          controller: _specialty,
                          decoration: pillDecoration(
                            'Your specialty',
                            Icons.medical_services_outlined,
                          ),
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
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: vm.busy ? null : _submit,
                  child: vm.busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Sign Up'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
