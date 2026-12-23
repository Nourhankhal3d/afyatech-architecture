// Renders the real screens with an in-memory Firestore and demo data, and writes PNGs to
// build/screenshots/. Not part of `flutter test` (it lives in tool/); CI runs it explicitly.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/AuditModule/UI/admin_console_screen.dart';
import 'package:afyatech_architecture/AuditModule/UI/audit_log_screen.dart';
import 'package:afyatech_architecture/AuditModule/UI/monitoring_screen.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/UI/branch_bookings_screen.dart';
import 'package:afyatech_architecture/BookingModule/UI/my_bookings_screen.dart';
import 'package:afyatech_architecture/BookingModule/UI/reception_booking_screen.dart';
import 'package:afyatech_architecture/BookingModule/UI/reception_home_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/branches_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/doctor_home_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/doctor_detail_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/doctor_profile_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/doctor_search_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/patient_home_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/patient_profile_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/schedule_editor_screen.dart';
import 'package:afyatech_architecture/IdentityModule/External/firebase_auth_client.dart';
import 'package:afyatech_architecture/IdentityModule/UI/login_screen.dart';
import 'package:afyatech_architecture/IdentityModule/UI/provision_receptionist_screen.dart';
import 'package:afyatech_architecture/IdentityModule/UI/register_screen.dart';
import 'package:afyatech_architecture/IdentityModule/UI/verification_queue_screen.dart';
import 'package:afyatech_architecture/MedicalFileModule/UI/medical_file_screen.dart';
import 'package:afyatech_architecture/MedicalFileModule/UI/visit_screen.dart';
import 'package:afyatech_architecture/NotificationModule/UI/notification_center_screen.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';
import 'package:afyatech_architecture/PaymentModule/UI/balance_screen.dart';
import 'package:afyatech_architecture/PaymentModule/UI/refund_requests_screen.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/UI/live_dashboard_screen.dart';
import 'package:afyatech_architecture/QueueModule/UI/qr_scanner_screen.dart';
import 'package:afyatech_architecture/QueueModule/UI/clinic_checkin_screen.dart';
import 'package:afyatech_architecture/QueueModule/UI/queue_status_screen.dart';
import 'package:afyatech_architecture/ReportingModule/UI/daily_report_screen.dart';
import 'package:afyatech_architecture/SubscriptionModule/UI/invoices_screen.dart';
import 'package:afyatech_architecture/SubscriptionModule/UI/subscription_screen.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_repository.dart';
import 'package:afyatech_architecture/ClinicModule/Data/clinic_repository.dart';
import 'package:afyatech_architecture/ClinicModule/Data/slot_repository.dart';
import 'package:afyatech_architecture/AuditModule/Data/audit_log_repository.dart';
import 'package:afyatech_architecture/IdentityModule/Data/doctor_repository.dart';
import 'package:afyatech_architecture/IdentityModule/Data/user_repository.dart';
import 'package:afyatech_architecture/MedicalFileModule/Data/medical_file_repository.dart';
import 'package:afyatech_architecture/MedicalFileModule/Data/visit_repository.dart';
import 'package:afyatech_architecture/PaymentModule/Data/balance_repository.dart';
import 'package:afyatech_architecture/PaymentModule/Data/payment_repository.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_repository.dart';
import 'package:afyatech_architecture/SubscriptionModule/Data/invoice_repository.dart';
import 'package:afyatech_architecture/SubscriptionModule/Data/subscription_repository.dart';
import 'package:afyatech_architecture/NotificationModule/Data/notification_repository.dart';
import 'package:afyatech_architecture/QueueModule/Data/priority_request_repository.dart';
import 'package:afyatech_architecture/ClinicModule/UI/patient_shell.dart';
import 'package:afyatech_architecture/ClinicModule/UI/rewards_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/edit_personal_info_screen.dart';
import 'package:afyatech_architecture/IdentityModule/UI/change_password_screen.dart';
import 'package:afyatech_architecture/MedicalFileModule/UI/medical_records_screen.dart';
import 'package:afyatech_architecture/QueueModule/UI/priority_request_screen.dart';
import 'package:afyatech_architecture/BookingModule/UI/appointment_confirmed_view.dart';
import 'package:afyatech_architecture/NotificationModule/Data/push_repository.dart';
import 'package:afyatech_architecture/app/lang.dart';
import 'package:afyatech_architecture/ETAModule/Data/location_repository.dart';
import 'package:afyatech_architecture/ETAModule/Logic/travel_predictor.dart';
import 'package:afyatech_architecture/ETAModule/UI/location_picker_screen.dart';
import 'package:latlong2/latlong.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/app_theme.dart';
import 'package:afyatech_architecture/app/session.dart';

