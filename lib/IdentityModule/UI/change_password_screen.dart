import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-004: change the password. Firebase asks for the current password again before it allows it.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_next.text.length < 6) {
      showSnack(context, 'The new password needs at least 6 characters.');
      return;
    }
    if (_next.text != _confirm.text) {
      showSnack(context, 'The passwords do not match.');
      return;
    }
    setState(() => _busy = true);
    try {
      await AppScope.of(context).auth.changePassword(_current.text, _next.text);
      if (!mounted) return;
      showSnack(context, 'Password changed.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change Password')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final (c, l) in [
          (_current, 'Current Password'),
          (_next, 'New Password'),
          (_confirm, 'Confirm New Password'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: c,
              obscureText: true,
              decoration: InputDecoration(labelText: l),
            ),
          ),
        const SizedBox(height: 12),
        OrangeButton(
          label: _busy ? 'Saving...' : 'Update Password',
          onPressed: _busy ? null : _save,
        ),
      ],
    ),
  );
}
