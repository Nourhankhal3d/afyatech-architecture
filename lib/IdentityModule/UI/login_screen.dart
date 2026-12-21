import 'package:flutter/material.dart';

import 'package:afyatech_architecture/IdentityModule/Logic/auth_view_model.dart';
import 'package:afyatech_architecture/IdentityModule/UI/register_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Sign in and password recovery (FR-002 to FR-004). On success the RoleRouter reacts to the
/// auth state; this screen does not navigate itself.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  AuthViewModel? _vm;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _vm ??= AuthViewModel(AppScope.of(context).auth);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    await _vm!.signIn(_email.text.trim(), _password.text);
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      showSnack(context, 'Enter your email first.');
      return;
    }
    await _vm!.sendPasswordReset(email);
    if (mounted && _vm!.error == null)
      showSnack(context, 'Password reset email sent.');
  }

  bool _hide = true;

  @override
  Widget build(BuildContext context) {
    final vm = _vm!;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: vm,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              children: [
                const SizedBox(height: 24),
                const AppLogo(size: 100),
                const SizedBox(height: 16),
                const Text(
                  'Afya Tech',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkTeal,
                  ),
                ),
                const Text(
                  'Your Health, Our Priority',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
                const SizedBox(height: 32),
                PillTabs(
                  left: 'Login',
                  right: 'Sign Up',
                  rightActive: false,
                  onLeft: () {},
                  onRight: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RegisterScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Form(
                  key: _form,
                  child: Column(
                    children: [
                      const FieldLabel('Email Address'),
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
                      const SizedBox(height: 18),
                      const FieldLabel('Password'),
                      TextFormField(
                        controller: _password,
                        obscureText: _hide,
                        decoration: pillDecoration(
                          'Enter your password',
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
                    ],
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: vm.busy ? null : _reset,
                    child: const Text(
                      'Forgot Password?',
                      style: TextStyle(color: AppColors.darkTeal),
                    ),
                  ),
                ),
                if (vm.error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Could not sign in. Check your email and password.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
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
                      : const Text('Login'),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Or continue with',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final (icon, label) in [
                      (Icons.g_mobiledata, 'Google'),
                      (Icons.apple, 'Apple'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: OutlinedButton.icon(
                            onPressed: () => showSnack(
                              context,
                              '$label sign-in is not available yet.',
                            ),
                            icon: Icon(icon),
                            label: Text(label),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
