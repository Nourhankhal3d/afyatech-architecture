import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ReportingModule/Logic/report_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-112 to FR-116: bookings, attendance and payments of one day. The server decides what the
/// caller may see (a doctor: own records; a receptionist: own branches; an administrator: all).
/// A receptionist's branches come from the account; doctors and administrators choose from the
/// branch list.
class DailyReportScreen extends StatefulWidget {
  const DailyReportScreen({super.key, required this.session});

  final Session session;

  @override
  State<DailyReportScreen> createState() => _DailyReportScreenState();
}

class _DailyReportScreenState extends State<DailyReportScreen> {
  ReportViewModel? _vm;
  DateTime _day = DateTime.now();
  final _selected = <String>{};
  Stream<List<Map<String, dynamic>>>? _branches;

  bool get _fixedBranches => widget.session.role == 'receptionist';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _vm ??= ReportViewModel(d.reportService);
    _branches ??= d.clinics.watchBranches();
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (p != null) setState(() => _day = p);
  }

  void _load() => _vm!.load(
    day: _day,
    branchIds: _fixedBranches ? widget.session.branchIds : _selected.toList(),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Daily report')),
    body: ListenableBuilder(
      listenable: _vm!,
      builder: (context, _) {
        final vm = _vm!;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Day: ${_day.year}-${_day.month.toString().padLeft(2, '0')}-${_day.day.toString().padLeft(2, '0')}',
                    ),
                  ),
                  TextButton(onPressed: _pick, child: const Text('Change')),
                ],
              ),
            ),
            if (!_fixedBranches)
              StreamBuilder<List<Map<String, dynamic>>>(
                stream: _branches,
                builder: (context, snap) {
                  if (!snap.hasData) return const SizedBox.shrink();
                  return AppCard(
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final b in snap.data!)
                          FilterChip(
                            label: Text(
                              (b['name'] as String?) ?? b['id'] as String,
                            ),
                            selected: _selected.contains(b['id']),
                            onSelected: (v) => setState(
                              () => v
                                  ? _selected.add(b['id'] as String)
                                  : _selected.remove(b['id']),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            FilledButton(
              onPressed: vm.busy ? null : _load,
              child: const Text('Show report'),
            ),
            if (vm.busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (vm.error != null)
              AppCard(
                child: Text(
                  errorText(vm.error!),
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            if (vm.report != null) ...[
              AppCard(
                child: ListTile(
                  title: const Text('Bookings'),
                  trailing: Text('${vm.report!.bookings}'),
                ),
              ),
              AppCard(
                child: ListTile(
                  title: const Text('Attendance'),
                  trailing: Text('${vm.report!.attendance}'),
                ),
              ),
              AppCard(
                child: ListTile(
                  title: const Text('Payments'),
                  trailing: Text('${vm.report!.payments}'),
                ),
              ),
            ],
          ],
        );
      },
    ),
  );
}
