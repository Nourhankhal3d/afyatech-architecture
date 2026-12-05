# Server-side operations required for Phase 2

**Implementation status (see `functions/README.md`):** operations 1 to 7, 9 (no-show and rejoin),
10, 11 (verification and server events) and 13 are implemented in `functions/`, plus paying with the
balance (FR-053, `payWithBalanceFn`); 68 tests were run. Not implemented: operation 8 (subscriptions
and invoice creation: FR-117 to FR-121 lack decisions, see `functions/README.md`), the late-patient
prompt notification (FR-085, no push/SMS provider), and a concrete payment gateway. The Flutter calls to the functions are wired (see `functions/README.md`, "Flutter clients"); they are not compiled or run. `functions/src/index.ts` and
the Firestore rules changes were not compiled or run.

`firestore.rules` deliberately does not let a client do the operations below. Trusted code
(Cloud Functions, the Admin SDK) bypasses the rules and must do them. Until it exists, the Dart
methods listed here fail with `permission-denied` when a client runs them. That is intended: the
rules were not loosened to make them pass.

The rules cannot be verified yet: the emulator tests in `rules-test/` have not been run.

## 1. Operations

| # | Operation | What it must do | Dart method that a client can no longer run | Documented basis |
|---|---|---|---|---|
| 1 | Confirm an online booking | After a verified payment callback: booking `paymentPending` to `confirmed`, slot `held` to `booked`, `payments/{bookingId}` to `paid`. One transaction. | `BookingRepository.confirm`, `BookingService.confirmAfterVerifiedPayment` | SEC-4, REL-2 |
| 2 | Pay-at-clinic confirmation for an app booking | A patient cannot confirm his or her own booking. A callable function (or a receptionist) confirms it. | `BookingService.confirmPayAtClinic` run from the patient app | FR-041, FR-045 |
| 3 | Payment webhook | Verify the signature (`WebhookReceiver`), check the amount and currency against the booking, deduplicate by event id, write `payments/{bookingId}`; if the booking is already `expired`, mark for refund instead of failing. | `PaymentService.handleCallback` (it is server code that was written as client Dart) | SEC-4, REL-2 |
| 4 | Start an online payment | Create the gateway session and the `pending` payment record, including `doctorId`, `branchId`, `amountPiasters`. | `PaymentService.startOnlinePayment` (writes `payments`) | FR-038 |
| 5 | Record a clinic payment | A receptionist calls a function that writes `payments/{bookingId}` as `paid` with `method: clinic`. | `PaymentService.recordClinicPayment` | FR-040, FR-042 |
| 6 | Release expired holds | Scheduled (Cloud Scheduler or Cloud Tasks): every `paymentPending` booking with `heldAt <= now - 5 minutes` becomes `expired`, its slot `free` (bookingId removed). | `BookingService.releaseExpiredHolds`, `BookingRepository.release` | REL-2, SCAL-2 |
| 7 | Refund processing | An administrator action: call the gateway through `PaymentAdapter.refund` (idempotency key `refund-<paymentId>`), then mark the request `processed`; credit eligible online fees to `account_balances`. | `RefundService.creditToBalance`, `BalanceRepository.credit` | FR-050 to FR-055 |
| 8 | Invoices and subscriptions | Create invoices, move a subscription to paid or suspended, restore access after payment. | `SubscriptionService.onPaymentConfirmed`, `InvoiceRepository.add` | FR-117 to FR-122 |
| 9 | Late and no-show handling | Scheduled job: mark `called` entries as `noShow` after the allowed time; persist `markLate`, `rejoin` and `decline` results with server timestamps. | none yet (the rules in `QueueService` are pure and not wired) | FR-082 to FR-092 |
| 10 | Revoke a medical file grant | When a visit completes, delete `medical_file_access/{doctorId}_{patientId}`. | none yet | FR-099, SEC-1 |
| 11 | Audit events other than medical file access | Role changes, doctor approval, refunds, subscription changes, payment events. | none: clients may write only `open_medical_file` | FR-111, SEC-US5 |
| 12 | System notification logs | Logs written by server-side sending. | (staff apps may still write their own) | FR-127 |
| 13 | Role provisioning | Create `receptionist` and `administrator` accounts; clients may self-register only as `patient` or `doctor`. | none | SEC-1 |

Operations 1 to 6 need a Cloud Functions codebase. The Dart classes above were written against the
client SDK, so they cannot simply be deployed as functions; the logic has to be ported or called
through callable functions.

## 2. Time values the clients no longer choose

Security-sensitive times are server timestamps, and the rules require exactly `request.time`:

| Field | Written by | Previously |
|---|---|---|
| `bookings.heldAt` | `BookingRepository.holdSlot` | client `holdExpiresAt` |
| `queue_entries.checkedInAt` | `QueueRepository.checkIn` | client time |
| `queue_entries.calledAt` | `QueueRepository.callEntry` | client time |
| `medical_file_access.grantedAt`, `audit_logs.at`, `notification_logs.at` | repositories | unchanged (already server) |

The hold expires `BookingService.holdDuration` (5 minutes) after `heldAt`; the job in operation 6
compares against server time. A future rejoin must write `checkedInAt` as a server timestamp.

## 3. Known gaps that need server code or a data change

- A receptionist can read and update any branch's bookings, queue entries and payments. Limiting a
  receptionist to his or her own branches needs the branches stored on the user and a rule that
  reads them (FR-116).
- `queue_entries` can be read by any signed-in user so that patients can see their position
  (PERF-2). That also shows the other patients' ids in the same queue.
- `users` cannot be read by staff, so a receptionist cannot look a patient up in this collection.
- Collections used by the Dart code with no rule (so all access is denied): `branches`,
  `doctor_branches`, `patient_locations`, `ratings`.
- A grant is not revoked when a visit completes (operation 10).
- The audit log written by clients is self-attributed and consistent with the rules, but it is
  not complete (nothing forces a read to be logged) and not tamper-proof against a client that
  writes false-negative entries about other patients.
