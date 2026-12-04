import 'package:afyatech_architecture/ReportingModule/Data/report_repository.dart';

class DailyReport {
  const DailyReport({
    required this.day,
    required this.bookings,
    required this.attendance,
    required this.payments,
  });

  final DateTime day;
  final int bookings;
  final int attendance;
  final int payments;
}

class ReportService {
  ReportService(this._repo);

  final ReportRepository _repo;

  /// FR-112 to FR-116. [permittedBranchIds] are the branches of the doctor's own clinics or the
  /// receptionist's workplace; asking for any other branch is refused.
  ///
  /// A doctor must pass his or her own [doctorId] (FR-115): the figures then cover that doctor's
  /// own bookings, queue entries and payments only. This is also what the Security Rules allow a
  /// doctor to query. A receptionist or an administrator leaves it null.
  Future<DailyReport> dailyReport({
    required DateTime day,
    required List<String> permittedBranchIds,
    List<String>? requestedBranchIds,
    String? doctorId,
  }) async {
    final branches = requestedBranchIds ?? permittedBranchIds;
    if (branches.isEmpty || branches.any((b) => !permittedBranchIds.contains(b))) {
      throw StateError('Report requested for a branch outside the permitted scope');
    }
    final bookings = await _repo.countForDay(
        collection: 'bookings', dateField: 'slotStart', branchIds: branches, day: day, doctorId: doctorId);
    final attendance = await _repo.countForDay(
        collection: 'queue_entries', dateField: 'checkedInAt', branchIds: branches, day: day, status: 'done', doctorId: doctorId);
    final payments = await _repo.countForDay(
        collection: 'payments', dateField: 'paidAt', branchIds: branches, day: day, status: 'paid', doctorId: doctorId);
    return DailyReport(day: day, bookings: bookings, attendance: attendance, payments: payments);
  }
}
