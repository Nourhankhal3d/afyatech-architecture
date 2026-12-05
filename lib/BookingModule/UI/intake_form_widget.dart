import 'package:flutter/material.dart';

/// FR-036: intake form shown during online booking. The answers are stored on the
/// booking; the receptionist decides priority from them (FR-037).
class IntakeFormWidget extends StatefulWidget {
  const IntakeFormWidget({super.key, required this.onSubmit});

  final void Function(Map<String, dynamic> answers) onSubmit;

  @override
  State<IntakeFormWidget> createState() => _IntakeFormWidgetState();
}

class _IntakeFormWidgetState extends State<IntakeFormWidget> {
  final _reason = TextEditingController();
  bool _urgent = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _reason,
          decoration: const InputDecoration(labelText: 'Reason for visit'),
        ),
        CheckboxListTile(
          value: _urgent,
          onChanged: (v) => setState(() => _urgent = v ?? false),
          title: const Text('Urgent symptoms'),
        ),
        FilledButton(
          onPressed: () => widget.onSubmit({
            'reason': _reason.text.trim(),
            'urgent': _urgent,
          }),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}
