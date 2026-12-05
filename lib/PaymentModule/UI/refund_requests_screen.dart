import 'package:flutter/material.dart';

import 'package:afyatech_architecture/PaymentModule/Logic/refund_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-055: pending refund requests for an administrator, processed by the server through the
/// payment gateway. Until a gateway is configured the server answers "not available yet".
class RefundRequestsScreen extends StatefulWidget {
  const RefundRequestsScreen({super.key});

  @override
  State<RefundRequestsScreen> createState() => _RefundRequestsScreenState();
}

class _RefundRequestsScreenState extends State<RefundRequestsScreen> {
  RefundViewModel? _vm;
  Stream<List<Map<String, dynamic>>>? _stream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _vm ??= RefundViewModel(d.refundService);
    _stream ??= d.payments.watchPendingRefunds();
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _process(String id) async {
    await _vm!.process(id);
    if (mounted)
      showSnack(
        context,
        _vm!.error == null ? 'Refund processed.' : errorText(_vm!.error!),
      );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Refund requests')),
    body: ListenableBuilder(
      listenable: _vm!,
      builder: (context, _) => Column(
        children: [
          if (_vm!.busy) const LinearProgressIndicator(),
          Expanded(
            child: StreamList<Map<String, dynamic>>(
              stream: _stream!,
              emptyText: 'No pending refund requests.',
              itemBuilder: (context, r) => AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatMoney((r['amountPiasters'] as num).toInt()),
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(110, 40),
                      ),
                      onPressed: _vm!.busy
                          ? null
                          : () => _process(r['id'] as String),
                      child: const Text('Process'),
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
