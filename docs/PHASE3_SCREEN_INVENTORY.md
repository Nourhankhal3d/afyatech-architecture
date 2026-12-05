# Phase 3: screen inventory and status

Written without a Flutter or Dart SDK. **No screen below has been compiled, analyzed or run**, so
none is marked "fully implemented and functional" (class A). "B" means: written, wired to the
existing services/view models/Cloud Functions, not yet verified at runtime.

Classes: A fully implemented and functional · B UI implemented, backend integration present but
unverified · C skeleton or not built · D required screen that is missing · E partial · X blocked
(honest message screen, nothing to show without a decision or provider).

## What the repository had at the start of Phase 3

No `main.dart`, routing, theme, localization or shared widgets; 18 one-title skeleton screens and
three small form widgets. The "existing UI" is the separate patient app (`MariamAbumajd/AfyaTech`,
patient screens only, not modified). Its colors and card style (24 px radius, soft shadow, teal
buttons) were reused in `lib/app/`. There was no routing or localization to preserve; none was
invented beyond a role-based home router.

## Inventory

| Screen | Role | File | Class | Backend / data used | Missing |
|---|---|---|---|---|---|
| Login | all | IdentityModule/UI/login_screen.dart (new) | B | Firebase Auth, `AuthViewModel` | none known |
| Register | patient, doctor | IdentityModule/UI/register_screen.dart | B | Auth, `users`, `doctors` (pending) | doctor documents upload (`StorageClient` unused) |
| Role router | all | app/role_router.dart (new) | B | `users/{uid}.role` | |
| Patient home | patient | ClinicModule/UI/patient_home_screen.dart (new) | B | | profile/settings |
| Doctor search | patient | ClinicModule/UI/doctor_search_screen.dart | E | `doctors` (approved), client-side filter | ranking by rating/next slot: `ratings` has no rules |
| Doctor profile + booking | patient | ClinicModule/UI/doctor_profile_screen.dart | B | `slots`, hold, intake form | branch name/map, ratings, ETA widget |
| Payment choice | patient | BookingModule/UI/booking_payment_sheet.dart (new) | B | `startPayment`, `payWithBalanceFn`, `choosePayAtClinic` | opening the checkout URL (no `url_launcher`); online payment needs a gateway |
| My bookings | patient | BookingModule/UI/my_bookings_screen.dart (new) | B | bookings stream, cancel, refund request | |
| Balance | patient | PaymentModule/UI/balance_screen.dart | E | `account_balances` | transaction list: no collection exists |
| Queue / check-in | patient | QueueModule/UI/queue_status_screen.dart | B | `queue_entries`, `CheckInService` | QR check-in |
| Medical file | patient, doctor | MedicalFileModule/UI/medical_file_screen.dart | B | `MedicalFileService` (audited) | patient view of grants, upload of files |
| Notifications | patient | NotificationModule/UI/notification_center_screen.dart | X | none | no per-user notification collection and no push/SMS provider |
| Doctor home | doctor | ClinicModule/UI/doctor_home_screen.dart (new) | B | verification status | profile/settings, patient details |
| Schedule editor | doctor | ClinicModule/UI/schedule_editor_screen.dart | B | `ScheduleService`, `branches` | edit/delete existing slots |
| Live queue | doctor, receptionist | QueueModule/UI/live_dashboard_screen.dart | B | queue streams, call next, payment record, rejoin, late, priority | no-show is the server job only |
| Visit | doctor | MedicalFileModule/UI/visit_screen.dart (new) | B | `VisitService`, diagnosis/prescription forms | |
| Daily report | doctor, receptionist, admin | ReportingModule/UI/daily_report_screen.dart | B | `getDailyReport` | |
| Subscription | doctor | SubscriptionModule/UI/subscription_screen.dart | E | `subscriptions` (read) | paying (FR-121): fee, flow and gateway undecided |
| Invoices | doctor | SubscriptionModule/UI/invoices_screen.dart | B | `invoices` (read) | invoices are created by nothing yet |
| Reception home | receptionist | BookingModule/UI/reception_home_screen.dart (new) | B | `users.branchIds` | |
| Reception booking | receptionist | BookingModule/UI/reception_booking_screen.dart | C | `BookingService.createReceptionBooking` exists | patient lookup: staff cannot read `users`; needs a decision/rule |
| QR scanner | patient/receptionist | QueueModule/UI/qr_scanner_screen.dart | C | | camera/QR package and the QR payload format are undecided |
| Admin console | admin | AuditModule/UI/admin_console_screen.dart | B | | user management, financial, subscription and invoice management |
| Verification queue | admin | IdentityModule/UI/verification_queue_screen.dart | B | `VerificationService` | |
| Add receptionist | admin | IdentityModule/UI/provision_receptionist_screen.dart (new) | B | `provisionReceptionistFn` | |
| Branches | admin | ClinicModule/UI/branches_screen.dart (new) | B | `branches` (new rule: admin writes, signed-in reads) | edit/delete |
| Refund requests | admin | PaymentModule/UI/refund_requests_screen.dart (new) | B | `processRefundFn` | needs a gateway |
| Audit log | admin | AuditModule/UI/audit_log_screen.dart | B | `audit_logs` | filters |
| Monitoring | admin | AuditModule/UI/monitoring_screen.dart | X | none | no Cloud Monitoring integration |

Totals: 29 screens (18 original files + 11 new), 0 class A, 22 class B, 3 class E, 2 class C,
2 class X. Helper: `app/branch_chooser.dart`. Widgets kept as they were: intake, diagnosis,
prescription forms, `travel_time_widget.dart` (ETA needs a `MapsClient`, none exists).

## Required screens not built (class D) and why

Profile and settings (all roles); patient: payment methods, transaction history, view/revoke of
medical file access; doctor: booking requests, patient details; receptionist: patient registration
and lookup, slot management, check-in on a patient's behalf; admin: user management, doctor
management beyond verification, financial overview, subscription and invoice management,
system settings. None of these has an explicit requirement, data model or rule that defines it, so
none was invented. Receptionist lookup also needs a decision on how staff may find a patient.

## Rules and data changes in this phase

- `branches`: read by any signed-in user, written by administrators only (rules test added).
- Index `slots (doctorId, status, start)` for the patient's doctor profile.
- No existing rule was loosened.

## Not done because of the environment or a missing decision

Localization and RTL (no localization setup exists in the repository and no `flutter_localizations`
dependency; the screens use English strings), push/SMS, QR scanning, opening the payment URL, and
every runtime check (see README).
