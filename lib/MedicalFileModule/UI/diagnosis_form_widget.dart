import 'package:flutter/material.dart';

/// FR-105: the doctor records a diagnosis (optional).
class DiagnosisFormWidget extends StatefulWidget {
  const DiagnosisFormWidget({super.key, required this.onSave});

  final void Function(String diagnosis) onSave;

  @override
  State<DiagnosisFormWidget> createState() => _DiagnosisFormWidgetState();
}

class _DiagnosisFormWidgetState extends State<DiagnosisFormWidget> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _text,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Diagnosis'),
        ),
        FilledButton(
          onPressed: () => widget.onSave(_text.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
