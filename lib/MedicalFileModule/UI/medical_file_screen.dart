import 'package:flutter/material.dart';

import 'package:afyatech_architecture/MedicalFileModule/Logic/medical_file_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-095 to FR-099: opens a medical file. A patient reads his or her own; a doctor reads a
/// patient's file only while the server-rule grant exists (after calling the patient). Each open
/// is audited by MedicalFileService, and a denial is shown as such.
class MedicalFileScreen extends StatefulWidget {
  const MedicalFileScreen({
    super.key,
    required this.session,
    required this.patientId,
  });

  final Session session;
  final String patientId;

  @override
  State<MedicalFileScreen> createState() => _MedicalFileScreenState();
}

class _MedicalFileScreenState extends State<MedicalFileScreen> {
  MedicalFileViewModel? _vm;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_vm == null) {
      _vm = MedicalFileViewModel(AppScope.of(context).medicalFiles);
      _vm!.load(
        actorId: widget.session.uid,
        actorRole: widget.session.role,
        patientId: widget.patientId,
      );
    }
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Medical file')),
    body: ListenableBuilder(
      listenable: _vm!,
      builder: (context, _) {
        final vm = _vm!;
        if (vm.busy) return const StateView.loading();
        if (vm.error != null)
          return StateView.error('You do not have access to this file.');
        final file = vm.file;
        if (file == null || file.isEmpty)
          return const StateView.empty('The medical file is empty.');
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final e in file.entries)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.key,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text('${e.value}'),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}
