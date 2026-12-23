import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:afyatech_architecture/ClinicModule/Data/clinic_repository.dart';

class RatingService {
  RatingService(this._clinics);

  final ClinicRepository _clinics;

  static bool isValid(int score) => score >= 1 && score <= 5;

  /// FR-108 and FR-109: rate (or re-rate) a completed visit.
  Future<void> rate({
    required String visitId,
    required String doctorId,
    required String patientId,
    required int score,
    String? comment,
    String? patientName,
  }) {
    if (!isValid(score))
      throw ArgumentError.value(score, 'score', 'must be between 1 and 5');
    return _clinics.saveRating(visitId, {
      'doctorId': doctorId,
      'patientId': patientId,
      'score': score,
      'comment': comment,
      if (patientName != null) 'patientName': patientName,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  double average(Iterable<int> scores) =>
      scores.isEmpty ? 0 : scores.reduce((a, b) => a + b) / scores.length;

  /// FR-110: average rating shown on the doctor profile.
  Future<double> averageFor(String doctorId) async =>
      average(await _clinics.scoresOf(doctorId));
}
