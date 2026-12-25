import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_board.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view_logic.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'domain_fixtures.dart';

PredictionRankingView viewOf(
  List<TournamentPredictionEntry> entries, {
  List<TournamentMatchCardViewModel>? cards = const [],
  String? viewerId = kViewer,
  TournamentPredictionEntry? viewerEntry,
}) => buildPredictionRankingView(
  boardOf(entries, cards: cards, viewerId: viewerId, viewerEntry: viewerEntry),
);

/// Pontos na ordem dada; as pessoas são p1, p2... e [viewerAt] é quem olha.
List<TournamentPredictionEntry> ranked(
  List<int> points, {
  int? viewerAt,
  int? previousRank,
}) => [
  for (final (i, score) in points.indexed)
    entryOf(
      i + 1 == viewerAt ? kViewer : 'p${i + 1}',
      score: score,
      previousRank: i + 1 == viewerAt ? previousRank : null,
      picks: fillerPicks(30 - i),
    ),
];

void main() {
  group('fase', () {
    test('largada enquanto nenhuma partida palpitável terminou', () {
      final view = viewOf(
        [entryOf('rafa', picks: fillerPicks(2))],
        cards: [open('m1'), live('m2'), canceled('m3')],
      );

      expect(view.phase, PredictionRankingPhase.lineup);
      expect(view.podium, isEmpty);
      expect(view.rows, isEmpty);
    });

    test('em disputa com a primeira partida decidida', () {
      final view = viewOf([entryOf('rafa')], cards: [decided('m1')]);

      expect(view.phase, PredictionRankingPhase.standings);
      expect(view.lineup, isNull);
    });

    test('sem partidas, vale ponto ou posição anterior', () {
      PredictionRankingPhase phase(TournamentPredictionEntry entry) =>
          viewOf([entry], cards: null).phase;

      expect(phase(entryOf('rafa')), PredictionRankingPhase.lineup);
      expect(
        phase(entryOf('rafa', score: 1)),
        PredictionRankingPhase.standings,
      );
      expect(
        phase(entryOf('rafa', previousRank: 1)),
        PredictionRankingPhase.standings,
      );
    });

    test('Rei/Rainha da Praia encerrado não começa a disputa', () {
      final kob = matchCard(
        'k',
        status: 'Completed',
        winner: 'A',
        type: 'kob_group',
      );
      expect(kob.match.isKingOfBeach, isTrue);

      final view = viewOf([entryOf('rafa')], cards: [kob, open('m1')]);

      expect(view.phase, PredictionRankingPhase.lineup);
    });
  });

  group('andamento', () {
    String line(List<TournamentMatchCardViewModel> cards) =>
        viewOf([entryOf('rafa')], cards: cards).progressLine;

    test('conta decididas e ao vivo, omitindo a parte zerada', () {
      expect(
        line([decided('a'), decided('b'), live('c'), live('d')]),
        '2 jogos decididos, 2 ao vivo',
      );
      expect(line([decided('a')]), '1 jogo decidido');
      expect(line([live('a'), live('b')]), '2 ao vivo');
      expect(line([open('a'), canceled('b')]), '');
    });
  });

  group('pódio', () {
    List<int> tiers(List<int> points) => [
      for (final step in viewOf(ranked(points), cards: [decided('m')]).podium)
        step.tier,
    ];

    test('empate fica na mesma altura', () {
      expect(tiers([12, 11, 10]), [0, 1, 2]);
      expect(tiers([12, 11, 11]), [0, 1, 1]);
      expect(tiers([12, 12, 11]), [0, 0, 1]);
      expect(tiers([12, 12, 12]), [0, 0, 0]);
    });

    test('com menos de três pessoas, só os degraus que existem', () {
      expect(tiers([3]), [0]);
      expect(tiers([3, 1]), [0, 1]);
    });

    test('textos do degrau, no singular e no plural', () {
      final view = viewOf(
        [
          entryOf('rafa', score: 12, picks: fillerPicks(16)),
          entryOf(kViewer, score: 1, picks: fillerPicks(1)),
        ],
        cards: [decided('m')],
      );
      final [first, second] = view.podium;

      expect(first.place, 1);
      expect(first.pointsUnit, 'pontos');
      expect(first.picksLabel, '16 palpites');
      expect(first.semanticLabel, '1º lugar, Rafa Lima, 12 pontos');
      expect(first.isViewer, isFalse);
      expect(second.pointsUnit, 'ponto');
      expect(second.picksLabel, '1 palpite');
      expect(second.semanticLabel, '2º lugar, Bia Monteiro, você, 1 ponto');
      expect(second.isViewer, isTrue);
    });
  });

  group('linhas', () {
    test('começam no 4º, com a ordem canônica do ranking', () {
      final entries = ranked([9, 8, 7, 6, 5]);

      final view = viewOf(entries.reversed.toList(), cards: [decided('m')]);

      expect([for (final row in view.rows) row.rank], [4, 5]);
      expect([for (final row in view.rows) row.person.userId], ['p4', 'p5']);
      expect(view.totalPlayers, 5);
    });

    test('explicam o empate só na primeira linha', () {
      List<String?> notes(List<int> points) => [
        for (final row in viewOf(ranked(points), cards: [decided('m')]).rows)
          row.tieNote,
      ];

      expect(notes([9, 8, 7, 7, 7]), ['Empate com o 3º', null]);
      expect(notes([9, 7, 7, 7]), ['Empate com o 2º e o 3º']);
      expect(notes([7, 7, 7, 7]), ['Empate com o 1º, o 2º e o 3º']);
      expect(notes([9, 8, 7, 6]), [null]);
    });

    test('dizem quantos palpites seguem em jogo', () {
      String support(Map<String, String> picks) => viewOf(
        [
          ...ranked([9, 8, 7]),
          entryOf('theo', picks: picks),
        ],
        cards: [decided('d'), live('l'), open('o'), canceled('c')],
      ).rows.single.supportLine;

      expect(support(picksOf({'d': 'A'})), '1 palpite');
      expect(support(picksOf({'d': 'A', 'l': 'A'})), '2 palpites, 1 em jogo');
      expect(
        support(picksOf({'l': 'A', 'o': 'B'})),
        '2 palpites, todos em jogo',
      );
      expect(support(picksOf({'l': 'A'})), '1 palpite, em jogo');
      expect(support(picksOf({'l': 'A', 'c': 'A'})), '2 palpites, 1 em jogo');
      expect(support(picksOf({'c': 'A'})), '1 palpite');
    });

    test('a leitura de tela traz lugar, nome, pontos e movimento', () {
      final view = viewOf(
        ranked([12, 11, 10, 10, 10, 10, 9], viewerAt: 7, previousRank: 10),
        cards: [decided('m')],
      );

      expect(view.rows.last.delta, 3);
      expect(
        view.rows.last.semanticLabel,
        '7º lugar, Bia Monteiro, você, 9 pontos, subiu 3 posições',
      );
    });
  });

  group('cápsula de quem olha, em disputa', () {
    PredictionViewerCapsule capsule(
      List<int> points, {
      required int at,
      int? previousRank,
    }) => viewOf(
      ranked(points, viewerAt: at, previousRank: previousRank),
      cards: [decided('m')],
    ).viewer;

    test('fora do pódio: lugar, distância e índice da linha', () {
      final me = capsule([9, 8, 7, 6, 4], at: 5, previousRank: 3);

      expect(me.standing, PredictionViewerStanding.ranked);
      expect(me.title, 'Você, 5º de 5');
      expect(me.detail, '2 pontos atrás de Atleta');
      expect(me.moveLabel, 'caiu 2');
      expect(me.points, 4);
      expect(me.rowIndex, 1);
      expect(me.person?.name, 'Bia Monteiro');
      expect(
        me.semanticLabel,
        '5º lugar, Bia Monteiro, você, 4 pontos, caiu 2 posições. '
        'Ir para a sua linha',
      );
    });

    test('no pódio, o toque volta ao pódio', () {
      final me = capsule([9, 8, 7], at: 3);

      expect(me.rowIndex, isNull);
      expect(me.semanticLabel, endsWith(', 7 pontos. Voltar ao pódio'));
    });

    test('na frente', () {
      expect(capsule([9, 8], at: 1).detail, 'Na frente de todo mundo');
    });

    test('sem movimento ou sem posição anterior, não diz que mudou', () {
      expect(capsule([9, 8], at: 2, previousRank: 2).moveLabel, isNull);
      expect(capsule([9, 8], at: 2).moveLabel, isNull);
      expect(capsule([9, 8], at: 2, previousRank: 3).moveLabel, 'subiu 1');
    });

    test('distância: nome inteiro, primeiro nome no longo e no empate', () {
      String detail(String above, int points) => viewOf(
        [
          entryOf(above, score: points, picks: fillerPicks(5)),
          entryOf(kViewer, score: 9),
        ],
        cards: [decided('m')],
      ).viewer.detail;

      expect(detail('theo', 10), '1 ponto atrás de Théo Barros');
      expect(detail('gui', 11), '2 pontos atrás de Guilherme');
      expect(detail('theo', 9), 'Mesmos pontos de Théo');
    });

    test('perfil que não carregou deixa a cápsula sem rosto', () {
      final board = boardOf(
        [entryOf(kViewer, score: 1)],
        cards: [decided('m')],
        profiles: const {},
      );

      expect(buildPredictionRankingView(board).viewer.person, isNull);
    });
  });

  group('quem olha de fora', () {
    test('conta as partidas abertas', () {
      PredictionViewerCapsule outside(
        List<TournamentMatchCardViewModel>? cards,
      ) => viewOf([entryOf('rafa')], cards: cards).viewer;

      final many = outside([open('a'), open('b'), live('c')]);
      expect(many.standing, PredictionViewerStanding.outside);
      expect(many.title, 'Você ainda não palpitou');
      expect(many.detail, '2 partidas abertas esperando você');
      expect(
        many.semanticLabel,
        'Você ainda não palpitou. 2 partidas abertas esperando você',
      );
      expect(outside([open('a')]).detail, '1 partida aberta esperando você');
      expect(outside([decided('a')]).detail, 'Nenhuma partida aberta agora');
      expect(outside(null).detail, 'As partidas não carregaram');
    });

    test('mostra o próprio rosto quando o perfil chegou', () {
      expect(viewOf([entryOf('rafa')]).viewer.person?.name, 'Bia Monteiro');
    });

    test('deslogado também está fora', () {
      for (final id in [null, '', '  ']) {
        final view = viewOf([entryOf('')], viewerId: id);
        expect(view.viewer.standing, PredictionViewerStanding.outside);
        expect(view.viewer.person, isNull);
      }
    });

    test('palpite salvo que o ranking ainda não trouxe já conta', () {
      final view = viewOf(
        [entryOf('rafa', score: 3)],
        cards: [decided('m')],
        viewerEntry: entryOf(kViewer, picks: picksOf({'m': 'A'})),
      );

      expect(view.viewer.title, 'Você, 2º de 2');
    });

    test('o ranking vale mais que o palpite avulso, que pode ser antigo', () {
      final view = viewOf(
        [
          entryOf(kViewer, picks: picksOf({'a': 'A', 'b': 'A'})),
        ],
        cards: [open('a'), open('b')],
        viewerEntry: entryOf(kViewer, picks: picksOf({'a': 'A'})),
      );

      expect(view.totalPlayers, 1);
      expect(view.viewer.detail, '2 palpites enviados');
    });
  });

  group('ação', () {
    PredictionRankingAction action({
      required bool plays,
      required List<TournamentMatchCardViewModel> cards,
    }) => viewOf([
      entryOf('rafa', score: 1),
      if (plays) entryOf(kViewer, picks: picksOf({'m': 'A'})),
    ], cards: cards).action;

    test('com partida aberta sem palpite, chama para palpitar', () {
      final many = action(
        plays: true,
        cards: [decided('m'), open('a'), open('b')],
      );
      expect(many.kind, PredictionRankingActionKind.givePicks);
      expect(many.label, 'Dar 2 palpites');
      expect(
        action(plays: true, cards: [open('m'), open('a')]).label,
        'Dar 1 palpite',
      );
      final outside = action(plays: false, cards: [open('a')]);
      expect(outside.kind, PredictionRankingActionKind.givePicks);
      expect(outside.label, 'Dar meus palpites');
    });

    test('sem nada a palpitar, compartilha', () {
      final position = action(plays: true, cards: [decided('m')]);
      expect(position.kind, PredictionRankingActionKind.sharePosition);
      expect(position.label, 'Compartilhar minha posição');

      for (final other in [
        action(plays: false, cards: [decided('m')]),
        action(plays: true, cards: [open('m')]),
      ]) {
        expect(other.kind, PredictionRankingActionKind.shareRanking);
        expect(other.label, 'Compartilhar o ranking');
      }
    });
  });

  group('largada', () {
    List<TournamentPredictionEntry> crowd(int count) => [
      for (var i = 0; i < count; i++)
        entryOf('p$i', picks: fillerPicks(12 - i)),
    ];

    test('doze dentro: oito rostos, o resto no disco', () {
      final lineup = viewOf(crowd(12), cards: [open('m')]).lineup!;

      expect(lineup.headline, 'O pódio está vago');
      expect(
        lineup.body,
        'O primeiro resultado põe gente aqui.\nDá tempo de entrar na disputa.',
      );
      expect(lineup.insideLabel, '12 atletas já estão dentro');
      expect(
        lineup.insideSemanticLabel,
        '12 atletas já estão dentro. Ver a lista',
      );
      expect(lineup.faces, hasLength(8));
      expect(lineup.extraFaces, 4);
      expect(lineup.listTitle, 'Quem já está dentro');
      expect(
        lineup.listNote,
        'Todo mundo com 0 pontos. Os lugares saem no primeiro resultado.',
      );
      expect(lineup.people, hasLength(12));
      expect(lineup.people.first.supportLine, '12 palpites enviados');
      expect(lineup.people.last.supportLine, '1 palpite enviado');
      expect(lineup.people.last.semanticLabel, 'Atleta, 1 palpite enviado');
    });

    test('uma pessoa dentro', () {
      final lineup = viewOf(crowd(1), cards: [open('m')]).lineup!;

      expect(lineup.insideLabel, '1 atleta já está dentro');
      expect(lineup.extraFaces, 0);
    });

    test('ninguém dentro: convida ao primeiro palpite só se der', () {
      final canPick = viewOf(const [], cards: [open('m')]);
      expect(canPick.lineup!.insideLabel, isEmpty);
      expect(canPick.lineup!.insideSemanticLabel, isEmpty);
      expect(canPick.lineup!.people, isEmpty);
      expect(canPick.lineup!.listNote, isEmpty);
      expect(
        canPick.lineup!.body,
        endsWith('O primeiro palpite pode ser o seu.'),
      );

      final over = viewOf(const [], cards: [decided('m')]);
      expect(over.phase, PredictionRankingPhase.lineup);
      expect(over.lineup!.body, 'Ninguém palpitou neste torneio ainda.');
    });

    test('quem já entrou não é convidado a entrar', () {
      final view = viewOf(
        [
          entryOf(kViewer, picks: picksOf({'m': 'A'})),
        ],
        cards: [open('m'), open('n'), open('o')],
      );

      expect(
        view.lineup!.body,
        'O primeiro resultado põe gente aqui.\nSeus palpites já estão valendo.',
      );
      expect(
        view.lineup!.people.single.semanticLabel,
        'Bia Monteiro, você, 1 palpite enviado',
      );
      expect(view.viewer.standing, PredictionViewerStanding.waiting);
      expect(view.viewer.title, 'Você está dentro');
      expect(view.viewer.detail, '2 partidas abertas esperando você');
      expect(view.viewer.rowIndex, isNull);
      expect(view.viewer.points, isNull);
    });

    test('sem partida aberta, o texto não diz que dá tempo', () {
      final view = viewOf(crowd(2), cards: [live('m')]);

      expect(view.lineup!.body, 'O primeiro resultado põe gente aqui.');
    });
  });

  group('nome e iniciais', () {
    test('apelido antes do nome', () {
      final person = predictionPersonOf(
        'u',
        profileOf('u', 'Beatriz Monteiro', nickname: '@Bia Monteiro'),
      );

      expect(person.name, 'Bia Monteiro');
      expect(person.firstName, 'Bia');
      expect(person.initials, 'BM');
    });

    test('sem perfil ou só com e-mail, é "Atleta": a lista é pública', () {
      for (final profile in [
        null,
        profileOf('u', '', email: 'alguem@exemplo.com'),
      ]) {
        final person = predictionPersonOf('u', profile);
        expect(person.name, 'Atleta');
        expect(person.firstName, 'Atleta');
        expect(person.initials, '?');
      }
    });
  });

  test('torneio que não carregou deixa o nome vazio', () {
    final board = buildPredictionRankingBoard(
      entries: const [],
      cards: const [],
    );

    expect(buildPredictionRankingView(board).tournamentName, isEmpty);
    expect(viewOf(const []).tournamentName, 'Copa Areia Dourada');
  });
}
