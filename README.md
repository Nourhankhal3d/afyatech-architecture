# AfyaTech architecture implementation

The module structure of the AfyaTech Phase 2 and Phase 3 architecture documents, as code. The existing app lives in [MariamAbumajd/AfyaTech](https://github.com/MariamAbumajd/AfyaTech) and was not changed; this repository holds only what that app does not have under the documented names.

Read `docs/GAP_ANALYSIS.md` first: it lists what the documents and the old repository are missing.

## Rules taken from the documents

- Folder and class names are those of Figure 6 (decomposition code tree): `lib/<Module>/<Layer>/<file>.dart`, one file per class, file name = class name in snake_case (as the old repository does).
- Four layers per module. A layer calls only the layer below it: UI, then Logic, then Data and External. Only repositories touch Firestore; only External classes touch third parties (ADR-01, ADR-05).
- The Uses diagram has no cycle. Where two modules would otherwise depend on each other, the dependency is injected or turned into an event (`VisitService.visitCompleted`, `VisitService(isPaymentRecorded)`, `RefundService` taking the eligibility decision from the caller).

## Files, in the order of Figure 6

Four files of the code tree already exist by name in the old repository and are not repeated here: `LoginScreen`, `BookingScreen`, `PaymentScreen`, `AuthService`.

| Module | Layer | File (class) | Status |
|---|---|---|---|
| IdentityModule | UI | `LoginScreen` | in the old repository |
| IdentityModule | UI | `RegisterScreen` | skeleton |
| IdentityModule | UI | `VerificationQueueScreen` | skeleton |
| IdentityModule | Logic | `AuthViewModel` | implemented |
| IdentityModule | Logic | `AuthService` | in the old repository |
| IdentityModule | Logic | `VerificationService` | implemented |
| IdentityModule | Data | `UserRepository` | implemented |
| IdentityModule | Data | `DoctorRepository` | implemented |
| IdentityModule | External | `FirebaseAuthClient` | implemented |
| IdentityModule | External | `StorageClient` | implemented |
| ClinicModule | UI | `DoctorSearchScreen` | skeleton |
| ClinicModule | UI | `DoctorProfileScreen` | skeleton |
| ClinicModule | UI | `ScheduleEditorScreen` | skeleton |
| ClinicModule | Logic | `ClinicViewModel` | implemented |
| ClinicModule | Logic | `ScheduleService` | implemented |
| ClinicModule | Logic | `RatingService` | implemented |
| ClinicModule | Data | `ClinicRepository` | implemented |
| ClinicModule | Data | `SlotRepository` | implemented |
| BookingModule | UI | `BookingScreen` | in the old repository |
| BookingModule | UI | `IntakeFormWidget` | implemented |
| BookingModule | UI | `ReceptionBookingScreen` | skeleton |
| BookingModule | Logic | `BookingViewModel` | implemented |
| BookingModule | Logic | `BookingService` | implemented |
| BookingModule | Logic | `CancellationPolicy` | implemented |
| BookingModule | Data | `BookingRepository` | implemented |
| BookingModule | Data | `BookingModel` | implemented |
| PaymentModule | UI | `PaymentScreen` | in the old repository |
| PaymentModule | UI | `BalanceScreen` | skeleton |
| PaymentModule | Logic | `PaymentViewModel` | implemented |
| PaymentModule | Logic | `PaymentService` | implemented |
| PaymentModule | Logic | `RefundService` | implemented |
| PaymentModule | Data | `PaymentRepository` | implemented |
| PaymentModule | Data | `BalanceRepository` | implemented |
| PaymentModule | External | `PaymentAdapter` | implemented |
| PaymentModule | External | `WebhookReceiver` | implemented |
| QueueModule | UI | `QueueStatusScreen` | skeleton |
| QueueModule | UI | `LiveDashboardScreen` | skeleton |
| QueueModule | UI | `QRScannerScreen` | skeleton |
| QueueModule | Logic | `QueueViewModel` | implemented |
| QueueModule | Logic | `QueueService` | implemented |
| QueueModule | Logic | `CheckInService` | implemented |
| QueueModule | Data | `QueueRepository` | implemented |
| QueueModule | Data | `QueueEntryModel` | implemented |
| ETAModule | UI | `TravelTimeWidget` | implemented |
| ETAModule | Logic | `ETAService` | implemented |
| ETAModule | Data | `LocationRepository` | implemented |
| ETAModule | External | `MapsClient` | implemented |
| NotificationModule | UI | `NotificationCenterScreen` | skeleton |
| NotificationModule | Logic | `NotificationService` | implemented |
| NotificationModule | Logic | `FallbackPolicy` | implemented |
| NotificationModule | Data | `NotificationLogRepository` | implemented |
| NotificationModule | External | `PushClient` | implemented |
| NotificationModule | External | `SMSClient` | implemented |
| MedicalFileModule | UI | `MedicalFileScreen` | skeleton |
| MedicalFileModule | UI | `DiagnosisFormWidget` | implemented |
| MedicalFileModule | UI | `PrescriptionFormWidget` | implemented |
| MedicalFileModule | Logic | `MedicalFileViewModel` | implemented |
| MedicalFileModule | Logic | `MedicalFileService` | implemented |
| MedicalFileModule | Logic | `VisitService` | implemented |
| MedicalFileModule | Data | `MedicalFileRepository` | implemented |
| MedicalFileModule | Data | `VisitRepository` | implemented |
| SubscriptionModule | UI | `SubscriptionScreen` | skeleton |
| SubscriptionModule | UI | `InvoicesScreen` | skeleton |
| SubscriptionModule | Logic | `SubscriptionService` | implemented |
| SubscriptionModule | Data | `SubscriptionRepository` | implemented |
| SubscriptionModule | Data | `InvoiceRepository` | implemented |
| ReportingModule | UI | `DailyReportScreen` | skeleton |
| ReportingModule | Logic | `ReportService` | implemented |
| ReportingModule | Data | `ReportRepository` | implemented |
| AuditModule | UI | `AdminConsoleScreen` | skeleton |
| AuditModule | UI | `AuditLogScreen` | skeleton |
| AuditModule | UI | `MonitoringScreen` | skeleton |
| AuditModule | Logic | `AuditService` | implemented |
| AuditModule | Logic | `MonitoringService` | implemented |
| AuditModule | Data | `AuditLogRepository` | implemented |
| AuditModule | External | `CloudMonitoringClient` | implemented |

"skeleton" = a screen with its title only. "implemented" = real logic or a real widget, not yet run against Firebase.

## Beyond the code tree

| File | Documented component |
|---|---|
| `firestore.rules` | Firestore Security Rules (SEC-1, SEC-3, ADR-08) |
| `firestore.indexes.json` | Composite indexes for the slot and expired-hold queries |
| `.github/workflows/ci.yml` | CI pipeline (TEST-1) |
| `test/` | Unit tests for schedule splitting, queue rules, webhook signature, notification fallback, subscription status, cancellation policy, doctor verification, ETA fallback |

## Status and limits

- Written without a Dart or Flutter SDK. It has not been compiled, analyzed or run; start with `flutter pub get`, `flutter analyze`, `flutter test`.
- `firestore.rules` has not been tested; run it on the Firebase Emulator first. It expects lowercase roles (`patient`, `doctor`, `receptionist`, `administrator`); the old app writes `"Patient"`.
- No concrete payment, push, SMS, maps or monitoring client is included: Figure 6 lists only the ports (`PaymentAdapter`, `PushClient`, `SMSClient`, `MapsClient`, `CloudMonitoringClient`). A gateway is one class that implements `PaymentAdapter`.
- Not covered because the documents give them no file: Access Control / RBAC as a class, Local Cache and Pending Actions, Cloud Tasks scheduling of `releaseExpiredHolds`, two-factor authentication, backups.
- A doctor's access to a medical file is granted when the patient is called and is not yet revoked when the visit completes.
- Amounts are integer piasters.
