// Renders the real screens with an in-memory Firestore and demo data, and writes PNGs to
// build/screenshots/. Not part of `flutter test` (it lives in tool/); CI runs it explicitly.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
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
import 'package:afyatech_architecture/ClinicModule/UI/doctor_profile_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/doctor_search_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/patient_home_screen.dart';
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
import 'package:afyatech_architecture/QueueModule/UI/queue_status_screen.dart';
import 'package:afyatech_architecture/ReportingModule/UI/daily_report_screen.dart';
import 'package:afyatech_architecture/SubscriptionModule/UI/invoices_screen.dart';
import 'package:afyatech_architecture/SubscriptionModule/UI/subscription_screen.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/app_theme.dart';
import 'package:afyatech_architecture/app/session.dart';

class _FakeAuth implements FirebaseAuthClient {
  @override
  Stream<String?> get uidChanges => Stream.value(null);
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

const patient = Session(uid: 'p1', role: 'patient', email: 'nourhan@example.com');
const doctor = Session(uid: 'd1', role: 'doctor');
const recep = Session(uid: 'r1', role: 'receptionist', branchIds: ['b1', 'b2']);
const admin = Session(uid: 'a1', role: 'administrator');

Timestamp ts(DateTime d) => Timestamp.fromDate(d);

Future<void> seed(FirebaseFirestore db) async {
  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  DateTime at(int h, [int m = 0]) => DateTime(tomorrow.year, tomorrow.month, tomorrow.day, h, m);
  await db.doc('users/p1').set({'role': 'patient', 'name': 'Nourhan'});
  await db.doc('users/d1').set({'role': 'doctor'});
  await db.doc('users/r1').set({'role': 'receptionist', 'branchIds': ['b1', 'b2']});
  await db.doc('branches/b1').set({'name': 'AfyaTech Smouha', 'address': '12 Smouha St, Alexandria'});
  await db.doc('branches/b2').set({'name': 'AfyaTech Sidi Gaber', 'address': '5 Mostafa Kamel Rd, Alexandria'});
  await db.doc('doctors/d1').set({'name': 'Dr. Ahmed Hassan', 'specialty': 'Cardiology', 'consultationFeePiasters': 30000, 'verificationStatus': 'approved'});
  await db.doc('doctors/d2').set({'name': 'Dr. Mona Saleh', 'specialty': 'Dermatology', 'consultationFeePiasters': 25000, 'verificationStatus': 'approved'});
  await db.doc('doctors/d3').set({'name': 'Dr. Omar Fathy', 'specialty': 'Pediatrics', 'verificationStatus': 'pending'});
  await db.doc('doctors/d4').set({'name': 'Dr. Salma Adel', 'specialty': 'Neurology', 'verificationStatus': 'pending'});
  for (final (i, t) in [at(10), at(10, 30), at(11), at(11, 30)].indexed) {
    await db.doc('slots/s$i').set({'doctorId': 'd1', 'branchId': 'b1', 'start': ts(t), 'end': ts(t.add(const Duration(minutes: 30))), 'status': 'free'});
  }
  Map<String, dynamic> booking(String patientId, String slot, DateTime t, String status, String source) => {
    'patientId': patientId, 'doctorId': 'd1', 'branchId': 'b1', 'slotId': slot, 'slotStart': ts(t),
    'status': status, 'source': source, 'intake': {}, 'heldAt': ts(now),
  };
  await db.doc('bookings/bk1').set(booking('p1', 's9', at(9), 'confirmed', 'app'));
  await db.doc('bookings/bk2').set(booking('p1', 's8', at(14), 'paymentPending', 'app'));
  await db.doc('bookings/bk3').set(booking('p7', 's7', at(9, 30), 'confirmed', 'reception'));
  await db.doc('bookings/bk4').set(booking('p8', 's6', at(10, 15), 'paymentPending', 'reception'));
  await db.doc('payments/bk1').set({'status': 'paid', 'method': 'online', 'amountPiasters': 30000, 'bookingId': 'bk1'});
  await db.doc('account_balances/p1').set({'amountPiasters': 12500});
  QueueEntry(String id, String patientId, String status, int minAgo, [String type = 'regular']) => {
    'queueId': 'd1_b1', 'branchId': 'b1', 'patientId': patientId, 'queueType': type, 'status': status,
    'checkedInAt': ts(now.subtract(Duration(minutes: minAgo))), 'calledAt': status == 'called' ? ts(now) : null,
  };
  await db.doc('queue_entries/bk1').set(QueueEntry('bk1', 'p1', 'waiting', 12));
  await db.doc('queue_entries/q2').set(QueueEntry('q2', 'p7', 'called', 25));
  await db.doc('queue_entries/q3').set(QueueEntry('q3', 'p8', 'waiting', 8, 'priority'));
  await db.doc('queue_entries/q4').set(QueueEntry('q4', 'p9', 'late', 5));
  await db.doc('refund_requests/rf1').set({'status': 'pending', 'amountPiasters': 30000, 'bookingId': 'bk1', 'patientId': 'p1'});
  await db.doc('refund_requests/rf2').set({'status': 'pending', 'amountPiasters': 25000, 'bookingId': 'bk9', 'patientId': 'p7'});
  await db.doc('subscriptions/d1').set({'doctorId': 'd1', 'startDate': ts(DateTime(now.year, now.month - 2, 1)), 'paidUntil': ts(DateTime(now.year, now.month + 1, 1))});
  await db.doc('invoices/i1').set({'doctorId': 'd1', 'amountPiasters': 50000, 'periodStart': ts(DateTime(now.year, now.month - 1, 1)), 'periodEnd': ts(DateTime(now.year, now.month, 1)), 'status': 'paid'});
  await db.doc('invoices/i2').set({'doctorId': 'd1', 'amountPiasters': 50000, 'periodStart': ts(DateTime(now.year, now.month - 2, 1)), 'periodEnd': ts(DateTime(now.year, now.month - 1, 1)), 'status': 'paid'});
  for (final (i, a) in ['open_medical_file', 'open_medical_file', 'doctor_approved'].indexed) {
    await db.doc('audit_logs/l$i').set({'action': a, 'actorRole': i == 2 ? 'administrator' : 'doctor', 'actorId': 'd1', 'allowed': i != 1, 'at': ts(now.subtract(Duration(minutes: 10 * i)))});
  }
  await db.doc('medical_file_access/d1_p1').set({'doctorId': 'd1', 'patientId': 'p1', 'bookingId': 'bk1'});
  await db.doc('medical_files/p1').set({
    'Allergies': 'Penicillin',
    'Chronic conditions': 'Hypertension',
    'Last visit': 'Follow-up, blood pressure stable',
    'Current medication': 'Amlodipine 5 mg once daily',
  });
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
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Directory('build/screenshots')..createSync(recursive: true);
  final report = StringBuffer();

  setUpAll(loadFonts);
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
    ('03-patient-home', () => PatientHomeScreen(session: patient), null),
    ('04-doctor-search', () => DoctorSearchScreen(session: patient), null),
    ('05-doctor-profile-booking', () => DoctorProfileScreen(session: patient, doctorId: 'd1'), null),
    ('06-my-bookings', () => MyBookingsScreen(session: patient), null),
    ('07-patient-queue-status', () => QueueStatusScreen(session: patient, booking: booking1), null),
    ('08-balance', () => BalanceScreen(session: patient), null),
    ('09-doctor-home', () => DoctorHomeScreen(session: doctor), null),
    ('10-doctor-visit', () => VisitScreen(session: doctor, entry: entry), null),
    ('11-doctor-medical-file', () => MedicalFileScreen(session: doctor, patientId: 'p1'), null),
    ('12-schedule-editor', () => ScheduleEditorScreen(session: doctor), null),
    ('13-doctor-subscription', () => SubscriptionScreen(session: doctor), null),
    ('14-doctor-invoices', () => InvoicesScreen(session: doctor), null),
    ('15-doctor-daily-report', () => DailyReportScreen(session: doctor), (t) async {
      await t.tap(find.text('Show report'));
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
    ('26-qr-scanner', () => const QrScannerScreen(), null),
    ('27-notification-center', () => const NotificationCenterScreen(), null),
    ('28-monitoring', () => const MonitoringScreen(), null),
  ];

  for (final (name, build, action) in shots) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final db = FakeFirebaseFirestore();
      await seed(db);
      final deps = AppDependencies(db: db, auth: _FakeAuth(), backend: _FakeBackend());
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
