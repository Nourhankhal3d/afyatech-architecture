import 'package:flutter/material.dart';

/// FR-106: the doctor issues a digital prescription (optional).
class PrescriptionFormWidget extends StatefulWidget {
  const PrescriptionFormWidget({super.key, required this.onIssue});

  final void Function(List<Map<String, dynamic>> medications) onIssue;

  @override
  State<PrescriptionFormWidget> createState() => _PrescriptionFormWidgetState();
}

class _PrescriptionFormWidgetState extends State<PrescriptionFormWidget> {
  final _name = TextEditingController();
  final _dosage = TextEditingController();
  final _medications = <Map<String, dynamic>>[];

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    super.dispose();
  }

  void _add() {
    if (_name.text.trim().isEmpty) return;
    setState(
      () => _medications.add({
        'name': _name.text.trim(),
        'dosage': _dosage.text.trim(),
      }),
    );
    _name.clear();
    _dosage.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final m in _medications)
          ListTile(
            title: Text('${m['name']}'),
            subtitle: Text('${m['dosage']}'),
          ),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Medication'),
        ),
        TextField(
          controller: _dosage,
          decoration: const InputDecoration(labelText: 'Dosage'),
        ),
        Row(
          children: [
            TextButton(onPressed: _add, child: const Text('Add')),
            FilledButton(
              onPressed: _medications.isEmpty
                  ? null
                  : () => widget.onIssue(List.of(_medications)),
              child: const Text('Issue prescription'),
            ),
          ],
        ),
      ],
    );
  }
}
