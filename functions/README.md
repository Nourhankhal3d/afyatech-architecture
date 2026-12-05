# AfyaTech backend (Cloud Functions, TypeScript)

Phase 2. It does the operations the Security Rules do not let a client do
(`docs/PHASE2_SERVER_OPERATIONS.md`). Rules live in `src/*.ts` and depend only on the small
storage port in `src/store.ts`; `src/index.ts` is wiring.

## Status (honest)

| Part | State |
|---|---|
| Business rules (`src/booking.ts`, `payments.ts`, `refunds.ts`, `queue.ts`, `grants.ts`, `staff.ts`, `report.ts`) | **55 tests run and pass** with `npm test` (Node's own test runner on an in-memory store, no packages needed) |
| `src/firestoreStore.ts`, `src/index.ts` | written, **not compiled, not run** (no `firebase-admin` / `firebase-functions` / `tsc` available when this was written) |
| Firestore rules and `../rules-test` | **not run** (no emulator) |
| Payment gateway | **none included.** `getGateway()` in `src/index.ts` throws until one implements `PaymentGateway`; needs a merchant account and secrets |
| Deployment | **not done**, and `npm run deploy` is deliberately disabled |

## Functions

| Function | Kind | Does | Op |
|---|---|---|---|
| `paymentWebhook` | HTTPS | verify signature, confirm booking after a verified paid event, record failures, refund request for a late payment | 1, 3 |
| `startPayment` | callable (patient) | create the gateway session; amount from `doctors/{id}.consultationFeePiasters` | 4 |
| `payWithBalanceFn` | callable (patient) | FR-053: pay the whole fee of an own booking from `account_balances`; deduct, mark payment `paid` (method `balance`) and confirm booking and slot in one transaction; repeat is a no-op | 7a |
| `choosePayAtClinic` | callable (patient or receptionist) | confirm a booking to be paid at the clinic | 2 |
| `recordClinicPaymentFn` | callable (receptionist of the branch) | mark the clinic payment paid | 5 |
| `expireHolds` | schedule, every minute | release holds older than 5 minutes (`heldAt`) | 6 |
| `onBookingCancelled` | trigger | credit the balance for an in-time cancellation of an online payment | 7 |
| `processRefundFn` | callable (administrator) | refund through the gateway, once | 7 |
| `flagNoShows` | schedule, every 5 minutes | called patient not arrived after 15 minutes becomes `noShow` | 9 |
| `rejoinLate` | callable (receptionist of the branch) | late patient present at the clinic gets a new turn | 9 |
| `onVisitUpdated` | trigger | delete the doctor's medical file grant when a visit completes | 10 |
| `onDoctorUpdated` | trigger | audit doctor approve/reject | 11 |
| `provisionReceptionistFn` | callable (administrator) | create a receptionist with `branchIds` and custom claims | 13 |
| `getDailyReport` | callable (doctor, receptionist, administrator) | scoped daily counts | FR-112 to FR-116 |

Every operation writes its audit entry in the same transaction as the change (`src/audit.ts`).

## Assumptions to confirm (fields the documents and the Flutter code do not define)

- `doctors/{id}.consultationFeePiasters` (integer) is the fee. Without it payment is refused.
- `doctors/{id}.paymentPolicy == 'online_only'` blocks pay-at-clinic (FR-041); absent means allowed.
- `doctors/{id}.cancellationHours` overrides the 24-hour free-cancellation window (FR-049).
- The gateway adapter turns the gateway's callback into the normalized event in `payments.ts`
  (`eventId`, `bookingId`, `status`, `amountPiasters`, `reference`) and supplies the signature.
- Region is `europe-west1`; the hosting region of medical data is an open decision (C-3).
- Report days use UTC+2 unless the caller sends `utcOffsetMinutes`.
- The no-show time is the 15-minute default of FR-091 for every clinic.

## Run the tests

```
cd functions
npm test          # needs Node 22.18+ (it runs the .ts files directly); installs nothing
```

To build and deploy later: `npm install`, `npm run build` (needs `typescript`), then deploy with
the Firebase CLI after reviewing everything above. Set the secret first:
`firebase functions:secrets:set PAYMENT_WEBHOOK_SECRET`.

## Flutter clients (integrated, not compiled)

All client calls go through `lib/PaymentModule/External/backend_functions_client.dart`
(`cloud_functions`, region `europe-west1`). Callable errors, including `unauthenticated`, are
thrown as `BackendFailure` (`backend_failure.dart`); view models expose a stable `error` key.

| Flutter call | Backend function | Notes |
|---|---|---|
| `PaymentService.startOnlinePayment(bookingId)` / `PaymentViewModel.pay` | `startPayment` | no amount sent; fails with `gateway_not_configured` until a gateway exists |
| `BookingService.confirmPayAtClinic` / `BookingViewModel.payAtClinic` | `choosePayAtClinic` | |
| `BookingService.createReceptionBooking` | hold (client write allowed by rules) then `choosePayAtClinic` | if the call fails the hold expires on the server |
| `PaymentService.payWithBalance` / `PaymentViewModel.payWithBalance` | `payWithBalanceFn` | FR-053; whole fee only, refused while an online checkout is pending |
| `PaymentService.recordClinicPayment` / `PaymentViewModel.recordClinicPayment` | `recordClinicPaymentFn` | |
| `RefundService.processRefund` / `RefundViewModel.process` | `processRefundFn` | admin only; needs a gateway |
| `QueueViewModel.rejoinLate` | `rejoinLate` | |
| `StaffProvisioningService.provisionReceptionist` | `provisionReceptionistFn` | admin only |
| `ReportService.dailyReport` | `getDailyReport` | counting moved to the server; `ReportRepository` deleted |

Removed with no fallback: `BookingRepository.confirm/release/findExpiredHolds`,
`BookingService.confirmAfterVerifiedPayment/releaseHold/releaseExpiredHolds`,
`PaymentService.handleCallback` (the webhook is `paymentWebhook`), all `payments` writes,
`RefundService.creditToBalance`, `BalanceRepository.credit/debit`.

Still client writes, because the rules allow them and the server reacts: hold a slot, cancel own
booking (`onBookingCancelled` credits/refunds), check-in, queue call, doctor grant, visit
completion (`onVisitUpdated` revokes the grant), refund request, own `open_medical_file` audit.

Read-only on the client (the rules refuse client writes): `BalanceRepository`/`BalanceViewModel`
(FR-052), `SubscriptionService`/`SubscriptionViewModel` (FR-122 status, FR-123 invoices),
`InvoiceRepository`. The old client writes `SubscriptionService.start/onPaymentConfirmed`,
`SubscriptionRepository.save` and `InvoiceRepository.add` were removed (they could not pass the
rules and must not be a fallback). The three screens are still skeleton widgets; no layout was added.

## Requirements checked against `asr.txt` (SRS)

- **Invoices are FR-123**, not FR-117 to FR-122. FR-117 to FR-122 are the subscription requirements.
  FR-123 only says a doctor can *view* subscription invoices; that is implemented (read rule, query
  by `doctorId`, `SubscriptionViewModel.invoices`). Nothing creates an invoice yet because an invoice
  follows a subscription payment (below).
- **Subscriptions (FR-117 to FR-121) are not implemented on the server.** Specified: three free
  months, a monthly fee after that (BG-3: "about 500 EGP"), suspension at expiry, restore after a
  confirmed online payment. Missing decisions: (1) the exact fee and whether it is configurable;
  (2) the event that starts the free months (registration or approval) and who creates
  `subscriptions/{doctorId}`; (3) what "suspend access" blocks (booking? the whole app? existing
  bookings?); (4) renewal rules: billing anchor, advance payment of several months, grace period,
  reminders; (5) invoice content: number, tax, currency format, payer data; (6) the payment-record
  scheme for a subscription (the webhook is keyed by `bookingId`); (7) a payment gateway (FR-121).
  `SubscriptionService.statusFor` (pure, from the earlier Dart code) derives status for display only.
- **FR-085 (ask a late patient whether they are still coming) is not implemented.** The Dart
  `PushClient`/`SMSClient` are ports only; there is no FCM or SMS provider, credentials or Cloud
  Function sender, and `notification_logs` records deliveries that a sender must make (FR-127).
  Faking a delivery is not acceptable. Needed: an FCM setup (device tokens stored per user) and an
  SMS provider, then a trigger on `queue_entries.status == late` and a patient reply callable.
- **Balance-paid bookings that are cancelled get no automatic credit**: FR-050/FR-051 cover
  "online-paid" fees only and nothing says what happens to a balance payment. A decision is needed.
- A pending online checkout blocks balance payment for the same booking (to prevent a double
  charge); a failed checkout does not. Partial balance plus card is not specified, so not offered.
