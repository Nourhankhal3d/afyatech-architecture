import 'package:flutter/material.dart';

import 'package:afyatech_architecture/IdentityModule/Logic/admin_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-008 to FR-010, FR-124: pending doctors, approve or reject. Only an administrator can
/// change the status (SEC-3, enforced by the Security Rules).
class VerificationQueueScreen extends StatefulWidget {
  const VerificationQueueScreen({super.key});

  @override
  State<VerificationQueueScreen> createState() =>
      _VerificationQueueScreenState();
}

class _VerificationQueueScreenState extends State<VerificationQueueScreen> {
  AdminViewModel? _vm;
  Stream<List<Map<String, dynamic>>>? _stream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _vm ??= AdminViewModel(d.verification, d.staff);
    _stream ??= d.doctors.watchPending();
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _act(Future<void> Function() f) async {
    await f();
    if (mounted)
      showSnack(
        context,
        _vm!.error == null ? (_vm!.info ?? 'Done.') : errorText(_vm!.error!),
      );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Verification queue')),
    body: ListenableBuilder(
      listenable: _vm!,
      builder: (context, _) => Column(
        children: [
          if (_vm!.busy) const LinearProgressIndicator(),
          Expanded(
            child: StreamList<Map<String, dynamic>>(
              stream: _stream!,
              emptyText: 'No doctors are waiting for verification.',
              itemBuilder: (context, d) => AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (d['name'] as String?) ?? d['id'] as String,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text((d['specialty'] as String?) ?? ''),
                    Row(
                      children: [
                        TextButton(
                          onPressed: _vm!.busy
                              ? null
                              : () =>
                                    _act(() => _vm!.approve(d['id'] as String)),
                          child: const Text('Approve'),
                        ),
                        TextButton(
                          onPressed: _vm!.busy
                              ? null
                              : () =>
                                    _act(() => _vm!.reject(d['id'] as String)),
                          child: const Text('Reject'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
