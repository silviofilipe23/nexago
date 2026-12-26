import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_session.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_source.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import 'duel_domain_fixtures.dart';

List<String> _queue(
  PredictionDuelSession session,
  PredictionDuelSource source,
  Map<String, String> picks,
) => [for (final card in session.queue(source, picks)) card.match.id];

Map<String, String> _with(Map<String, String> picks, String id, String side) =>
    {...picks, id: '$id-$side'};

void main() {
  final source = biaSource();
  final start = PredictionDuelSession.start(source, biaPicks);

  test('na chegada: o que falta primeiro, depois o que começa primeiro', () {
    expect(_queue(start, source, biaPicks), ['j18', 'j20', 'j17', 'j19']);
    expect(start.currentId, 'j18');
  });

  test('palpitar não mexe na fila nem no jogo em cena', () {
    final picks = _with(biaPicks, 'j18', 'A');
    final view = duelView(source, picks, start);

    expect(idsOf(view), ['j18', 'j20', 'j17', 'j19']);
    expect(view.currentIndex, 0);
    expect(start.synced(source, picks), same(start));
  });

  test('horário remarcado no meio da sessão também não mexe na fila', () {
    final moved = duelSource(
      replacing(duelCards, duelCard('j18', number: 18, time: '20:00')),
    );

    final session = start.synced(moved, biaPicks);

    expect(_queue(session, moved, biaPicks), ['j18', 'j20', 'j17', 'j19']);
  });

  group('depois do palpite', () {
    test('vai ao próximo que falta e guarda de onde saiu', () {
      final picks = _with(biaPicks, 'j18', 'A');
      final session = start.advancedAfterPick(
        source,
        picks,
        pickedMatchId: 'j18',
      );

      expect(session.currentId, 'j20');
      expect(session.lastPickedId, 'j18');
    });

    test('dá a volta na fila', () {
      final picks = _with(biaPicks, 'j20', 'A');
      final session = start
          .goTo(source, biaPicks, 'j20')
          .advancedAfterPick(source, picks, pickedMatchId: 'j20');

      expect(session.currentId, 'j18');
    });

    test('sem nada faltando, fica onde está', () {
      final picks = _with(_with(biaPicks, 'j18', 'A'), 'j20', 'A');

      expect(
        start.advancedAfterPick(source, picks, pickedMatchId: 'j18'),
        same(start),
      );
    });

    test('se o palco já saiu do jogo palpitado, não avança', () {
      final elsewhere = start.goTo(source, biaPicks, 'j19');

      expect(
        elsewhere.advancedAfterPick(source, biaPicks, pickedMatchId: 'j18'),
        same(elsewhere),
      );
    });

    test('com a categoria em dia, solta o filtro e segue nas outras', () {
      final picks = _with(biaPicks, 'j18', 'A');
      final session = start
          .filteredBy(source, biaPicks, 'fem')
          .advancedAfterPick(source, picks, pickedMatchId: 'j18');

      expect(session.currentId, 'j20');
      expect(session.categoryId, isEmpty);
    });
  });

  group('navegar', () {
    test('próximo dá a volta e anterior para no primeiro', () {
      final last = start.goTo(source, biaPicks, 'j19');

      expect(last.next(source, biaPicks).currentId, 'j18');
      expect(last.previous(source, biaPicks).currentId, 'j17');
      expect(start.previous(source, biaPicks), same(start));
    });

    test('sair do jogo apaga o "Você foi de"', () {
      final picks = _with(biaPicks, 'j18', 'A');
      final advanced = start.advancedAfterPick(
        source,
        picks,
        pickedMatchId: 'j18',
      );

      expect(advanced.next(source, picks).lastPickedId, isNull);
      expect(advanced.goTo(source, picks, 'j18').lastPickedId, isNull);
    });

    test('ir a jogo fora da fila não faz nada', () {
      expect(start.goTo(source, biaPicks, 'j01'), same(start));
      expect(start.goTo(source, biaPicks, 'j15'), same(start));
      expect(start.goTo(source, biaPicks, 'nenhum'), same(start));
    });

    test('ir a jogo de outra categoria solta o filtro', () {
      final session = start
          .filteredBy(source, biaPicks, 'fem')
          .goTo(source, biaPicks, 'j19');

      expect(session.currentId, 'j19');
      expect(session.categoryId, isEmpty);
    });

    test('o filtro vale para a fila e vai ao que falta', () {
      final session = start.filteredBy(source, biaPicks, 'fem');

      expect(_queue(session, source, biaPicks), ['j18', 'j17']);
      expect(session.currentId, 'j18');
      expect(start.filteredBy(source, biaPicks, 'vazia'), same(start));
    });
  });

  test('torcer: os ao vivo em que palpitei e depois os abertos por hora', () {
    final picks = _with(_with(biaPicks, 'j18', 'A'), 'j20', 'A');
    final session = start.cheer(source, picks);

    expect(_queue(session, source, picks), [
      'j15', 'j16', 'j17', 'j18', 'j19', 'j20', //
    ]);
    expect(session.currentId, 'j15');

    final onlyOne = {...picks}..remove('j15');
    expect(start.cheer(source, onlyOne).currentId, 'j16');
  });

  group('o stream troca o chão', () {
    PredictionDuelSource started(List<String> ids) => duelSource([
      for (final card in duelCards)
        ids.contains(card.match.id)
            ? duelCard(card.match.id, status: kDuelLive)
            : card,
    ]);

    test('o jogo em cena que começa cede ao seguinte', () {
      final now = started(['j18']);
      final session = start.synced(now, biaPicks);

      expect(_queue(session, now, biaPicks), ['j20', 'j17', 'j19']);
      expect(session.currentId, 'j20');
    });

    test('o último que começa cede ao anterior', () {
      final session = start
          .goTo(source, biaPicks, 'j19')
          .synced(started(['j19']), biaPicks);

      expect(session.currentId, 'j17');
    });

    test('outro jogo que começa não tira o atleta do lugar', () {
      final now = started(['j18']);
      final at = start.goTo(source, biaPicks, 'j17');
      final view = duelView(now, biaPicks, at);

      expect(at.synced(now, biaPicks).currentId, 'j17');
      expect(view.current?.matchId, 'j17');
      expect(view.currentIndex, 1);
    });

    test('jogo que a chave define entra no fim, mesmo começando antes', () {
      final now = duelSource([
        duelCard('novo', time: '08:00', number: 30),
        ...duelCards,
      ]);
      final session = start.synced(now, biaPicks);

      expect(_queue(session, now, biaPicks).last, 'novo');
      expect(session.currentId, 'j18');
    });

    test('cancelado sai da fila', () {
      final now = duelSource(
        replacing(
          duelCards,
          duelCard('j18', status: TournamentMatchStatus.canceled),
        ),
      );

      expect(start.synced(now, biaPicks).currentId, 'j20');
    });

    test('a categoria filtrada que esvazia solta o filtro', () {
      final session = start
          .filteredBy(source, biaPicks, 'misto')
          .synced(started(['j20']), biaPicks);

      expect(session.categoryId, isEmpty);
      expect(session.currentId, 'j17');
    });

    test('"Você foi de" cai quando aquele jogo começa', () {
      final picks = _with(biaPicks, 'j18', 'A');
      final session = start
          .advancedAfterPick(source, picks, pickedMatchId: 'j18')
          .synced(started(['j18']), picks);

      expect(session.currentId, 'j20');
      expect(session.lastPickedId, isNull);
    });

    test('torcendo, o jogo aberto que começa fica no lugar', () {
      final picks = _with(_with(biaPicks, 'j18', 'A'), 'j20', 'A');
      final cheering = start.cheer(source, picks).goTo(source, picks, 'j17');
      final now = started(['j17']);
      final session = cheering.synced(now, picks);

      expect(session.currentId, 'j17');
      expect(_queue(session, now, picks), _queue(cheering, source, picks));
    });

    test('começado o último aberto, o palco passa a torcer', () {
      final now = started(['j17', 'j18', 'j19', 'j20']);
      final session = start.goTo(source, biaPicks, 'j19').synced(now, biaPicks);

      expect(session.isCheering, isTrue);
      expect(session.currentId, 'j19');
    });

    test('tudo acabou: palco vazio, e o próximo jogo entra em cena', () {
      final over = duelSource(const []);
      final empty = start.synced(over, biaPicks);
      expect(empty.currentId, isNull);
      expect(empty.next(over, biaPicks), same(empty));
      expect(duelView(over, biaPicks, start).currentIndex, 0);

      expect(empty.synced(source, biaPicks).currentId, isNotNull);
    });

    test('sessão atrasada nunca dá índice inválido', () {
      final views = [
        for (final id in ['j17', 'j18', 'j19', 'j20'])
          duelView(started([id]), biaPicks, start.goTo(source, biaPicks, id)),
      ];

      for (final view in views) {
        expect(view.currentIndex, inInclusiveRange(0, view.games.length - 1));
        expect(view.segments[view.currentIndex].isCurrent, isTrue);
      }
    });
  });
}
