import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/organizer/data/organizer_match_schedule_service.dart';

void main() {
  group('OrganizerMatchScheduleService.assignMatchCourt', () {
    test('chama assignMatchCourt com a partida e a quadra', () async {
      final functions = _FakeFirebaseFunctions();
      final service = OrganizerMatchScheduleService(functions: functions);

      await service.assignMatchCourt(matchId: ' m1 ', courtId: ' Q2 ');

      expect(functions.calls, hasLength(1));
      expect(functions.calls.single.$1, 'assignMatchCourt');
      expect(functions.calls.single.$2, {'matchId': 'm1', 'courtId': 'Q2'});
    });

    test('sem quadra manda vazio: o servidor tira a quadra', () async {
      final functions = _FakeFirebaseFunctions();
      final service = OrganizerMatchScheduleService(functions: functions);

      await service.assignMatchCourt(matchId: 'm1');

      expect(functions.calls.single.$2, {'matchId': 'm1', 'courtId': ''});
    });

    test('erro da callable chega a quem chamou', () async {
      final functions = _FakeFirebaseFunctions(
        error: FirebaseFunctionsException(
          code: 'failed-precondition',
          message:
              'Partida já tem horário: troque a quadra reagendando na grade',
        ),
      );
      final service = OrganizerMatchScheduleService(functions: functions);

      await expectLater(
        service.assignMatchCourt(matchId: 'm1', courtId: 'Q1'),
        throwsA(isA<FirebaseFunctionsException>()),
      );
    });
  });

  group('OrganizerMatchScheduleService.unscheduleMatch', () {
    test('chama unscheduleMatch só com a partida', () async {
      final functions = _FakeFirebaseFunctions();
      final service = OrganizerMatchScheduleService(functions: functions);

      await service.unscheduleMatch(matchId: ' m1 ');

      expect(functions.calls.single.$1, 'unscheduleMatch');
      expect(functions.calls.single.$2, {'matchId': 'm1'});
    });

    test('erro da callable chega a quem chamou', () async {
      final functions = _FakeFirebaseFunctions(
        error: FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'Partida em andamento não pode ter o agendamento cancelado',
        ),
      );
      final service = OrganizerMatchScheduleService(functions: functions);

      await expectLater(
        service.unscheduleMatch(matchId: 'm1'),
        throwsA(isA<FirebaseFunctionsException>()),
      );
    });
  });
}

/// Fake mínimo de [FirebaseFunctions]: registra (nome, payload) de cada
/// callable e, se [error] vier, lança no `call`.
class _FakeFirebaseFunctions implements FirebaseFunctions {
  _FakeFirebaseFunctions({this.error});

  final FirebaseFunctionsException? error;
  final List<(String, Map<String, dynamic>)> calls = [];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    return _FakeHttpsCallable(this, name);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpsCallable implements HttpsCallable {
  _FakeHttpsCallable(this._functions, this._name);

  final _FakeFirebaseFunctions _functions;
  final String _name;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    _functions.calls.add(
      (_name, Map<String, dynamic>.from(parameters as Map)),
    );
    final error = _functions.error;
    if (error != null) throw error;
    return _FakeHttpsCallableResult<T>();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpsCallableResult<T> implements HttpsCallableResult<T> {
  @override
  T get data => null as T;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