class _FakeAuth implements FirebaseAuthClient {
  @override
  Stream<String?> get uidChanges => _once(null);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

/// Only the daily report is faked; every other backend call throws, so a screen that needs one
/// shows its real error state instead of invented success.
class _FakeBackend implements BackendFunctionsClient {
  @override
  Future<({int bookings, int attendance, int payments})> dailyReport(
    String day,
    List<String> branchIds, {
    int? utcOffsetMinutes,
  }) async => (bookings: 18, attendance: 14, payments: 11);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

/// Re-listenable single-event stream, like a Firestore snapshot stream called once per listener.
Stream<T> _once<T>(T v) => Stream<T>.multi((c) {
  c.add(v);
  c.close();
});

const patient = Session(uid: 'p1', role: 'patient', email: 'nourhan@example.com');
const doctor = Session(uid: 'd1', role: 'doctor');
const recep = Session(uid: 'r1', role: 'receptionist', branchIds: ['b1', 'b2']);
const admin = Session(uid: 'a1', role: 'administrator');

Timestamp ts(DateTime d) => Timestamp.fromDate(d);

/// In-memory stand-ins for the Firestore repositories, holding the demo data. A method a screen
/// needs but a fake does not implement throws, and the screenshot report records it.
class Demo {
  Demo() {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day);
    DateTime at(int h, [int m = 0]) => DateTime(tomorrow.year, tomorrow.month, tomorrow.day, h, m);
    branches = [
      {'id': 'b1', 'name': 'AfyaTech Smouha', 'address': '12 Smouha St, Alexandria'},
      {'id': 'b2', 'name': 'AfyaTech Sidi Gaber', 'address': '5 Mostafa Kamel Rd, Alexandria'},
    ];
    doctorDocs = {
      'd1': {'name': 'Dr. Ahmed Hassan', 'specialty': 'Cardiology', 'consultationFeePiasters': 30000, 'verificationStatus': 'approved'},
      'd2': {'name': 'Dr. Mona Saleh', 'specialty': 'Dermatology', 'consultationFeePiasters': 25000, 'verificationStatus': 'approved'},
      'd3': {'name': 'Dr. Omar Fathy', 'specialty': 'Pediatrics', 'verificationStatus': 'pending'},
      'd4': {'name': 'Dr. Salma Adel', 'specialty': 'Neurology', 'verificationStatus': 'pending'},
    };
    slots = [
      for (final (i, t) in [at(10), at(10, 30), at(11), at(11, 30)].indexed)
        {'id': 's$i', 'doctorId': 'd1', 'branchId': 'b1', 'start': ts(t), 'end': ts(t.add(const Duration(minutes: 30))), 'status': 'free'},
    ];
    BookingModel b(String id, String patient, String slot, DateTime t, BookingStatus st, BookingSource src) => BookingModel(
      id: id, patientId: patient, doctorId: 'd1', branchId: 'b1', slotId: slot, slotStart: t, status: st, source: src, heldAt: now,
    );
    bookings = [
      b('bk1', 'p1', 's9', at(9), BookingStatus.confirmed, BookingSource.app),
      b('bk2', 'p1', 's8', at(14), BookingStatus.paymentPending, BookingSource.app),
      b('bk3', 'p7', 's7', at(9, 30), BookingStatus.confirmed, BookingSource.reception),
      b('bk4', 'p8', 's6', at(10, 15), BookingStatus.paymentPending, BookingSource.reception),
    ];
    QueueEntryModel q(String id, String patient, QueueEntryStatus st, int minAgo, [QueueType type = QueueType.regular]) => QueueEntryModel(
      id: id, queueId: 'd1_b1', branchId: 'b1', patientId: patient, queueType: type, status: st,
      checkedInAt: now.subtract(Duration(minutes: minAgo)), calledAt: st == QueueEntryStatus.called ? now : null,
    );
    queueEntries = [
      q('bk1', 'p1', QueueEntryStatus.waiting, 12),
      q('q2', 'p7', QueueEntryStatus.called, 25),
      q('q3', 'p8', QueueEntryStatus.waiting, 8, QueueType.priority),
      q('q4', 'p9', QueueEntryStatus.late, 5),
    ];
    payments = {
      'bk1': {'status': 'paid', 'method': 'online', 'amountPiasters': 30000, 'bookingId': 'bk1'},
    };
    refunds = [
      {'id': 'rf1', 'status': 'pending', 'amountPiasters': 30000, 'bookingId': 'bk1', 'patientId': 'p1'},
      {'id': 'rf2', 'status': 'pending', 'amountPiasters': 25000, 'bookingId': 'bk9', 'patientId': 'p7'},
    ];
    subscription = Subscription(
      doctorId: 'd1',
      startDate: DateTime(now.year, now.month - 2, 1),
      paidUntil: DateTime(now.year, now.month + 1, 1),
    );
    invoices = [
      {'id': 'i1', 'doctorId': 'd1', 'amountPiasters': 50000, 'periodStart': ts(DateTime(now.year, now.month - 1, 1)), 'periodEnd': ts(DateTime(now.year, now.month, 1)), 'status': 'paid'},
      {'id': 'i2', 'doctorId': 'd1', 'amountPiasters': 50000, 'periodStart': ts(DateTime(now.year, now.month - 2, 1)), 'periodEnd': ts(DateTime(now.year, now.month - 1, 1)), 'status': 'paid'},
    ];
    audit = [
      {'id': 'l0', 'action': 'open_medical_file', 'actorRole': 'doctor', 'actorId': 'd1', 'allowed': true, 'at': ts(now)},
      {'id': 'l1', 'action': 'open_medical_file', 'actorRole': 'doctor', 'actorId': 'd2', 'allowed': false, 'at': ts(now.subtract(const Duration(minutes: 10)))},
      {'id': 'l2', 'action': 'doctor_approved', 'actorRole': 'administrator', 'actorId': 'a1', 'allowed': true, 'at': ts(now.subtract(const Duration(minutes: 20)))},
    ];
    medicalFile = {
      'Allergies': 'Penicillin',
      'Chronic conditions': 'Hypertension',
      'Last visit': 'Follow-up, blood pressure stable',
      'Current medication': 'Amlodipine 5 mg once daily',
    };
  }

