import 'package:flutter/widgets.dart';

import 'package:afyatech_architecture/ETAModule/Data/location_repository.dart';
import 'package:afyatech_architecture/NotificationModule/Data/notification_repository.dart';
import 'package:afyatech_architecture/NotificationModule/Data/push_repository.dart';
import 'package:afyatech_architecture/QueueModule/Data/priority_request_repository.dart';
import 'package:afyatech_architecture/AuditModule/Data/audit_log_repository.dart';
import 'package:afyatech_architecture/AuditModule/Logic/audit_service.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_repository.dart';
import 'package:afyatech_architecture/BookingModule/Logic/booking_service.dart';
import 'package:afyatech_architecture/ClinicModule/Data/clinic_repository.dart';
import 'package:afyatech_architecture/ClinicModule/Data/slot_repository.dart';
import 'package:afyatech_architecture/ClinicModule/Logic/schedule_service.dart';
import 'package:afyatech_architecture/IdentityModule/Data/doctor_repository.dart';
import 'package:afyatech_architecture/IdentityModule/Data/user_repository.dart';
import 'package:afyatech_architecture/IdentityModule/External/firebase_auth_client.dart';
import 'package:afyatech_architecture/IdentityModule/Logic/staff_provisioning_service.dart';
import 'package:afyatech_architecture/IdentityModule/Logic/verification_service.dart';
import 'package:afyatech_architecture/MedicalFileModule/Data/medical_file_repository.dart';
import 'package:afyatech_architecture/MedicalFileModule/Data/visit_repository.dart';
import 'package:afyatech_architecture/MedicalFileModule/Logic/medical_file_service.dart';
import 'package:afyatech_architecture/MedicalFileModule/Logic/visit_service.dart';
import 'package:afyatech_architecture/NotificationModule/Logic/fallback_policy.dart';
import 'package:afyatech_architecture/NotificationModule/Logic/notification_service.dart';
import 'package:afyatech_architecture/PaymentModule/Data/balance_repository.dart';
import 'package:afyatech_architecture/PaymentModule/Data/payment_repository.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/payment_service.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/refund_service.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_repository.dart';
import 'package:afyatech_architecture/QueueModule/Logic/check_in_service.dart';
import 'package:afyatech_architecture/QueueModule/Logic/queue_service.dart';
import 'package:afyatech_architecture/ReportingModule/Logic/report_service.dart';
import 'package:afyatech_architecture/SubscriptionModule/Data/invoice_repository.dart';
import 'package:afyatech_architecture/SubscriptionModule/Data/subscription_repository.dart';
import 'package:afyatech_architecture/SubscriptionModule/Logic/subscription_service.dart';

/// Composition root: the one place that builds repositories and services, so screens receive
/// them instead of creating Firebase objects. Created in `main.dart` after Firebase starts.
class AppDependencies {
  /// Every argument is optional and exists so tests can supply in-memory repositories, a fake
  /// auth client and a fake backend. The app itself calls `AppDependencies()` and gets the real
  /// Firebase-backed ones.
  AppDependencies({
    FirebaseAuthClient? auth,
    BackendFunctionsClient? backend,
    UserRepository? users,
    DoctorRepository? doctors,
    ClinicRepository? clinics,
    BalanceRepository? balances,
    InvoiceRepository? invoices,
    SubscriptionRepository? subscriptions,
    AuditLogRepository? auditLogs,
    BookingRepository? bookings,
    SlotRepository? slots,
    QueueRepository? queue,
    PaymentRepository? payments,
    VisitRepository? visits,
    MedicalFileRepository? medicalFileRepository,
    NotificationRepository? notificationRepository,
    LocationRepository? locationRepository,
    PushRepository? pushRepository,
    PriorityRequestRepository? priorityRequestRepository,
  }) {
    this.auth = auth ?? FirebaseAuthClient();
    final api = backend ?? BackendFunctionsClient();
    this.backend = api;
    this.users = users ?? UserRepository();
    this.doctors = doctors ?? DoctorRepository();
    this.clinics = clinics ?? ClinicRepository();
    this.balances = balances ?? BalanceRepository();
    this.invoices = invoices ?? InvoiceRepository();
    this.subscriptions = subscriptions ?? SubscriptionRepository();
    this.auditLogs = auditLogs ?? AuditLogRepository();
    this.bookings = bookings ?? BookingRepository();
    this.slots = slots ?? SlotRepository();
    this.queue = queue ?? QueueRepository();
    this.payments = payments ?? PaymentRepository();
    this.visits = visits ?? VisitRepository();
    inbox = notificationRepository ?? NotificationRepository();
    locations = locationRepository ?? LocationRepository();
    push = pushRepository ?? PushRepository();
    priorityRequests = priorityRequestRepository ?? PriorityRequestRepository();
    final files = medicalFileRepository ?? MedicalFileRepository();
    final audit = AuditService(this.auditLogs);
    bookingService = BookingService(this.bookings, api);
    paymentService = PaymentService(api, this.payments);
    refundService = RefundService(this.payments, api);
    scheduleService = ScheduleService(this.slots);
    reportService = ReportService(api);
    medicalFiles = MedicalFileService(files, audit);
    visitService = VisitService(this.visits, paymentService.isPaid);
    verification = VerificationService(this.doctors);
    staff = StaffProvisioningService(api);
    checkIn = CheckInService(this.queue);
    subscriptionService = SubscriptionService(this.subscriptions);
    // No push or SMS provider exists yet, so there are no channels: send() delivers nothing and
    // returns false. A provider is added by registering its sender here.
    notifications = NotificationService(
      policy: const FallbackPolicy(),
      channels: const {},
      log:
          ({
            required userId,
            required channel,
            required delivered,
            required attempt,
          }) async {},
    );
  }

  final queueService = const QueueService();

  late final FirebaseAuthClient auth;
  late final UserRepository users;
  late final DoctorRepository doctors;
  late final ClinicRepository clinics;
  late final BalanceRepository balances;
  late final InvoiceRepository invoices;
  late final SubscriptionRepository subscriptions;
  late final AuditLogRepository auditLogs;

  late final BackendFunctionsClient backend;
  late final BookingRepository bookings;
  late final SlotRepository slots;
  late final QueueRepository queue;
  late final PaymentRepository payments;
  late final VisitRepository visits;
  late final NotificationRepository inbox;
  late final LocationRepository locations;
  late final PushRepository push;
  late final PriorityRequestRepository priorityRequests;
  late final BookingService bookingService;
  late final PaymentService paymentService;
  late final RefundService refundService;
  late final ScheduleService scheduleService;
  late final ReportService reportService;
  late final MedicalFileService medicalFiles;
  late final VisitService visitService;
  late final VerificationService verification;
  late final StaffProvisioningService staff;
  late final CheckInService checkIn;
  late final SubscriptionService subscriptionService;
  late final NotificationService notifications;
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.dependencies, required super.child});

  final AppDependencies dependencies;

  static AppDependencies of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.dependencies;

  @override
  bool updateShouldNotify(AppScope old) => dependencies != old.dependencies;
}
