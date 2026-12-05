import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/MedicalFileModule/Data/visit_repository.dart';
import 'package:afyatech_architecture/MedicalFileModule/Logic/visit_service.dart';
import 'package:afyatech_architecture/MedicalFileModule/Logic/visit_view_model.dart';

class FakeVisits implements VisitRepository {
  final data = <String, Map<String, dynamic>>{};
  final completed = <String>[];
  @override
  Future<void> save(String id, Map<String, dynamic> d) async => data[id] = d;
  @override
  Future<Map<String, dynamic>?> get(String id) async => data[id];
  @override
  Future<void> update(String id, Map<String, dynamic> f) async =>
      data[id]!.addAll(f);
  @override
  Future<void> markCompleted(String id) async => completed.add(id);
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

void main() {
  test('completing is refused until the payment is recorded', () async {
    final visits = FakeVisits();
    var paid = false;
    final vm = VisitViewModel(VisitService(visits, (_) async => paid));
    await vm.start(bookingId: 'bk1', patientId: 'p1', doctorId: 'd1');
    expect(vm.started, isTrue);
    await vm.complete('bk1');
    expect(vm.error, 'payment_required');
    expect(vm.completed, isFalse);
    expect(visits.completed, isEmpty);
    paid = true;
    await vm.complete('bk1');
    expect(vm.completed, isTrue);
    expect(visits.completed, ['bk1']);
  });

  test(
    'the visit id is the booking id, so starting twice keeps one visit',
    () async {
      final visits = FakeVisits();
      final vm = VisitViewModel(VisitService(visits, (_) async => true));
      await vm.start(bookingId: 'bk1', patientId: 'p1', doctorId: 'd1');
      await vm.start(bookingId: 'bk1', patientId: 'p1', doctorId: 'd1');
      expect(visits.data.keys, ['bk1']);
    },
  );
}