  late final List<Map<String, dynamic>> branches;
  late final Map<String, Map<String, dynamic>> doctorDocs;
  late final List<Map<String, dynamic>> slots;
  late final List<BookingModel> bookings;
  late final List<QueueEntryModel> queueEntries;
  late final Map<String, Map<String, dynamic>> payments;
  late final List<Map<String, dynamic>> refunds;
  late final Subscription subscription;
  late final List<Map<String, dynamic>> invoices;
  late final List<Map<String, dynamic>> audit;
  late final Map<String, dynamic> medicalFile;

  AppDependencies dependencies() => AppDependencies(
    auth: _FakeAuth(),
    backend: _FakeBackend(),
    users: _Users(),
    doctors: _Doctors(this),
    clinics: _Clinics(this),
    balances: _Balances(),
    invoices: _Invoices(this),
    subscriptions: _Subscriptions(this),
    auditLogs: _Audit(this),
    bookings: _Bookings(this),
    slots: _Slots(this),
    queue: _Queue(this),
    payments: _Payments(this),
    medicalFileRepository: _Files(this),
    visits: _Visits(),
    notificationRepository: _Inbox(),
    locationRepository: _Locations(),
    pushRepository: _Push(),
    priorityRequestRepository: _Priority(),
  );
}

class _Users implements UserRepository {
  @override
  Future<Map<String, dynamic>?> get(String uid) async => _me;
  @override
  Stream<Map<String, dynamic>?> watch(String uid) => _once(_me);
  static const _me = {'role': 'patient', 'name': 'Nourhan Khaled', 'bloodType': 'O+', 'age': 24, 'phone': '01000000000', 'rewardPoints': 450};
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('UserRepository.${i.memberName}');
}

class _Doctors implements DoctorRepository {
  _Doctors(this.d);
  final Demo d;
  List<Map<String, dynamic>> _with(String status) => [
    for (final e in d.doctorDocs.entries)
      if (e.value['verificationStatus'] == status) {'id': e.key, ...e.value},
  ];
  @override
  Stream<List<Map<String, dynamic>>> watchPending() => _once(_with('pending'));
  @override
  Stream<List<Map<String, dynamic>>> watchApproved() => _once(_with('approved'));
  @override
  Future<Map<String, dynamic>?> get(String id) async => d.doctorDocs[id];
  @override
  Future<String?> getStatus(String id) async => d.doctorDocs[id]?['verificationStatus'] as String?;
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('DoctorRepository.${i.memberName}');
}

class _Clinics implements ClinicRepository {
  _Clinics(this.d);
  final Demo d;
  @override
  Stream<List<Map<String, dynamic>>> watchBranches() => _once(d.branches);
  @override
  Future<Map<String, dynamic>?> getBranch(String id) async => d.branches.where((b) => b['id'] == id).firstOrNull;
  @override
  Future<List<int>> scoresOf(String doctorId) async => [5, 4, 5, 5, 4];
  @override
  Future<List<Map<String, dynamic>>> reviewsOf(String doctorId) async => [
    {'patientName': 'Mona A.', 'score': 5, 'comment': 'Very attentive and on time.', 'createdAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 3)))},
    {'patientName': 'Omar S.', 'score': 4, 'comment': 'Clear explanation, short wait.', 'createdAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 9)))},
    {'score': 5, 'createdAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 20)))},
  ];
  @override
  Future<Map<String, ({double average, int count})>> ratingSummaries() async => {'d1': (average: 4.7, count: 3)};
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('ClinicRepository.${i.memberName}');
}

class _Balances implements BalanceRepository {
  @override
  Stream<int> watch(String patientId) => _once(12500);
  @override
  Future<int> get(String patientId) async => 12500;
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('BalanceRepository.${i.memberName}');
}

class _Invoices implements InvoiceRepository {
  _Invoices(this.d);
  final Demo d;
  @override
  Stream<List<Map<String, dynamic>>> watchFor(String doctorId) => _once(d.invoices);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('InvoiceRepository.${i.memberName}');
}

class _Subscriptions implements SubscriptionRepository {
  _Subscriptions(this.d);
  final Demo d;
  @override
  Future<Subscription?> get(String doctorId) async => d.subscription;
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('SubscriptionRepository.${i.memberName}');
}

class _Audit implements AuditLogRepository {
  _Audit(this.d);
  final Demo d;
  @override
  Stream<List<Map<String, dynamic>>> watchRecent({int limit = 50}) => _once(d.audit);
  @override
  Future<void> append(Map<String, dynamic> entry) async {}
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('AuditLogRepository.${i.memberName}');
}

class _Bookings implements BookingRepository {
  _Bookings(this.d);
  final Demo d;
  @override
  Stream<List<BookingModel>> watchForPatient(String id) => _once([for (final b in d.bookings) if (b.patientId == id) b]);
  @override
  Stream<BookingModel?> watchOne(String id) => _once(d.bookings.where((b) => b.id == id).firstOrNull);
  @override
  Stream<List<BookingModel>> watchForBranch(String id) => _once([for (final b in d.bookings) if (b.branchId == id) b]);
  @override
  String newId() => 'new';
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('BookingRepository.${i.memberName}');
}

class _Slots implements SlotRepository {
  _Slots(this.d);
  final Demo d;
  @override
  Stream<List<Map<String, dynamic>>> watchFree(String doctorId, String branchId, DateTime from) =>
      _once([for (final s in d.slots) if (s['doctorId'] == doctorId && s['branchId'] == branchId) s]);
  @override
  Stream<List<Map<String, dynamic>>> watchFreeForDoctor(String doctorId, DateTime from) =>
      _once([for (final s in d.slots) if (s['doctorId'] == doctorId) s]);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('SlotRepository.${i.memberName}');
}

class _Queue implements QueueRepository {
  _Queue(this.d);
  final Demo d;
  @override
  Stream<List<QueueEntryModel>> watchQueue(String queueId) => _once([for (final e in d.queueEntries) if (e.queueId == queueId) e]);
  @override
  Stream<List<QueueEntryModel>> watchBranch(String branchId) => _once([for (final e in d.queueEntries) if (e.branchId == branchId) e]);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('QueueRepository.${i.memberName}');
}

class _Payments implements PaymentRepository {
  _Payments(this.d);
  final Demo d;
  @override
  Future<Map<String, dynamic>?> get(String id) async => d.payments[id];
  @override
  Stream<List<Map<String, dynamic>>> watchPendingRefunds() => _once(d.refunds);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('PaymentRepository.${i.memberName}');
}

class _Files implements MedicalFileRepository {
  _Files(this.d);
  final Demo d;
  @override
  Future<Map<String, dynamic>?> getFile(String patientId) async => d.medicalFile;
  @override
  Future<bool> hasAccess(String doctorId, String patientId) async => doctorId == 'd1' && patientId == 'p1';
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('MedicalFileRepository.${i.memberName}');
}

class _Locations implements LocationRepository {
  @override
  Future<({double lat, double lng})?> branchLocation(String branchId) async => (lat: 31.2156, lng: 29.9553);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('LocationRepository.${i.memberName}');
}

class _Push implements PushRepository {
  @override
  Future<void> registerDevice(String uid) async {}
  @override
  Future<void> setLeaveAlert({required String bookingId, required String patientId, required String queueId, required int travelMinutes}) async {}
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('PushRepository.${i.memberName}');
}

class _Inbox implements NotificationRepository {
  @override
  Stream<List<PatientNotification>> watchFor(String userId) => _once([
    PatientNotification(id: 'n1', type: 'appointment_confirmed', read: false, createdAt: DateTime.now().subtract(const Duration(minutes: 5))),
    PatientNotification(id: 'n2', type: 'turn_near', read: false, createdAt: DateTime.now().subtract(const Duration(minutes: 30))),
    PatientNotification(id: 'n3', type: 'prescription', read: true, createdAt: DateTime.now().subtract(const Duration(hours: 3))),
  ]);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('NotificationRepository.${i.memberName}');
}

class _Priority implements PriorityRequestRepository {
  _Priority([this.status]);
  final String? status;
  @override
  Stream<PriorityRequest?> watch(String bookingId) => _once(status == null ? null : PriorityRequest(bookingId: bookingId, condition: 'Sudden Weakness', description: '', status: status!, createdAt: DateTime.now()));
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('PriorityRequestRepository.${i.memberName}');
}

class _Visits implements VisitRepository {
  @override
  Future<Map<String, dynamic>?> get(String visitId) async => null;
  @override
  Stream<List<Map<String, dynamic>>> watchForPatient(String id) => _once([
    {'id': 'v1', 'doctorId': 'd1', 'diagnosis': 'Hypertension, stable', 'prescription': [{'name': 'Amlodipine', 'dosage': '5 mg daily'}], 'completedAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 12)))},
    {'id': 'v2', 'doctorId': 'd1', 'diagnosis': 'Seasonal allergy', 'prescription': [{'name': 'Cetirizine', 'dosage': '10 mg at night'}], 'completedAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 40)))},
  ]);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('VisitRepository.${i.memberName}');
}

Future<void> loadFonts() async {
  String? root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) {
    var dir = File(Platform.resolvedExecutable).parent;
    for (var i = 0; i < 8 && root == null; i++, dir = dir.parent) {
      if (Directory('${dir.path}/bin/cache/artifacts/material_fonts').existsSync()) root = dir.path;
    }
  }
  final fonts = '$root/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final l = FontLoader(family);
    for (final f in files) {
      final bytes = await File('$fonts/$f').readAsBytes();
      l.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await l.load();
  }

  await load('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
  // Poppins is not bundled (as in the existing app), so the device falls back to its default font;
  // Roboto stands in for that fallback here.
  await load('Poppins', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Directory('build/screenshots')..createSync(recursive: true);
  final report = StringBuffer();

  setUpAll(loadFonts);
  setUp(() => AppLang.arabic.value = false);
  tearDownAll(() => File('${out.path}/_report.txt').writeAsStringSync(report.toString()));

  final booking1 = BookingModel(
    id: 'bk1', patientId: 'p1', doctorId: 'd1', branchId: 'b1', slotId: 's9',
    slotStart: DateTime.now().add(const Duration(days: 1)), status: BookingStatus.confirmed, source: BookingSource.app,
  );
  final entry = QueueEntryModel(
    id: 'q2', queueId: 'd1_b1', branchId: 'b1', patientId: 'p1', queueType: QueueType.regular,
    status: QueueEntryStatus.called, checkedInAt: DateTime.now(), calledAt: DateTime.now(),
  );

  final shots = <(String, Widget Function(), Future<void> Function(WidgetTester)?)>[
    ('01-login', () => const LoginScreen(), null),
    ('02-register', () => const RegisterScreen(), null),
    ('03-patient-home', () => PatientShell(session: patient), null),
    ('03c-priority-form', () => PriorityRequestScreen(session: patient), (t) async {
      await t.tap(find.text('Sudden Weakness'));
    }),
    ('03d-records-prescriptions', () => MedicalRecordsScreen(session: patient), null),
    ('03e-records-history', () => MedicalRecordsScreen(session: patient), (t) async {
      await t.ensureVisible(find.text('Medical History'));
      await t.pump();
      await t.tap(find.text('Medical History'));
    }),
    ('03f-rewards', () => const RewardsScreen(points: 450), null),
    ('03g-edit-info', () => EditPersonalInfoScreen(session: patient, user: _Users._me), null),
    ('03h-change-password', () => const ChangePasswordScreen(), null),
    ('03i-appointment-confirmed', () => Scaffold(body: AppointmentConfirmedView(booking: booking1, doctorId: 'd1')), null),
    ('03j-alerts-arabic', () => NotificationCenterScreen(userId: 'p1'), (t) async {
      await t.tap(find.text('العربية'));
    }),
    ('03k-profile-tab', () => PatientShell(session: patient, initialTab: 4), null),
    ('04-doctor-search', () => DoctorSearchScreen(session: patient), null),
    ('04b-doctor-detail-reviews', () => DoctorDetailScreen(session: patient, doctorId: 'd1'), null),
    ('04c-clinic-checkin-qr', () => ClinicCheckInScreen(booking: booking1, checkedIn: false), null),
    ('04d-clinic-checkin-done', () => ClinicCheckInScreen(booking: booking1, checkedIn: true), null),
    ('05-doctor-profile-booking', () => DoctorProfileScreen(session: patient, doctorId: 'd1'), null),
    ('06-my-bookings', () => MyBookingsScreen(session: patient), null),
    ('07-patient-queue-status', () => QueueStatusScreen(session: patient, booking: booking1), null),
    ('07b-location-picker', () => LocationPickerScreen(clinic: const LatLng(31.2156, 29.9553), model: SmartEta(), patientsAhead: 5, initial: const LatLng(31.26, 29.99), showTiles: false), null),
    ('08-balance', () => BalanceScreen(session: patient), null),
    ('09-doctor-home', () => DoctorHomeScreen(session: doctor), null),
    ('10-doctor-visit', () => VisitScreen(session: doctor, entry: entry), null),
    ('11-doctor-medical-file', () => MedicalFileScreen(session: doctor, patientId: 'p1'), null),
    ('12-schedule-editor', () => ScheduleEditorScreen(session: doctor), null),
    ('13-doctor-subscription', () => SubscriptionScreen(session: doctor), null),
    ('14-doctor-invoices', () => InvoicesScreen(session: doctor), null),
    ('15-doctor-daily-report', () => DailyReportScreen(session: doctor), (t) async {
      await t.tap(find.text('AfyaTech Smouha'));
      await t.pump();
      await t.tap(find.text('Show report'));
    }),
    ('15b-booking-sheet', () => DoctorProfileScreen(session: patient, doctorId: 'd1'), (t) async {
      await t.tap(find.text('10:00 AM'));
      await t.pump();
      await t.tap(find.text('Proceed to Confirmation'));
    }),
    ('05b-booking-summary', () => DoctorProfileScreen(session: patient, doctorId: 'd1'), (t) async {
      await t.tap(find.text('10:30 AM'));
    }),
    ('16-reception-home', () => ReceptionHomeScreen(session: recep), null),
    ('17-reception-branch-bookings', () => BranchBookingsScreen(session: recep, branchId: 'b1'), null),
    ('18-reception-live-queue', () => LiveDashboardScreen(session: recep, branchId: 'b1'), null),
    ('19-reception-booking', () => const ReceptionBookingScreen(), null),
    ('20-admin-console', () => AdminConsoleScreen(session: admin), null),
    ('21-admin-verification-queue', () => const VerificationQueueScreen(), null),
    ('22-admin-refund-requests', () => const RefundRequestsScreen(), null),
    ('23-admin-audit-log', () => const AuditLogScreen(), null),
    ('24-admin-branches', () => const BranchesScreen(), null),
    ('25-admin-provision-receptionist', () => const ProvisionReceptionistScreen(), null),
    ('03b-patient-profile', () => PatientProfileScreen(session: patient), null),
    ('26-qr-scanner', () => const QrScannerScreen(), null),
    ('27-notification-center', () => NotificationCenterScreen(userId: 'p1'), null),
    ('28-monitoring', () => const MonitoringScreen(), null),
  ];

  for (final (name, build, action) in shots) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final deps = Demo().dependencies();
      final key = GlobalKey();
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = old);

      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: AppScope(
            dependencies: deps,
            child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildAppTheme(), home: build()),
          ),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
          await tester.pump(const Duration(milliseconds: 120));
        }
      }

      await settle();
      if (action != null) {
        await action(tester);
        await settle();
      }
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      });
      File('${out.path}/$name.png').writeAsBytesSync(Uint8List.fromList(bytes!));
      report.writeln('$name: rendered${errors.isEmpty ? '' : ' with ${errors.length} framework error(s): ${errors.first.exceptionAsString().split('\n').first}'}');
    });
  }
}
