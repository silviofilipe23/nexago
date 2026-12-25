import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_countdown_face.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_court_label.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_day_progress.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_live_board.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';

import 'focus_passe_fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('focusCourtShortLabelOf', () {
    test('tira a palavra "Quadra" e o "Q" do número', () {
      expect(focusCourtShortLabelOf('Quadra 3'), '3');
      expect(focusCourtShortLabelOf('quadra nº 3'), '3');
      expect(focusCourtShortLabelOf('Q3'), '3');
      expect(focusCourtShortLabelOf('3'), '3');
    });

    test('quadra com nome fica inteira, inclusive começando com N', () {
      expect(focusCourtShortLabelOf('Quadra Central'), 'Central');
      expect(focusCourtShortLabelOf('Quadra Norte'), 'Norte');
      expect(focusCourtShortLabelOf('Arena 2'), 'Arena 2');
    });

    test('sem quadra é null', () {
      expect(focusCourtShortLabelOf(null), isNull);
      expect(focusCourtShortLabelOf('  '), isNull);
      expect(focusCourtShortLabelOf('Quadra'), isNull);
    });
  });

  group('focusCountdownFaceOf', () {
    // 15:00Z = 12:00 em São Paulo.
    final now = DateTime.utc(2026, 12, 26, 15);

    test('no dia: relógio e horário', () {
      final face = focusCountdownFaceOf(
        now.add(const Duration(minutes: 42, seconds: 18)),
        now,
      );
      expect(face.value, '42:18');
      expect(face.caption, 'começa às 12:42');
    });

    test('a menos de 24 h, mas já amanhã, diz amanhã', () {
      final face = focusCountdownFaceOf(
        now.add(const Duration(hours: 20)),
        now,
      );
      expect(face.caption, 'começa amanhã às 08:00');
    });

    test('a mais de um dia mostra a hora, não a contagem', () {
      final face = focusCountdownFaceOf(now.add(const Duration(days: 2)), now);
      expect(face.value, '12:00');
      expect(face.caption, contains('28/12'));
    });

    test('atrasada mostra o atraso e o horário original', () {
      final face = focusCountdownFaceOf(
        now.subtract(const Duration(minutes: 30)),
        now,
      );
      expect(face.value, '30 min');
      expect(face.caption, 'atrasada · era às 11:30');
    });

    test('sem horário não inventa número', () {
      final face = focusCountdownFaceOf(null, now);
      expect(face.value, 'A definir');
      expect(face.isNumeric, isFalse);
    });
  });

  group('focusDayProgressOf', () {
    final now = DateTime.now();
    List<TournamentMatch> of(List<dynamic> cards) => [
      for (final c in cards) c.match as TournamentMatch,
    ];
    List<FocusDaySegmentKind> kinds(FocusDayProgress p) => [
      for (final s in p.segments) s.kind,
    ];

    test('vitória, derrota, próxima e futura; "3 de 4"', () {
      final p = focusDayProgressOf(
        of([
          ...passePast(),
          passeMatch('n', at: now.add(const Duration(minutes: 60))),
          passeMatch('l', at: now.add(const Duration(hours: 3))),
        ]),
        {myTeam},
        now,
      );
      expect(kinds(p), [
        FocusDaySegmentKind.win,
        FocusDaySegmentKind.loss,
        FocusDaySegmentKind.next,
        FocusDaySegmentKind.upcoming,
      ]);
      expect((p.position, p.total), (3, 4));
      // O último jogo acabou há 60 min e o próximo é em 60.
      expect(p.segments[2].fraction, closeTo(0.5, 0.01));
    });

    test('primeiro jogo do dia não tem intervalo a medir', () {
      final p = focusDayProgressOf(
        of([passeMatch('n', at: now.add(const Duration(minutes: 60)))]),
        {myTeam},
        now,
      );
      expect(p.segments.single.fraction, isNull);
      expect(p.position, 1);
    });

    test('em quadra vira segmento ao vivo; cancelada não conta', () {
      final p = focusDayProgressOf(
        of([
          passeMatch('n', at: now, status: 'In Progress'),
          passeMatch('x', at: now, status: 'Canceled'),
        ]),
        {myTeam},
        now,
      );
      expect(kinds(p), [FocusDaySegmentKind.live]);
    });

    test('dia encerrado: posição é o total; sem jogo, vazio', () {
      final p = focusDayProgressOf(of(passePast()), {myTeam}, now);
      expect((p.position, p.total), (2, 2));
      expect(focusDayProgressOf(const [], {myTeam}, now).total, 0);
    });
  });

  group('focusLiveBoardOf', () {
    final match = passeMatch(
      'n',
      status: 'In Progress',
      sets: const [(21, 18), (14, 11)],
      currentSet: 1,
      serving: myTeam,
    ).match;

    test('atleta em cima, de qualquer lado', () {
      final asA = focusLiveBoardOf(match, iAmA: true)!;
      expect((asA.setNumber, asA.mySets, asA.theirSets), (2, 1, 0));
      expect((asA.myPoints, asA.theirPoints), ('14', '11'));
      expect(asA.iServe, isTrue);
      expect(asA.line, '1–0 · 2º set 14-11');

      final asB = focusLiveBoardOf(match, iAmA: false)!;
      expect((asB.mySets, asB.theirSets), (0, 1));
      expect((asB.myPoints, asB.theirPoints), ('11', '14'));
      expect(asB.iServe, isFalse);
    });

    test('fora do ao vivo não há placar', () {
      expect(focusLiveBoardOf(passeMatch('n').match, iAmA: true), isNull);
    });
  });
}
