import 'package:cloud_firestore/cloud_firestore.dart';

class LocationRepository {
  LocationRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Future<({double lat, double lng})?> branchLocation(String branchId) async {
    final data = (await _db.collection('branches').doc(branchId).get()).data();
    if (data == null) return null;
    return (
      lat: (data['latitude'] as num).toDouble(),
      lng: (data['longitude'] as num).toDouble(),
    );
  }

  Future<void> savePatientLocation(String patientId, double lat, double lng) =>
      _db.collection('patient_locations').doc(patientId).set({
        'latitude': lat,
        'longitude': lng,
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
