import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Push notifications. The device token is saved under the signed-in user, and the "time to
/// leave" alert stores only the trip duration, never the patient's location. The sending is done
/// by the scheduled function `leaveAlertsJob`.
class PushRepository {
  PushRepository([FirebaseFirestore? db, FirebaseMessaging? messaging])
    : _db = db ?? FirebaseFirestore.instance,
      _messaging = messaging;

  final FirebaseFirestore _db;
  final FirebaseMessaging? _messaging;

  FirebaseMessaging get _fcm => _messaging ?? FirebaseMessaging.instance;

  /// Asks for permission and saves this device's token. Never throws: when the platform has no
  /// push setup (or the user says no) the app simply keeps working without notifications.
  Future<void> registerDevice(String uid) async {
    try {
      final settings = await _fcm.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      Future<void> save(String? token) async {
        if (token == null) return;
        final ref = _db.doc('users/$uid/fcm_tokens/$token');
        if ((await ref.get()).exists) return;
        await ref.set({'createdAt': FieldValue.serverTimestamp()});
      }

      await save(await _fcm.getToken());
      _fcm.onTokenRefresh.listen(save);
    } catch (_) {}
  }

  /// Tells the backend how long the trip takes, so it can push "time to leave".
  Future<void> setLeaveAlert({
    required String bookingId,
    required String patientId,
    required String queueId,
    required int travelMinutes,
  }) => _db.doc('leave_alerts/$bookingId').set({
    'patientId': patientId,
    'queueId': queueId,
    'travelMinutes': travelMinutes.clamp(0, 240),
    'sent': false,
    'updatedAt': FieldValue.serverTimestamp(),
  });
}
