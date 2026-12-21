import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Edit Personal Information: name, mobile number, blood type and age of `users/{uid}`.
/// The role and e-mail are not editable here (the rules also forbid changing the role).
class EditPersonalInfoScreen extends StatefulWidget {
  const EditPersonalInfoScreen({
    super.key,
    required this.session,
    required this.user,
  });

  final Session session;
  final Map<String, dynamic> user;

  static const bloodTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  @override
  State<EditPersonalInfoScreen> createState() => _EditPersonalInfoScreenState();
}

class _EditPersonalInfoScreenState extends State<EditPersonalInfoScreen> {
  late final _name = TextEditingController(
    text: widget.user['name'] as String? ?? '',
  );
  late final _phone = TextEditingController(
    text: widget.user['phone'] as String? ?? '',
  );
  late final _age = TextEditingController(
    text: widget.user['age']?.toString() ?? '',
  );
  late String? _blood = widget.user['bloodType'] as String?;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final age = _age.text.trim().isEmpty
        ? null
        : int.tryParse(_age.text.trim());
    if (_name.text.trim().isEmpty ||
        (_age.text.trim().isNotEmpty &&
            (age == null || age < 0 || age > 120))) {
      showSnack(context, 'Enter your name and a valid age.');
      return;
    }
    setState(() => _busy = true);
    try {
      await AppScope.of(context).users.save(widget.session.uid, {
        'name': _name.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
        if (_blood != null) 'bloodType': _blood,
        if (age != null) 'age': age,
      });
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit Personal Information')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Full Name'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Mobile Number'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _blood,
          decoration: const InputDecoration(labelText: 'Blood Type'),
          items: [
            for (final b in EditPersonalInfoScreen.bloodTypes)
              DropdownMenuItem(value: b, child: Text(b)),
          ],
          onChanged: (v) => setState(() => _blood = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _age,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Age'),
        ),
        const SizedBox(height: 24),
        OrangeButton(
          label: _busy ? 'Saving...' : 'Save Changes',
          onPressed: _busy ? null : _save,
        ),
      ],
    ),
  );
}
