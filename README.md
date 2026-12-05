<div align="center">

# 🩺 AfyaTech
### Skip the waiting room.

Book your doctor, watch your turn move live on your phone,
and walk in right when it's your time.

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-FFCA28?logo=firebase&logoColor=black)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Status](https://img.shields.io/badge/Status-Academic%20Project-0A8E9C)

<!-- ضيفي هنا صورة واحدة كبيرة: 3 شاشات جنب بعض (Booking / Live Queue / Your Turn) -->
<img src="docs/images/hero.png" width="800" alt="AfyaTech screens"/>

</div>

---

## 😩 The problem

You get to the clinic at 5 pm for a 5:30 appointment. You leave at 8.
Reception is chaos, nobody knows who is next, and the doctor can't see who is waiting.

## ✨ The AfyaTech way

| Before | With AfyaTech |
|---|---|
| Phone calls to book | Pick a doctor, a day and a slot in under a minute |
| "How long will it take?" | Live position, patients ahead and expected entry time |
| Waiting in a crowded room | Leave home when the app says so, with travel time included |
| Paper files | Digital medical file and prescription |
| Missed turns | Push alert, with SMS if push fails |

## 📱 What it looks like

<!-- ضيفي سكرينشوتس حقيقية. دي الشاشات اللي تخلي الريبو يشد: -->

| Book a slot | Live queue | "You're next" | QR check-in |
|---|---|---|---|
| ![](docs/images/booking.png) | ![](docs/images/queue.png) | ![](docs/images/turn.png) | ![](docs/images/qr.png) |

| Doctor consultation | Receptionist queue | Admin dashboard |
|---|---|---|
| ![](docs/images/doctor.png) | ![](docs/images/reception.png) | ![](docs/images/admin.png) |

## 🎬 Demo

[▶ Watch the 2-minute demo](PASTE_DRIVE_LINK_HERE)

## 🧩 Three apps, one backend

- **Patient App**: search, book, pay, track the queue live, view your medical file.
- **Clinic App**: the doctor sets schedule and fees and runs the consultation. The receptionist scans the QR code, checks patients in and calls the next one.
- **Admin Dashboard**: verifies doctors, handles refunds, reads audit logs.

## ⚡ Built to be fast and safe

Design targets from the architecture documents:

- Queue changes reach phones in **under 2 seconds**.
- **Zero double bookings**: the slot is held while you pay and released if payment fails.
- Keeps working through short network drops, then syncs back.
- Doctor files are private: access is role-checked, and every view is logged.
- New payment gateway? Plug in an adapter. No booking code changes.

## 🏗️ Architecture at a glance

Flutter apps → Firebase Cloud Functions (11 modules) → Cloud Firestore,
with Cloud Tasks for notifications and external services for payment (Fawry, Stripe), push (FCM), SMS and maps.

Patterns used: layered modules, publish-subscribe for the live queue, port-and-adapter for payments, state machine for bookings, RBAC with audit log.

📄 Full design documents are in [`/docs`](docs/):
[Phase 1 ASR Report](docs/AfyaTech_Phase_1_ASR_Report_v6.docx) ·
[Phase 2 Architecture Design Document](docs/AfyaTech_Phase_2_Architecture_Design_Document_v6.pdf) ·
[Phase 3 Final ADD](docs/AfyaTech_Phase3_FinalADD.pdf) ·
[Gap analysis](docs/GAP_ANALYSIS.md)

## 👩‍💻 Team

**Nourhan Khaled** · **Fatma Nazieh** · **Mawada Mohamed** · **Mariam Hussain**

Software Engineering, AASTMT, Software Architecture course project.

---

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

## Phase 3 (frontend) progress

Details and the full screen inventory: `docs/PHASE3_SCREEN_INVENTORY.md`.

- **Built (compiles, analyzes clean of errors, unit tests pass; not run on a device):** an app shell (`lib/main.dart`, `lib/app/`: theme with the AfyaTech colors, composition root, role router) and 26 of 30 screen entries for the four roles (23 complete, 3 partial), wired to the existing services, view models and Cloud Functions (booking, payment choice, balance payment, pay at clinic, refund request and processing, queue, check-in, visit, daily report, subscription/invoice reads, doctor verification, receptionist provisioning, branches, audit log).
- **Not built (4 message-only screens):** reception booking (needs a patient lookup that the rules do not allow), QR scanner, notification center, monitoring; each explains why they are empty (no provider). Profile/settings, user/financial/subscription management screens have no requirement or data model and were not invented.
- **Verified in CI (GitHub Actions, Flutter 3.35.7 / Dart 3.9.2, commit 18b8d3b):** `flutter pub get`, `dart format --set-exit-if-changed` (118 files, 0 changed), `flutter analyze` (0 errors, 0 warnings, 36 info-level lints) and `flutter test` (45 passed). Backend: real `tsc` build and 68 unit tests passed. Firestore rules: 105 emulator tests passed (13 suites).
- **Not verified:** no screen has been run on a device or emulator (no platform folders or Firebase project config in the repository), so rendering and live Firebase behaviour are untested; there are no widget tests. Payment gateway, push and SMS were never exercised.
- **Needed to run the app:** platform folders and a Firebase project configuration (`google-services.json`, `GoogleService-Info.plist` or `flutterfire configure`), `flutter pub get`, a payment gateway for online payment and refunds, push/SMS providers.
- **Known limitations:** English strings only (no localization/RTL setup in this repository); online payment shows the checkout URL as text (no `url_launcher`).

## Status and limits

- Dart code was validated only through CI (see above); it has never run against a real Firebase project. Booking, payment, refund, queue-rejoin, report and receptionist-provisioning services call the Cloud Functions (`functions/README.md`).
- `firestore.rules` was tightened in the security phase and its 105 tests (`rules-test/`) pass on the Firebase Emulator in CI. Roles are compared in lowercase, so the old app's `"Patient"` keeps working without a data migration.
- No concrete payment, push, SMS, maps or monitoring client is included: Figure 6 lists only the ports (`PaymentAdapter`, `PushClient`, `SMSClient`, `MapsClient`, `CloudMonitoringClient`). A gateway is one class that implements `PaymentAdapter`.
- Not covered because the documents give them no file: Access Control / RBAC as a class, Local Cache and Pending Actions, Cloud Tasks scheduling of `releaseExpiredHolds`, two-factor authentication, backups.
- A doctor's access to a medical file is granted when the patient is called and is not yet revoked when the visit completes.
- Amounts are integer piasters.
