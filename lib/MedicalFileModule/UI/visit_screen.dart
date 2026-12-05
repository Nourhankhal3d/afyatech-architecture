import 'package:flutter/material.dart';

import 'package:afyatech_architecture/MedicalFileModule/Logic/visit_view_model.dart';
import 'package:afyatech_architecture/MedicalFileModule/UI/diagnosis_form_widget.dart';
import 'package:afyatech_architecture/MedicalFileModule/UI/prescription_form_widget.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-100 to FR-107: start the visit of a called patient, record a diagnosis and prescription
/// (both optional), and complete it. Completion needs the fee to be recorded (FR-043).
class VisitScreen extends StatefulWidget {
  const VisitScreen({super.key, required this.session, required this.entry});

  final Session session;
  final QueueEntryModel entry;

  @override
  State<VisitScreen> createState() => _VisitScreenState();
}

class _VisitScreenState extends State<VisitScreen> {
  VisitViewModel? _vm;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _vm ??= VisitViewModel(AppScope.of(context).visitService);
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  String _msg(String key) => key == 'payment_required'
      ? 'The payment must be recorded before the visit is completed.'
      : errorText(key);

  @override
  Widget build(BuildContext context) {
    final id = widget.entry.id; // the visit id is the booking id
    return Scaffold(
      appBar: AppBar(title: const Text('Visit')),
      body: ListenableBuilder(
        listenable: _vm!,
        builder: (context, _) {
          final vm = _vm!;
          if (vm.completed) return const StateView.empty('Visit completed.');
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (vm.busy) const LinearProgressIndicator(),
              if (vm.error != null)
                AppCard(
                  child: Text(
                    _msg(vm.error!),
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              if (vm.info != null) AppCard(child: Text(vm.info!)),
              if (!vm.started)
                FilledButton(
                  onPressed: vm.busy
                      ? null
                      : () => vm.start(
                          bookingId: id,
                          patientId: widget.entry.patientId,
                          doctorId: widget.session.uid,
                        ),
                  child: const Text('Start visit'),
                )
              else ...[
                AppCard(
                  child: DiagnosisFormWidget(
                    onSave: (t) => vm.saveDiagnosis(id, t),
                  ),
                ),
                AppCard(
                  child: PrescriptionFormWidget(
                    onIssue: (m) => vm.issuePrescription(id, m),
                  ),
                ),
                FilledButton(
                  onPressed: vm.busy ? null : () => vm.complete(id),
                  child: const Text('Complete visit'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
