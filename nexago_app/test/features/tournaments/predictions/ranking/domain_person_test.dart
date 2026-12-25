import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_person_logic.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import 'domain_fixtures.dart';

PredictionPersonSheet? sheetOf(
  String userId,
  List<TournamentPredictionEntry> entries, {
  List<TournamentMatchCardViewModel>? cards = const [],
}) =>
    buildPredictionPersonSheet(boardOf(entries, cards: cards), userId: userId);

/// A folha de Théo com os palpites dele ([theirs]) e os de quem olha ([mine]).
PredictionPersonSheet compare({
  required List<TournamentMatchCardViewModel> cards,
  Map<String, String> theirs = const {},
  Map<String, String>? mine = const {},
}) => sheetOf('theo', [
  entryOf('theo', picks: picksOf(theirs)),
  if (mine != null) entryOf(kViewer, picks: picksOf(mine)),
], cards: cards)!;

PredictionCompareTab tabOf(
  PredictionPersonSheet sheet,
  PredictionCompareTabKind kind,
) => sheet.tabs.singleWhere((tab) => tab.kind == kind);

void main() {
  group('números', () {
    List<PredictionPersonStat> stats(
      TournamentPredictionEntry theo, {
      TournamentPredictionEntry? me,
      List<TournamentMatchCardViewModel>? cards,
      String of = 'theo',
    }) => sheetOf(of, [theo, ?me], cards: cards ?? [decided('m')])!.stats;

    test(
      'lugar: subiu, caiu, não mudou; sem posição anterior, não diz nada',
      () {
        PredictionPersonStat place(int? previous) => stats(
          entryOf('theo', score: 1, previousRank: previous),
          me: entryOf(kViewer, score: 5),
        ).first;

        expect(place(3).value, '2');
        expect(place(3).suffix, 'º');
        expect(place(3).label, 'lugar');
        expect(
          (place(3).note, place(3).tone),
          ('subiu 1', PredictionStatTone.up),
        );
        expect(
          (place(1).note, place(1).tone),
          ('caiu 1', PredictionStatTone.down),
        );
        expect(
          (place(2).note, place(2).tone),
          ('não mudou', PredictionStatTone.neutral),
        );
        expect(
          (place(null).note, place(null).tone),
          ('', PredictionStatTone.neutral),
        );
      },
    );

    test('pontos em relação a quem olha', () {
      PredictionPersonStat points(int theirs, int? mine) => stats(
        entryOf('theo', score: theirs, picks: fillerPicks(4)),
        me: mine == null ? null : entryOf(kViewer, score: mine),
      )[1];

      expect(points(3, 2).note, '1 a mais que você');
      expect(points(1, 5).note, '4 a menos que você');
      expect(points(1, 5).label, 'ponto');
      expect(points(3, 3).note, 'iguais aos seus');
      expect(points(3, null).note, '4 palpites');
      expect(points(3, null).label, 'pontos');
    });

    test('acertos sobre os palpites já decididos', () {
      final cards = [decided('a'), decided('b'), live('c'), canceled('d')];
      final hits = stats(
        entryOf(
          'theo',
          picks: picksOf({'a': 'A', 'b': 'B', 'c': 'A', 'd': 'A'}),
        ),
        cards: cards,
      )[2];
      expect(
        (hits.value, hits.suffix, hits.label, hits.note),
        ('1', 'de 2', 'acerto', '1 em jogo'),
      );

      final none = stats(
        entryOf('theo', picks: picksOf({'c': 'A'})),
        cards: cards,
      )[2];
      expect(
        (none.value, none.suffix, none.label, none.note),
        ('0', '', 'acertos', 'sem resultado'),
      );
    });

    test('quem olha vê os próprios palpites nos pontos', () {
      final mine = stats(
        entryOf('theo'),
        me: entryOf(kViewer, picks: fillerPicks(17)),
        of: kViewer,
      )[1];

      expect(mine.note, '17 palpites');
    });

    test('na largada não há números', () {
      expect(
        sheetOf('theo', [entryOf('theo')], cards: [open('m')])!.stats,
        isEmpty,
      );
    });
  });

  group('comparação', () {
    test('separa diferentes, iguais e só um deu', () {
      final sheet = compare(
        cards: [decided('a'), decided('b'), decided('c'), decided('d')],
        theirs: {'a': 'A', 'b': 'A', 'c': 'A'},
        mine: {'a': 'B', 'b': 'A', 'd': 'B'},
      );

      expect(
        [for (final tab in sheet.tabs) (tab.kind, tab.count, tab.label)],
        [
          (PredictionCompareTabKind.differ, 1, 'diferente'),
          (PredictionCompareTabKind.same, 1, 'igual'),
          (PredictionCompareTabKind.onlyOne, 2, 'só um deu'),
        ],
      );
      expect(sheet.initialTab, 0);
      expect(sheet.sectionTitle, 'Seus palpites e os de Théo');
      expect(sheet.sectionLine, '2 jogos em comum, dos 4 que já começaram');
      expect(sheet.note, 'Jogo aberto só entra aqui quando começar.');
      expect(sheet.actionKind, PredictionPersonActionKind.openProfile);
      expect(sheet.actionLabel, 'Ver perfil de Théo');
      expect(sheet.neighbors, isEmpty);
      expect(sheet.pendingGames, isEmpty);
    });

    test('abre no primeiro recorte com jogo; os vazios continuam lá', () {
      final same = compare(
        cards: [decided('a')],
        theirs: {'a': 'A'},
        mine: {'a': 'A'},
      );
      expect(same.initialTab, 1);
      expect(same.tabs.first.label, 'diferentes');
      expect(same.tabs.first.summary, 'Nenhum jogo aqui.');
      expect(same.sectionLine, '1 jogo em comum, do único que já começou');

      final onlyOne = compare(
        cards: [decided('a'), decided('b')],
        theirs: {'a': 'A'},
        mine: {'b': 'A'},
      );
      expect(onlyOne.initialTab, 2);
      expect(onlyOne.sectionLine, '0 jogos em comum, dos 2 que já começaram');
    });

    test('partida aberta ou cancelada nunca aparece', () {
      final sheet = compare(
        cards: [open('o'), canceled('c'), live('l'), decided('d')],
        theirs: {'o': 'A', 'c': 'A', 'l': 'A', 'd': 'A'},
        mine: {'o': 'B', 'c': 'B', 'l': 'B', 'd': 'B'},
      );

      final shown = {
        for (final tab in sheet.tabs)
          for (final game in tab.games) game.matchId,
      };
      expect(shown, {'l', 'd'});
      expect(sheet.sectionLine, '2 jogos em comum, dos 2 que já começaram');
    });

    test('só com palpite em jogo aberto, avisa e não compara', () {
      final sheet = compare(
        cards: [open('o'), decided('d')],
        theirs: {'o': 'A'},
        mine: {'o': 'B', 'd': 'A'},
      );

      expect(sheet.tabs, isEmpty);
      expect(sheet.initialTab, 0);
      expect(sheet.sectionLine, 'Ainda sem jogo para comparar');
      expect(
        sheet.note,
        'Théo só tem palpites em jogos que não começaram. '
        'A comparação aparece quando a partida começar.',
      );
    });

    test('sem palpite em jogo aberto, não promete comparação', () {
      const neutral = 'Ainda não há jogos para comparar com Théo.';
      final onlyCanceled = compare(
        cards: [canceled('c'), open('o')],
        theirs: {'c': 'A'},
        mine: {'o': 'A'},
      );
      expect(onlyCanceled.tabs, isEmpty);
      expect(onlyCanceled.note, neutral);
      expect(compare(cards: [open('o')]).note, neutral);

      final mixed = compare(
        cards: [canceled('c'), open('o')],
        theirs: {'c': 'A', 'o': 'A'},
      );
      expect(mixed.note, startsWith('Théo só tem palpites em jogos'));
    });

    test('quem olha sem palpite vê só os da pessoa', () {
      final sheet = compare(
        cards: [decided('a'), live('b')],
        theirs: {'a': 'A', 'b': 'A'},
        mine: null,
      );

      expect(sheet.sectionTitle, 'Os palpites de Théo');
      expect(sheet.sectionLine, isEmpty);
      expect(sheet.tabs.single.kind, PredictionCompareTabKind.onlyOne);
      expect(sheet.tabs.single.count, 2);
      expect(sheet.tabs.single.summary, 'Théo acertou 1. 1 está ao vivo.');
    });

    test('resumo dos diferentes conta acertos e jogos ao vivo', () {
      String summary(int liveGames) {
        final liveCards = [for (var i = 0; i < liveGames; i++) live('l$i')];
        final liveIds = [for (final card in liveCards) card.match.id];
        return tabOf(
          compare(
            cards: [
              decided('a'),
              decided('b'),
              decided('c', 'B'),
              ...liveCards,
            ],
            theirs: {
              'a': 'A',
              'b': 'A',
              'c': 'A',
              for (final id in liveIds) id: 'A',
            },
            mine: {
              'a': 'B',
              'b': 'B',
              'c': 'B',
              for (final id in liveIds) id: 'B',
            },
          ),
          PredictionCompareTabKind.differ,
        ).summary;
      }

      expect(summary(0), 'Você acertou 1, Théo acertou 2.');
      expect(summary(1), 'Você acertou 1, Théo acertou 2. 1 está ao vivo.');
      expect(summary(2), 'Você acertou 1, Théo acertou 2. 2 estão ao vivo.');
    });

    test('resumo dos iguais', () {
      String summary(List<TournamentMatchCardViewModel> cards) {
        final picks = {for (final card in cards) card.match.id: 'A'};
        return tabOf(
          compare(cards: cards, theirs: picks, mine: picks),
          PredictionCompareTabKind.same,
        ).summary;
      }

      final closed = [decided('a'), decided('b'), decided('c', 'B')];
      expect(summary(closed), 'Vocês acertaram 2 e erraram 1.');
      expect(
        summary([...closed, live('l')]),
        'Vocês acertaram 2, erraram 1 e 1 está ao vivo.',
      );
      expect(
        summary([...closed, live('l'), live('k')]),
        'Vocês acertaram 2, erraram 1 e 2 estão ao vivo.',
      );
    });

    test('o desfecho de cada jogo', () {
      String outcome(String? theirs, String? mine, {bool isLive = false}) {
        final sheet = compare(
          cards: [if (isLive) live('m') else decided('m'), decided('z')],
          theirs: {'m': ?theirs, 'z': 'A'},
          mine: {'m': ?mine, 'z': 'A'},
        );
        return [
          for (final tab in sheet.tabs) ...tab.games,
        ].singleWhere((game) => game.matchId == 'm').outcomeLabel;
      }

      expect(outcome('A', 'B'), 'Théo acertou');
      expect(outcome('B', 'A'), 'Você acertou');
      expect(outcome('A', 'A'), 'Os dois acertaram');
      expect(outcome('B', 'B'), 'Os dois erraram');
      expect(outcome(null, 'B'), 'Você errou');
      expect(outcome(null, 'A'), 'Você acertou');
      expect(outcome('B', null), 'Théo errou');
      expect(outcome('A', 'B', isLive: true), 'Ao vivo');
    });

    test('os lados mostram vencedor e quem palpitou onde', () {
      final sheet = compare(
        cards: [decided('m'), live('l')],
        theirs: {'m': 'A', 'l': 'A'},
        mine: {'m': 'B', 'l': 'B'},
      );
      final games = {
        for (final game in sheet.tabs.first.games) game.matchId: game,
      };
      final [a, b] = games['m']!.sides;

      expect(a.name, 'Dupla A de m');
      expect((a.won, a.lost), (true, false));
      expect((a.pickedByViewer, a.pickedByOther), (false, true));
      expect((b.won, b.lost), (false, true));
      expect((b.pickedByViewer, b.pickedByOther), (true, false));
      expect(games['l']!.isLive, isTrue);
      for (final side in games['l']!.sides) {
        expect((side.won, side.lost), (false, false));
      }
    });

    test('encerrada sem vencedor gravado não acusa erro', () {
      final odd = matchCard('m', status: TournamentMatchStatus.completed);
      final sheet = compare(cards: [odd], theirs: {'m': 'A'}, mine: {'m': 'A'});
      final same = tabOf(sheet, PredictionCompareTabKind.same);

      expect(same.summary, 'Vocês acertaram 0 e erraram 0.');
      expect(same.games.single.outcomeLabel, isEmpty);
    });

    test('nomeia categoria e fase como o pódio', () {
      final semi = matchCard(
        's',
        status: TournamentMatchStatus.inProgress,
        type: 'knockout',
        pool: '',
        round: 2,
        number: 7,
      );
      // A final ainda sem equipes não é palpitável, mas localiza a semifinal.
      final last = matchCard(
        'f',
        type: 'final',
        pool: '',
        round: 3,
        number: 9,
        withTeams: false,
      );
      final sheet = compare(
        cards: [semi, last, decided('g')],
        theirs: {'s': 'A', 'g': 'A'},
        mine: {'s': 'B', 'g': 'B'},
      );

      expect(
        {for (final game in sheet.tabs.first.games) game.whereLabel},
        {
          'Masculino Intermediário, Semifinal',
          'Masculino Intermediário, Grupo B',
        },
      );
    });
  });

  group('quem olha', () {
    test('vizinhos logo acima e logo abaixo', () {
      List<(String, String)> neighbors({
        required (int, int) above,
        required (int, int) below,
      }) => [
        for (final n in sheetOf(
          kViewer,
          [
            entryOf('rafa', score: 20),
            entryOf('theo', score: above.$1, picks: fillerPicks(above.$2)),
            entryOf(kViewer, score: 9, picks: fillerPicks(14)),
            entryOf('caio', score: below.$1, picks: fillerPicks(below.$2)),
          ],
          cards: [decided('m')],
        )!.neighbors)
          (n.title, n.detail),
      ];

      expect(neighbors(above: (10, 1), below: (7, 1)), [
        ('Théo Barros, 2º', '1 ponto na sua frente'),
        ('Caio Antunes, 4º', '2 pontos atrás de você'),
      ]);
      expect(neighbors(above: (9, 15), below: (9, 12)), [
        ('Théo Barros, 2º', 'Mesmos pontos, 1 palpite a mais'),
        ('Caio Antunes, 4º', 'Mesmos pontos, 2 palpites a menos'),
      ]);
      expect(
        neighbors(above: (10, 1), below: (9, 14)).last.$2,
        'Mesmos pontos, mesmo número de palpites',
      );
    });

    test('nas pontas do ranking há um vizinho só, e sozinho nenhum', () {
      PredictionPersonSheet mine(int score, {bool alone = false}) => sheetOf(
        kViewer,
        [entryOf(kViewer, score: score), if (!alone) entryOf('theo', score: 5)],
        cards: [decided('m')],
      )!;

      expect(mine(9).neighbors.single.title, 'Théo Barros, 2º');
      expect(mine(1).neighbors.single.title, 'Théo Barros, 1º');
      expect(mine(1, alone: true).neighbors, isEmpty);
    });

    test('palpites sem resultado, ao vivo primeiro, com os abertos', () {
      final sheet = sheetOf(
        kViewer,
        [
          entryOf(
            kViewer,
            picks: picksOf({'o': 'B', 'l': 'A', 'd': 'A', 'c': 'A'}),
          ),
        ],
        cards: [open('o'), live('l'), decided('d'), canceled('c')],
      )!;

      expect(
        [for (final g in sheet.pendingGames) (g.matchId, g.outcomeLabel)],
        [('l', 'Ao vivo'), ('o', 'Não começou')],
      );
      final openSides = sheet.pendingGames.last.sides;
      expect([for (final s in openSides) s.pickedByViewer], [false, true]);
      expect([for (final s in openSides) s.pickedByOther], [false, false]);
      expect(sheet.sectionTitle, 'Ainda em jogo para você');
      expect(sheet.sectionLine, isEmpty);
      expect(sheet.actionKind, PredictionPersonActionKind.sharePosition);
      expect(sheet.actionLabel, 'Compartilhar minha posição');
    });

    test('sem palpite em jogo, diz isso', () {
      final sheet = sheetOf(
        kViewer,
        [
          entryOf(kViewer, picks: picksOf({'d': 'A'})),
        ],
        cards: [decided('d')],
      )!;

      expect(sheet.pendingGames, isEmpty);
      expect(sheet.sectionLine, 'Nenhum palpite em jogo agora');
    });

    test('lembra das partidas abertas sem palpite', () {
      String note(int count) => sheetOf(
        kViewer,
        [entryOf(kViewer)],
        cards: [for (var i = 0; i < count; i++) open('o$i')],
      )!.note;

      expect(note(0), isEmpty);
      expect(note(1), 'Mais 1 partida aberta espera o seu palpite.');
      expect(note(2), 'Mais 2 partidas abertas esperam o seu palpite.');
    });

    test('na largada não há vizinhos nem posição a compartilhar', () {
      final sheet = sheetOf(
        kViewer,
        [entryOf(kViewer), entryOf('theo')],
        cards: [open('m')],
      )!;

      expect(sheet.neighbors, isEmpty);
      expect(sheet.actionLabel, 'Compartilhar o ranking');
    });
  });

  group('nível e cidade', () {
    String subtitle(String uid, {bool private = false, bool missing = false}) {
      final board = boardOf(
        [entryOf(uid)],
        profiles: {
          if (!missing)
            uid: profileOf(
              uid,
              'Nome Qualquer',
              city: 'Goiânia · GO',
              level: 'Intermediário 1',
              private: private,
            ),
        },
      );
      return buildPredictionPersonSheet(board, userId: uid)!.subtitle;
    }

    test('de outra pessoa e de quem olha', () {
      expect(subtitle('theo'), 'Intermediário 1, Goiânia');
      expect(subtitle(kViewer), 'Você, Intermediário 1, Goiânia');
    });

    test('perfil privado ou ausente não mostra nada', () {
      expect(subtitle('theo', private: true), isEmpty);
      expect(subtitle('theo', missing: true), isEmpty);
      expect(subtitle(kViewer, private: true), 'Você');
    });
  });

  test('sem folha para quem não está no ranking ou sem as partidas', () {
    expect(sheetOf('ninguem', [entryOf('theo')]), isNull);
    expect(sheetOf('theo', [entryOf('theo')], cards: null), isNull);
  });
}
