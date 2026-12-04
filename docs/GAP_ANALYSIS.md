# AfyaTech: gap analysis

Compared: the Phase 1 ASR Report (v6), the Phase 2 Architecture Design Document (v6), the Phase 3 Final ADD, and the existing repository `MariamAbumajd/AfyaTech` (branch `main`, 183 files, read only, nothing changed).

How it was read: the three documents were read in full. Of the diagrams, the code tree (Figure 6), the layered view (Figure 7), the class diagram, the Uses diagram and the deployment view were opened as images; the other diagrams were read from their captions, legends and explanations. In the repository, file names, class names, collection names and dependencies were read; the big screens were not read line by line, so statements about what a screen does are marked "appears to".

## 1. Repository against the architecture

### 1.1 Structure

| Documented | In the repository |
|---|---|
| 11 modules, 4 layers each, 76 files (Figure 6) | One flat `lib/` with 38 files, plus `backend/` (3) and `widgets/` (8). No module or layer folders. |
| Same names in code and documents | Exact file-name match for 4 of 76: `login_screen`, `booking_screen`, `payment_screen`, `auth_service` (the last in `lib/backend/`). |
| Three clients: Patient App, Clinic App, Admin web | Patient App only. Signup writes `role: "Patient"`; no doctor, receptionist or administrator flow. |
| Cloud Functions backend | No `functions/`, `firebase.json`, `firestore.rules` or indexes. Firestore is called directly from screens (`check_in_screen`, `profile_screen`, `notification_screen`, `my_wallet_screen`, `main`, `edit_personal_info_screen`), which breaks the layer rule of ADR-01. |
| CI pipeline (TEST-1) | No `.github/`. `test/` holds only the default `widget_test.dart`. |

Likely renames (to confirm): `signup_screen` = RegisterScreen, `doctors_screen` = DoctorSearchScreen, `doctor_details_screen` = DoctorProfileScreen, `my_wallet_screen` = BalanceScreen, `tracking_screen` = QueueStatusScreen, `notification_screen` = NotificationCenterScreen (it also holds the `NotificationService` class), `medical_records_screen` = MedicalFileScreen, `check_in_screen` = QR check-in.

### 1.2 Architecturally significant requirements

| ASR | Evidence in the repository |
|---|---|
| PERF-2 live queue | No queue collection and no queue listener. Streams exist only for the user document, records and notifications. |
| REL-1 / REL-2 | No `runTransaction`, no slot hold, no expiry, no idempotency key. Appointment status is `pending`, `confirmed`, `cancelled` only. |
| SEC-4 / MOD-1 | No payment gateway or adapter; Fawry appears only in chatbot text; Stripe not at all. |
| AVAIL-3 | FCM only; no SMS client. |
| AVAIL-4 | No pending-actions or sync code. |
| SEC-1 | No audit log, no RBAC, no security rules in the repository. |
| SCAL-2 | No Cloud Tasks. |
| ETA (FR-061 to FR-064) | `geolocator` and `google_maps_flutter` are present; the 10-minute buffer was not verified. |

### 1.3 Present in the code, not in the documents (or removed by the Phase 3 fixes)

- Loyalty points: `rewards_screen`, collection `user_points`. Phase 3 fix #4 removed loyalty points.
- Pharmacy and laboratory references: `my_wallet_screen`, `rewards_screen`, `medical_records_screen`, `README11.md` ("Doctor to Lab to Pharmacy"). Removed in fix #4.
- Not documented at all: Dify chatbot (`support_chatbot_screen`, `dify_service`), `academic_medical_system.dart`, `priority_request_flow`, `medical_preferences_screen`, Supabase (documents say Firebase Storage).
- Collection names that clash with the new design: `payments`, `medical_records`, `appointments` (documents use `bookings`).

### 1.4 Hygiene

- Dify API keys are hard-coded in `dify_service.dart` and `support_chatbot_screen.dart`; the Supabase URL and key are in `main.dart`. Move to configuration and rotate the Dify keys.
- `android/build/reports/problems/problems-report.html` is committed.
- Four `AppColors` classes (`app_colors`, `app_colorspart2`, `home_screen`, `notification_screen`).
- `README.md` is the Flutter template; `README11.md` describes the removed closed loop.
- `pubspec.yaml` description is "A new Flutter project."

## 2. Gaps inside the documents

### 2.1 Placeholders still open in Phase 3

Instructor and TA names, team number, member IDs, drive video link, live system link, QR code; 13 Draw.io links (one per diagram); Table 3 (work logs: three members blank, Phase 1 and Phase 3 columns blank); Table 4 row 8; all "Observed" and "Matches" cells in Tables 8 to 15; 25 screenshots (Figures 30 to 54); Section 8 (specialist table, meeting proof, four feedback rows).

The deployment view itself still shows "CI/CD Tool - TBD", "SMS Gateway - Provider TBD" and "Audit Storage - Immutability Mechanism TBD".

### 2.2 Stale cross-references in Phase 3 Table 4

| Row | Says | Should be |
|---|---|---|
| 1 | Section 2.2 | 2.4 (System Context) |
| 2 | Section 2.9 | 2.11 and 2.12 (sequences) |
| 5 | Section 2.4 | 2.5 and 2.6 |
| 6 | Section 2.6 | 2.8 (Uses) |
| 7 | Sections 2.7, 2.8, 3 | 2.9, 2.10, 3 |

Section 2.1 also points to "Figures in Section 2.9" for the sequence diagrams; they are in 2.11 and 2.12. Figure 7 keeps the "Phase 2" footer (the text admits it). Table 5 breaks module names in the middle of a word (PaymentModul/e, NotificationMo/dule, and others); the column is too narrow.

### 2.3 Names that do not line up

- The code tree has no file for components that other views show: Access Control / RBAC, Payment Port, Live Queue Listener, Local Cache and Pending Actions, Cloud Tasks queue, CI pipeline.
- Payment webhook: C&C and the consistency table say "Payment Webhook Handler"; the code tree and the Uses diagram say `WebhookReceiver`.
- Phase 2 says "Same class names as the code tree", but the class diagram has about 32 classes and the code tree lists only two model files (`BookingModel`, `QueueEntryModel`). Classes such as User, Patient, Doctor, Clinic, Slot, Payment, Visit have no file.
- The RTM (Table 7) covers 15 of the 26 scenarios. Missing: PERF-1, PERF-3, USAB-1 to USAB-3, AVAIL-5, MOD-2, SCAL-3, TEST-2, TEST-3, REL-3, although Section 7 refers to PERF-1, AVAIL-5 and MOD-2.

### 2.4 Phase 1 requirements with no home in the architecture

- SEC-US2: two-factor authentication for doctors. No FR, no component.
- REL-US4: daily backup and restore within 4 hours. No backup component in any view.
- PERF-US1: doctor search under 1 second with an index. No search component (Firestore has no text search).
- MOD-2 "Configuration service" and TEST-3 trace IDs / logging: named as artifacts, not drawn.
- FR-102 and FR-103 (filter and export medical files): no component.
- Open decisions inside Phase 1: no-show time (FR-091, "to be confirmed"), hosting region of medical data (C-3). ID gaps: BG-6, SEC-2, C-6, C-7 (removed items, not renumbered).

## 3. What the new repository adds

See `README.md`. In short: the 72 files of the code tree that do not exist by name in the old repository, with the exact folder, layer and class names of Figure 6; Firestore Security Rules; the index file; a CI workflow; and unit tests for the pure logic. It was written without a Dart SDK, so it has not been compiled or run.
