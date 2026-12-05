import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';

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
  ReportService(this._backend);

  final BackendFunctionsClient _backend;

  /// FR-112 to FR-116. The server (`getDailyReport`) decides which branches the caller may see
  /// and, for a doctor, limits the figures to his or her own records (FR-115); a branch outside
  /// the caller's scope is refused with `permission-denied`. Nothing is counted in the client.
  Future<DailyReport> dailyReport({
    required DateTime day,
    required List<String> branchIds,
  }) async {
    final r = await _backend.dailyReport(
      _isoDay(day),
      branchIds,
      utcOffsetMinutes: day.timeZoneOffset.inMinutes,
    );
    return DailyReport(
      day: day,
      bookings: r.bookings,
      attendance: r.attendance,
      payments: r.payments,
    );
  }

  static String _isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
