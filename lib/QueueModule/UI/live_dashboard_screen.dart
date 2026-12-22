import 'package:flutter/material.dart';

import 'package:afyatech_architecture/MedicalFileModule/UI/medical_file_screen.dart';
import 'package:afyatech_architecture/MedicalFileModule/UI/visit_screen.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Logic/queue_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Live queue for staff (FR-065, FR-081, FR-082 to FR-089).
/// Doctor: one queue (`<doctorId>_<branchId>`), call next, open the file, start the visit.
/// Receptionist: every queue of a branch: mark late, priority, rejoin. Clinic payment and
/// check-in happen before a patient is in the queue (see BranchBookingsScreen).
class LiveDashboardScreen extends StatefulWidget {
  const LiveDashboardScreen({
    super.key,
    required this.session,
    required this.branchId,
  });

  final Session session;
  final String branchId;

  @override
  State<LiveDashboardScreen> createState() => _LiveDashboardScreenState();
}

class _LiveDashboardScreenState extends State<LiveDashboardScreen> {
  QueueViewModel? _vm;

  bool get _isDoctor => widget.session.role == 'doctor';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_vm != null) return;
    final d = AppScope.of(context);
    _vm = QueueViewModel(
      d.queue,
      d.queueService,
      d.notifications,
      d.medicalFiles,
      d.backend,
    );
    if (_isDoctor) {
      _vm!.listen('${widget.session.uid}_${widget.branchId}');
      _vm!.consume(d.visitService.visitCompleted);
    } else {
      _watchBranch(d);
    }
  }

  // The receptionist watches the whole branch; QueueViewModel.listen takes one queue id, so the
  // branch stream is read here and handed to the same list.
  Stream<List<QueueEntryModel>>? _branchStream;
  void _watchBranch(AppDependencies d) =>
      _branchStream = d.queue.watchBranch(widget.branchId);

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _rejoin(QueueEntryModel e) async {
    final present = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Is the patient at the clinic?'),
        content: const Text(
          'A late patient gets a new turn only after you confirm they are present.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Not yet'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Present'),
          ),
        ],
      ),
    );
    if (present != true) return;
    await _vm!.rejoinLate(e.id, presentAtClinic: true);
    if (mounted)
      showSnack(
        context,
        _vm!.error == null
            ? 'Patient rejoined the queue.'
            : errorText(_vm!.error!),
      );
  }

  Future<void> _priority(QueueEntryModel e) async {
    final c = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move to priority queue'),
        content: TextField(
          controller: c,
          decoration: const InputDecoration(labelText: 'Reason (required)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('Move'),
          ),
        ],
      ),
    );
    c.dispose();
    if (reason == null) return;
    await _vm!.moveToPriority(
      e,
      reason: reason,
      actorRole: widget.session.role,
    );
    if (mounted)
      showSnack(
        context,
        _vm!.error == null
            ? 'Moved to the priority queue.'
            : errorText(_vm!.error!),
      );
  }

  Widget _list(List<QueueEntryModel> all) {
    final vm = _vm!;
    final entries = [
      ...all.where(
        (e) =>
            e.status != QueueEntryStatus.done &&
            e.status != QueueEntryStatus.removed,
      ),
    ]..sort((a, b) => a.checkedInAt.compareTo(b.checkedInAt));
    if (entries.isEmpty) return const StateView.empty('The queue is empty.');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final e in entries)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${e.queueType == QueueType.priority ? 'Priority • ' : ''}${e.status.name}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text('Checked in ${formatDateTime(e.checkedInAt)}'),
                Wrap(
                  spacing: 8,
                  children: [
                    if (_isDoctor && e.status == QueueEntryStatus.called) ...[
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MedicalFileScreen(
                              session: widget.session,
                              patientId: e.patientId,
                            ),
                          ),
                        ),
                        child: const Text('Medical file'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                VisitScreen(session: widget.session, entry: e),
                          ),
                        ),
                        child: const Text('Visit'),
                      ),
                    ],
                    if (!_isDoctor) ...[
                      if (e.status == QueueEntryStatus.waiting)
                        TextButton(
                          onPressed: () => vm.markLate(e),
                          child: const Text('Mark late'),
                        ),
                      if (e.status == QueueEntryStatus.waiting &&
                          e.queueType == QueueType.regular)
                        TextButton(
                          onPressed: () => _priority(e),
                          child: const Text('Priority'),
                        ),
                      if (e.status == QueueEntryStatus.late)
                        TextButton(
                          onPressed: () => _rejoin(e),
                          child: const Text('Rejoin'),
                        ),
                    ],
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm!;
    return Scaffold(
      appBar: AppBar(title: Text(_isDoctor ? 'My queue' : 'Branch queue')),
      floatingActionButton: _isDoctor
          ? ListenableBuilder(
              listenable: vm,
              builder: (_, __) => FloatingActionButton.extended(
                onPressed: vm.busy || vm.next == null
                    ? null
                    : () => vm.callNext(doctorId: widget.session.uid),
                label: const Text('Next patient'),
                icon: const Icon(Icons.campaign),
              ),
            )
          : null,
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          return Column(
            children: [
              if (vm.busy) const LinearProgressIndicator(),
              if (vm.error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    errorText(vm.error!),
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              Expanded(
                child: _isDoctor
                    ? _list(vm.entries)
                    : StreamBuilder<List<QueueEntryModel>>(
                        stream: _branchStream,
                        builder: (context, snap) {
                          if (snap.hasError)
                            return StateView.error(errorText(snap.error!));
                          if (!snap.hasData) return const StateView.loading();
                          return _list(snap.data!);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
