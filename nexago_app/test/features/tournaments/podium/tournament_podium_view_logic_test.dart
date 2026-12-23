import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/focus/campaign_share_data.dart';
import 'package:nexago_app/features/tournaments/domain/podium/podium_entrants.dart';
import 'package:nexago_app/features/tournaments/domain/podium/podium_words.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import '../kob/kob_fixtures.dart';
import 'podium_view_fixtures.dart';

PodiumCategoryView categoryOf(
  String id, {
  List<TournamentCategoryOffer>? offers,
  List<TournamentMatchCardViewModel>? cards,
  Map<String, String> viewer = const {},
  Map<String, int> counts = enrollment,
  String uid = viewerUid,
}) => screenOf(
  offers: offers,
  cards: cards,
  viewer: viewer,
  counts: counts,
  uid: uid,
).categoryById(id)!;

void main() {
  group('torneio de exemplo, sem atleta logada', () {
    test('mantém as categorias na ordem do torneio', () {
      final screen = screenOf();

      expect(screen.tournamentName, 'Open de Verão Areia Viva');
      expect(
        [for (final c in screen.categories) c.categoryId],
        ['fem', 'masc', 'misto', 'quarteto', 'rainha'],
      );
    });

    test('Feminino: três degraus com nomes, prêmio e títulos no feminino', () {
      final fem = categoryOf('fem');

      expect(fem.stage, PodiumCategoryStage.decided);
      expect([for (final s in fem.steps) s.place], [1, 2, 3]);
      expect(fem.steps[0].nameLines, ['Carol Nunes', 'Dani Farias']);
      expect(
        [for (final s in fem.steps) s.panelTitle],
        ['Campeãs', 'Vice-campeãs', '3º lugar'],
      );
      expect(
        [for (final s in fem.steps) s.panelSubtitle],
        ['1º entre 6 duplas', '2º entre 6 duplas', 'Entre 6 duplas'],
      );
      expect(
        [for (final s in fem.steps) s.prizeLabel],
        [r'R$ 900', r'R$ 450', r'R$ 150'],
      );
      expect(fem.steps[0].semanticLabel, '1º lugar, Carol Nunes e Dani Farias');
      expect(fem.steps[0].profileTeamId, 'carol');
      expect(fem.steps[0].profileLabel, 'Perfil da dupla');
    });

    test('placar da final: vencedora em cima e parciais de cada lado', () {
      final fem = categoryOf('fem');
      final score = fem.finalScore!;

      expect(score.matchId, 'fem-12');
      expect(score.winner.name, 'Carol Nunes e Dani Farias');
      expect(score.winner.total, '2');
      expect(
        [for (final p in score.winner.partials) p.text],
        ['21', '17', '15'],
      );
      expect(
        [for (final p in score.winner.partials) p.won],
        [true, false, true],
      );
      expect(score.loser.total, '1');
      expect(
        [for (final p in score.loser.partials) p.text],
        ['18', '21', '12'],
      );
      expect(
        score.semanticLabel,
        'Placar da final: Carol Nunes e Dani Farias 2, '
        'Bia Rocha e Lu Prado 1.',
      );
      expect(
        [for (final s in fem.steps) s.showsFinalScore],
        [true, true, false],
      );
    });

    test('campanha das campeãs em quatro etapas', () {
      final campaign = categoryOf('fem').steps[0].campaign!;

      expect(campaign.summary, '5 jogos, 5 vitórias');
      expect(
        [for (final s in campaign.stages) '${s.label}|${s.score}|${s.outcome}'],
        [
          'Grupo B|2V 0D|1º do grupo',
          'Quartas|21-14|venceu',
          'Semifinal|21-19|venceu',
          'Final|2 × 1|venceu',
        ],
      );
      expect(
        [for (final s in campaign.stages) s.isDecisive],
        [false, false, false, true],
      );
      expect(
        [for (final s in campaign.stages) s.matchId],
        [null, 'fem-7', 'fem-9', 'fem-12'],
      );
    });

    test('a campanha das outras duas conta o que elas jogaram', () {
      final fem = categoryOf('fem');

      expect(fem.steps[1].campaign!.summary, '5 jogos, 3 vitórias');
      expect(fem.steps[1].campaign!.stages.first.outcome, '2º do grupo');
      expect(fem.steps[1].campaign!.stages.last.score, '1 × 2');
      expect(fem.steps[1].campaign!.stages.last.outcome, 'perdeu');
      expect(fem.steps[2].campaign!.stages.last.label, 'Disputa de 3º');
      expect(fem.steps[2].campaign!.stages.last.outcome, 'venceu');
    });

    test('Masculino: dois degraus sem disputa de 3º', () {
      final masc = categoryOf('masc');

      expect([for (final s in masc.steps) s.place], [1, 2]);
      expect(masc.steps[0].panelTitle, 'Campeões');
      expect(masc.steps[0].prizeLabel, r'R$ 1.800');
      expect(masc.finalScore!.winner.total, '2');
      expect(masc.finalScore!.loser.total, '0');
      expect(masc.railStatus, '4 duplas');
    });

    test('Misto: final por jogar mostra as finalistas', () {
      final misto = categoryOf('misto');

      expect(misto.stage, PodiumCategoryStage.awaitingFinal);
      expect(misto.steps, isEmpty);
      expect(
        [for (final f in misto.finalists) f.nameLines],
        [
          ['Rafa Lima', 'Ju Paes'],
          ['Gabi Torres', 'Enzo Vidal'],
        ],
      );
      expect(misto.pendingTitle, 'Falta jogar a final');
      expect(
        misto.pendingMessage,
        'O pódio sobe aqui quando o resultado sair.',
      );
      expect(misto.railStatus, 'Falta a final');
      expect(misto.finalScore, isNull);
    });

    test('Quarteto: nome da equipe, elenco inteiro e 3º sem prêmio', () {
      final quarteto = categoryOf('quarteto');
      final champion = quarteto.steps[0];

      expect(champion.nameLines, ['Sacadas do Cerrado']);
      expect(champion.panelTitle, 'Campeões');
      expect(champion.panelSubtitle, 'Sacadas do Cerrado');
      expect(
        [for (final a in champion.athletes) a.name],
        ['Rafa Lima', 'Ju Paes', 'Davi Reis', 'Carol Nunes'],
      );
      expect(champion.athletes[0].photoUrl, isNotNull);
      expect(champion.athletes[3].photoUrl, isNull);
      expect(champion.athletes[3].initials, 'CN');
      expect(champion.profileLabel, 'Perfil da equipe');
      expect(quarteto.steps[2].prizeLabel, isNull);
      expect(quarteto.railStatus, '4 equipes');
    });

    test('Rainha da Praia: uma atleta por degrau, sem placar de final', () {
      final rainha = categoryOf('rainha');

      expect(rainha.isIndividual, isTrue);
      expect(
        [for (final s in rainha.steps) s.nameLines],
        [
          ['Nina Costa'],
          ['Tati Melo'],
          ['Lu Prado'],
        ],
      );
      expect(
        [for (final s in rainha.steps) s.panelTitle],
        ['Campeã', 'Vice-campeã', '3º lugar'],
      );
      expect(rainha.steps[0].panelSubtitle, '1º entre 4 atletas');
      expect(rainha.steps[0].prizeLabel, isNull);
      expect(rainha.steps[0].profileTeamId, isNull);
      expect(rainha.steps[0].profileLabel, isNull);
      expect(rainha.finalScore, isNull);
      expect(rainha.steps[0].showsFinalScore, isFalse);
      expect(
        rainha.note,
        'Formato individual: na final, cada finalista joga com um parceiro.',
      );
    });

    test('Rainha da Praia: a campanha resume cada fase', () {
      final rainha = categoryOf('rainha');

      expect(
        [
          for (final s in rainha.steps[0].campaign!.stages)
            '${s.label}|${s.score}|${s.outcome}',
        ],
        ['Classificatória|2V 1D|avançou', 'Final|21-17|venceu'],
      );
      // A Lu jogou a final como parceira: o jogo não definiu o 3º lugar dela.
      final third = rainha.steps[2].campaign!;
      expect(third.stages.last.outcome, 'como parceira');
      expect([for (final s in third.stages) s.isDecisive], [true, false]);
    });

    test('nada fala em "Você" e a ação abre a chave', () {
      for (final category in screenOf(uid: '').categories) {
        expect(category.railStatus, isNot(contains('Você')));
        expect(category.isViewerHighlighted, isFalse);
        expect(category.outsider, isNull);
        expect(category.viewerStory, isNull);
        expect(category.action.kind, PodiumActionKind.openBracket);
        expect(category.action.label, 'Ver a chave da categoria');
        expect(category.initialPlace, 1);
        for (final step in category.steps) {
          expect(step.isViewer, isFalse);
          expect(step.panelTitle, isNot(contains('Você')));
          expect(step.athletes.any((a) => a.isViewer), isFalse);
        }
      }
    });
  });

  group('atleta logada', () {
    test('vice: degrau dela, título, trilho e story', () {
      final fem = categoryOf('fem', viewer: {'fem': 'bia'});
      final step = fem.steps[1];

      expect(step.isViewer, isTrue);
      expect(step.panelTitle, 'Você foi vice-campeã');
      expect([for (final a in step.athletes) a.isViewer], [true, false]);
      expect(fem.initialPlace, 2);
      expect(fem.railStatus, 'Você, 2º lugar');
      expect(fem.isViewerHighlighted, isTrue);
      expect(fem.outsider, isNull);
      expect(fem.action.kind, PodiumActionKind.sharePodium);
      expect(fem.action.label, 'Compartilhar meu pódio');
      final story = fem.viewerStory!;
      expect(story.placement, CampaignPlacement.runnerUp);
      expect(story.campaign.wins, 3);
      expect(story.campaign.losses, 2);
      expect(story.campaign.tournamentName, 'Open de Verão Areia Viva');
      expect([for (final p in story.people) p.firstName], ['Bia', 'Lu']);
    });

    test('campeã e 3º lugar', () {
      final champion = categoryOf('fem', viewer: {'fem': 'carol'});
      final third = categoryOf('fem', viewer: {'fem': 'tati'});

      expect(champion.steps[0].panelTitle, 'Você foi campeã');
      expect(champion.initialPlace, 1);
      expect(third.steps[2].panelTitle, 'Você ficou em 3º');
      expect(third.initialPlace, 3);
      expect(third.railStatus, 'Você, 3º lugar');
    });

    test('masculino concorda; misto não chuta o gênero da pessoa', () {
      final masc = categoryOf('masc', viewer: {'masc': 'leo'});
      final quarteto = categoryOf('quarteto', viewer: {'quarteto': 'sacadas'});

      expect(masc.steps[0].panelTitle, 'Você foi campeão');
      expect(quarteto.steps[0].panelTitle, 'Você ficou em 1º');
    });

    test('4º lugar: perdeu a disputa de 3º e abre no painel dela', () {
      final quarteto = categoryOf('quarteto', viewer: {'quarteto': 'rede'});
      final outsider = quarteto.outsider!;

      expect(outsider.placeLabel, '4º');
      expect(outsider.title, 'Você, com a Rede Furada');
      expect(outsider.subtitle, 'Parou na disputa de 3º lugar');
      expect(outsider.athlete.name, 'Bia Rocha');
      expect(outsider.athlete.isViewer, isTrue);
      expect(outsider.panelTitle, 'Você ficou em 4º');
      expect(outsider.panelSubtitle, 'Rede Furada');
      expect(outsider.campaign!.stages.last.isDecisive, isTrue);
      expect(quarteto.initialPlace, 4);
      expect(quarteto.railStatus, 'Você, 4º lugar');
      expect(quarteto.action.kind, PodiumActionKind.shareCampaign);
      expect(quarteto.action.label, 'Compartilhar minha campanha');
    });

    test('eliminada nas quartas: diz onde parou, sem inventar colocação', () {
      final fem = categoryOf(
        'fem',
        viewer: {'fem': 'rosa'},
        uid: 'uid-Rosa Lins',
      );
      final outsider = fem.outsider!;

      expect(outsider.placeLabel, isNull);
      expect(outsider.title, 'Você e Ana Reis');
      expect(outsider.subtitle, 'Parou nas quartas');
      expect(outsider.panelTitle, 'Sua campanha');
      expect(outsider.campaign, isNotNull);
      expect(fem.initialPlace, 1);
      expect(fem.railStatus, 'Você parou nas quartas');
    });

    test('eliminada no grupo', () {
      final cards = [
        duel('fem', 1, 'group', 'rosa', 'bia', pool: 'A', sets: [(9, 21)]),
        duel('fem', 2, 'Final', 'bia', 'carol', sets: [(21, 9)]),
      ];
      final fem = categoryOf('fem', cards: cards, viewer: {'fem': 'rosa'});

      expect(fem.outsider!.subtitle, 'Parou na fase de grupos');
      expect(fem.outsider!.campaign!.summary, '1 jogo, nenhuma vitória');
    });

    test('disputa de 3º por jogar não vira eliminação', () {
      final cards = [
        duel('fem', 1, 'Semi-Final', 'carol', 'tati', sets: [(21, 12)]),
        duel('fem', 2, 'Third Place', 'tati', 'gabi'),
        duel('fem', 3, 'Final', 'carol', 'bia', sets: [(21, 12)]),
      ];
      final fem = categoryOf('fem', cards: cards, viewer: {'fem': 'tati'});

      expect(fem.outsider!.placeLabel, isNull);
      expect(fem.outsider!.subtitle, 'Falta jogar a disputa de 3º lugar');
    });

    test('inscrita que não jogou não ganha faixa nem destaque', () {
      final fem = categoryOf('fem', viewer: {'fem': 'inscrita'});

      expect(fem.outsider, isNull);
      expect(fem.isViewerHighlighted, isFalse);
      expect(fem.railStatus, '6 duplas');
      expect(fem.action.kind, PodiumActionKind.openBracket);
    });

    test('finalista com a final por jogar', () {
      final misto = categoryOf('misto', viewer: {'misto': 'rafa'});

      expect(misto.railStatus, 'Você está na final');
      expect(misto.finalists[0].isViewer, isTrue);
      expect(misto.isViewerHighlighted, isTrue);
      expect(misto.action.kind, PodiumActionKind.openBracket);
    });

    test('sem o uid, a faixa não põe o rosto de outra pessoa', () {
      final outsider = categoryOf(
        'quarteto',
        viewer: {'quarteto': 'rede'},
        uid: '',
      ).outsider!;

      expect(outsider.athlete.name, 'Você');
      expect(outsider.athlete.photoUrl, isNull);
    });

    test('Rainha da Praia: sem story, a ação abre a chave', () {
      final rainha = categoryOf('rainha', viewer: {'rainha': 's-tati'});

      expect(rainha.steps[1].isViewer, isTrue);
      expect(rainha.steps[1].athletes.single.isViewer, isTrue);
      expect(rainha.steps[1].panelTitle, 'Você foi vice-campeã');
      expect(rainha.viewerStory, isNull);
      expect(rainha.action.kind, PodiumActionKind.openBracket);
    });
  });

  group('categoria de entrada', () {
    test('a da atleta com a melhor colocação', () {
      final screen = screenOf(
        viewer: {'fem': 'rosa', 'quarteto': 'areia', 'rainha': 's-lu'},
      );

      expect(screen.initialCategoryId, 'quarteto');
    });

    test('empate de colocação segue a ordem das categorias', () {
      final screen = screenOf(viewer: {'rainha': 's-tati', 'fem': 'bia'});

      expect(screen.initialCategoryId, 'fem');
    });

    test('pódio vem antes de "parou em"', () {
      final screen = screenOf(viewer: {'fem': 'rosa', 'rainha': 's-lu'});

      expect(screen.initialCategoryId, 'rainha');
    });

    test('sem categoria jogada, a primeira decidida', () {
      final screen = screenOf(offers: [mistoOffer, mascOffer, femOffer]);

      expect(screen.initialCategoryId, 'masc');
    });

    test('sem nada decidido, a primeira; sem categorias, vazio', () {
      expect(
        screenOf(offers: [mistoOffer, femOffer], cards: []).initialCategoryId,
        'misto',
      );
      expect(screenOf(offers: [], cards: []).initialCategoryId, '');
    });
  });

  group('dados imperfeitos', () {
    test('legado: partidas, inscrição e contagem com o nome da categoria', () {
      const name = 'Feminino Iniciante';
      final fem = categoryOf(
        'fem',
        cards: femCards(name),
        viewer: {name: 'bia'},
        counts: {name: 12},
      );

      expect(fem.stage, PodiumCategoryStage.decided);
      expect(fem.railStatus, 'Você, 2º lugar');
      expect(fem.steps[0].panelSubtitle, '1º entre 6 duplas');
      expect(fem.viewerStory!.campaign.wins, 3);
      expect(fem.viewerStory!.placement, CampaignPlacement.runnerUp);
    });

    test('sem contagem de inscritos, a chave basta', () {
      final fem = categoryOf('fem', counts: const {});

      expect(fem.steps[0].panelSubtitle, '1º entre 6 duplas');
      expect(fem.railStatus, '6 duplas');
    });

    test('contagem de uma dupla fica no singular', () {
      expect(PodiumWords(femOffer).entriesLabel(1), '1 dupla');
    });

    test('trio conta em trios; prêmio com centavos aparece com centavos', () {
      final trio = offer('trio', 'Trio', teamSize: 3, prizeValues: [900.5]);
      final view = categoryOf(
        'trio',
        offers: [trio],
        cards: [
          duel('trio', 1, 'Final', 'sacadas', 'areia', sets: [(21, 9)]),
        ],
        counts: {'trio': 6},
      );

      expect(view.railStatus, '2 trios');
      expect(view.steps[0].prizeLabel, r'R$ 900,50');
    });

    test('dupla sem atletas resolvidos não mostra o id', () {
      final fem = categoryOf(
        'fem',
        cards: [
          duel('fem', 1, 'Final', 'x9f2', 'bia', sets: [(21, 9)]),
        ],
      );

      expect(fem.steps[0].nameLines, ['Dupla sem nome']);
      expect(fem.steps[0].athletes, isEmpty);
      expect(fem.steps[0].profileTeamId, isNull);
    });

    test('quarteto sem nome próprio não finge ser uma dupla', () {
      final view = categoryOf(
        'quarteto',
        cards: [
          TournamentMatchCardViewModel(
            match: duel(
              'quarteto',
              1,
              'Final',
              'areia',
              'rede',
              sets: [(21, 9)],
            ).match,
            teamA: TournamentMatchCardTeamViewModel(
              displayName: 'Léo Antunes / Lu Prado',
              players: side('areia').players,
              rosterNames: rosters['areia']!,
              rosterUids: side('areia').rosterUids,
            ),
            teamB: side('rede'),
          ),
        ],
      );

      expect(view.steps[0].nameLines, ['Quarteto de Léo Antunes']);
      expect(view.steps[0].panelSubtitle, '1º entre 2 equipes');
    });

    test('nome longo chega inteiro, um por linha', () {
      const long = 'Maria Eduarda Vasconcelos de Albuquerque';
      final base = duel('fem', 1, 'Final', 'carol', 'bia', sets: [(21, 9)]);
      final fem = categoryOf(
        'fem',
        cards: [
          TournamentMatchCardViewModel(
            match: base.match,
            teamA: TournamentMatchCardTeamViewModel(
              displayName: '$long / Bia Sá',
              players: [player(long), player('Bia Sá')],
            ),
            teamB: base.teamB,
          ),
        ],
      );

      expect(fem.steps[0].nameLines, [long, 'Bia Sá']);
    });

    test('final em set único: o total são os pontos', () {
      final fem = categoryOf(
        'fem',
        cards: [
          duel('fem', 1, 'Final', 'carol', 'bia', sets: [(21, 18)]),
        ],
      );

      expect(fem.finalScore!.winner.total, '21');
      expect(fem.finalScore!.winner.partials, isEmpty);
      expect(fem.finalScore!.loser.total, '18');
    });

    test('final por W.O.: pódio sem placar', () {
      final fem = categoryOf(
        'fem',
        cards: [
          duel(
            'fem',
            1,
            'Final',
            'carol',
            'bia',
            winner: 'carol',
            resultA: 'W.O.',
            resultB: '0',
          ),
        ],
      );

      expect(fem.stage, PodiumCategoryStage.decided);
      expect(fem.finalScore, isNull);
      expect(fem.steps[0].showsFinalScore, isFalse);
      expect(fem.steps[0].campaign!.stages.single.score, 'W.O.');
      expect(fem.steps[0].campaign!.summary, '1 jogo, 1 vitória');
    });

    test('grupo incompleto não crava posição no grupo', () {
      final fem = categoryOf(
        'fem',
        cards: [
          duel('fem', 1, 'group', 'carol', 'rosa', pool: 'A', sets: [(21, 9)]),
          duel('fem', 2, 'group', 'carol', 'tati', pool: 'A'),
          duel('fem', 3, 'Final', 'carol', 'bia', sets: [(21, 9)]),
        ],
      );

      expect(fem.steps[0].campaign!.stages.first.outcome, 'avançou');
    });

    test('mata-mata genérico: a fase sai da distância até a final', () {
      final fem = categoryOf(
        'fem',
        cards: [
          // Seis duplas: duas quartas (com duas folgas), duas semis.
          duel('fem', 1, 'knockout', 'carol', 'k1', sets: [(21, 9)]),
          duel('fem', 2, 'knockout', 'k2', 'k3', sets: [(21, 9)]),
          duel('fem', 3, 'knockout', 'carol', 'k4', sets: [(21, 9)], round: 2),
          duel('fem', 4, 'knockout', 'bia', 'k2', sets: [(21, 9)], round: 2),
          duel('fem', 5, 'Final', 'carol', 'bia', sets: [(21, 9)], round: 3),
        ],
      );

      expect(
        [for (final s in fem.steps[0].campaign!.stages) s.label],
        ['Quartas', 'Semifinal', 'Final'],
      );
    });

    test('campanha longa: grupo e as três últimas fases', () {
      final fem = categoryOf(
        'fem',
        cards: [
          duel('fem', 1, 'group', 'carol', 'rosa', pool: 'A', sets: [(21, 9)]),
          duel('fem', 2, 'Round of 16', 'carol', 'k1', sets: [(21, 9)]),
          duel('fem', 3, 'Quarter-Final', 'carol', 'k2', sets: [(21, 9)]),
          duel('fem', 4, 'Semi-Final', 'carol', 'k3', sets: [(21, 9)]),
          duel('fem', 5, 'Final', 'carol', 'bia', sets: [(21, 9)]),
        ],
      );
      final campaign = fem.steps[0].campaign!;

      expect(
        [for (final s in campaign.stages) s.label],
        ['Grupo A', 'Quartas', 'Semifinal', 'Final'],
      );
      expect(campaign.summary, '5 jogos, 5 vitórias');
    });
  });

  group('sem pódio ainda', () {
    test('sem partidas', () {
      final fem = categoryOf('fem', cards: const []);

      expect(fem.stage, PodiumCategoryStage.open);
      expect(fem.pendingTitle, 'O pódio ainda não saiu');
      expect(
        fem.pendingMessage,
        'A chave desta categoria ainda não tem jogos.',
      );
    });

    test('final sem as duas finalistas', () {
      final fem = categoryOf(
        'fem',
        cards: [
          duel('fem', 1, 'Semi-Final', 'carol', 'tati', sets: [(21, 9)]),
          duel('fem', 2, 'Final', 'carol', ''),
        ],
      );

      expect(fem.stage, PodiumCategoryStage.open);
      expect(fem.finalists, isEmpty);
      expect(fem.pendingMessage, 'Falta definir quem joga a final.');
      expect(fem.railStatus, 'Falta a final');
    });

    test('final em andamento não diz que falta jogar', () {
      final misto = categoryOf(
        'misto',
        cards: [
          duel(
            'misto',
            1,
            'Final',
            'rafa',
            'enzo',
            status: TournamentMatchStatus.inProgress,
          ),
        ],
      );

      expect(misto.stage, PodiumCategoryStage.awaitingFinal);
      expect(misto.pendingTitle, 'A final está em quadra');
      expect(misto.railStatus, 'Final em quadra');
    });

    test('Rainha da Praia: as finalistas são duas atletas', () {
      final rainha = categoryOf(
        'rainha',
        cards: [
          kobCard(
            kobMatch(
              id: 'rf',
              categoryId: 'rainha',
              isFinal: true,
              sideA: ['s-nina', 's-lu'],
              sideB: ['s-tati', 's-gabi'],
              finalistA: 's-nina',
              finalistB: 's-tati',
            ),
            soloNames,
          ),
        ],
      );

      expect(rainha.stage, PodiumCategoryStage.awaitingFinal);
      expect(
        [for (final f in rainha.finalists) f.nameLines],
        [
          ['Nina Costa'],
          ['Tati Melo'],
        ],
      );
      expect(rainha.finalists[0].profileTeamId, isNull);
    });
  });

  group('título do painel com a final por jogar', () {
    String titleFor(TournamentCategoryOffer category) => categoryOf(
      category.id,
      offers: [category],
      cards: [duel(category.id, 1, 'Final', 'rafa', 'enzo')],
    ).pendingPanelTitle;

    test('fala na unidade da categoria', () {
      expect(titleFor(mistoOffer), 'Duas duplas na final');
      expect(titleFor(offer('t', 'Trio', teamSize: 3)), 'Dois trios na final');
      expect(titleFor(quartetoOffer), 'Duas equipes na final');
      expect(
        titleFor(offer('i', 'Individual', gender: 'female', teamSize: 1)),
        'Duas atletas na final',
      );
      expect(
        titleFor(offer('i', 'Individual', gender: 'male', teamSize: 1)),
        'Dois atletas na final',
      );
    });

    test('vazio sem finalistas para listar', () {
      expect(categoryOf('fem').pendingPanelTitle, '');
      expect(categoryOf('fem', cards: const []).pendingPanelTitle, '');
    });
  });

  group('King of the Court', () {
    TournamentMatchCardViewModel round(
      int number,
      String type,
      List<String> standing,
    ) => TournamentMatchCardViewModel(
      match: TournamentMatch(
        id: 'koc-$number',
        tournamentId: 't1',
        categoryId: 'fem',
        round: 1,
        matchType: type,
        poolId: '',
        teamAId: '',
        teamBId: '',
        status: TournamentMatchStatus.completed,
        resultA: '',
        resultB: '',
        isGroupMatch: false,
        matchNumber: number,
        winnerId: standing.first,
        kocTeamIds: standing,
        kocStandingTeamIds: standing,
      ),
      teamA: side(''),
      teamB: side(''),
    );

    final cards = [
      round(1, 'koc_round', ['bia', 'carol', 'gabi']),
      round(2, 'koc_final', ['carol', 'bia', 'tati', 'rosa']),
    ];

    test('pódio sai da tabela da rodada final, sem placar', () {
      final fem = categoryOf('fem', cards: cards);

      expect([for (final s in fem.steps) s.teamId], ['carol', 'bia', 'tati']);
      expect(fem.finalScore, isNull);
      expect(
        fem.note,
        'King of the Court: o pódio sai da tabela da rodada final.',
      );
      expect(fem.steps[0].campaign!.summary, '2 rodadas');
      expect(
        [
          for (final s in fem.steps[0].campaign!.stages)
            '${s.label}|${s.score}|${s.outcome}',
        ],
        ['Classificatória|2º|de 3 duplas', 'Final|1º|de 4 duplas'],
      );
    });

    test('quem jogou a rodada final e não subiu', () {
      final fem = categoryOf('fem', cards: cards, viewer: {'fem': 'rosa'});

      expect(fem.outsider!.placeLabel, isNull);
      expect(fem.outsider!.subtitle, 'Parou na rodada final');
      expect(fem.action.kind, PodiumActionKind.openBracket);
    });
  });

  test('o destaque votado só aparece em categoria decidida', () {
    const award = PodiumAwardView(athleteName: 'Dani Farias', caption: 'x');
    final screen = screenOf(awards: {'fem': award, 'misto': award});

    expect(screen.categoryById('fem')!.award, award);
    expect(screen.categoryById('misto')!.award, isNull);
  });

  group('quantas disputaram', () {
    test('com partidas, conta as equipes da chave, e não as inscrições', () {
      expect(categoryOf('fem').railStatus, '6 duplas');
      expect(categoryOf('fem').steps[0].panelSubtitle, '1º entre 6 duplas');
      expect(categoryOf('rainha').railStatus, '4 atletas');
    });

    test('sem partidas, vale a contagem de inscrições', () {
      final view = categoryOf('fem', cards: const []);

      expect(view.railStatus, 'Sem pódio ainda');
      expect(entrantsOf(const []), isEmpty);
    });

    test('vaga vazia não conta; quem folga no Rei/Rainha conta', () {
      expect(
        entrantsOf([
          duel('fem', 1, 'Semi-Final', 'carol', '').match,
          duel('fem', 2, 'Final', '', ' ').match,
        ]),
        {'carol'},
      );
      expect(
        entrantsOf([
          kobMatch(
            id: 'k1',
            sideA: ['a', 'b'],
            sideB: ['c', 'd'],
            sitsOut: ['e'],
          ),
          kobVacancy(id: 'k2', descriptionA: '1º', descriptionB: '2º'),
        ]),
        {'a', 'b', 'c', 'd', 'e'},
      );
    });
  });

  test('story enxerga grupo gravado pelo nome e mata-mata pelo id', () {
    const name = 'Feminino Iniciante';
    final byName = femCards(name);
    final byId = femCards();
    final mixed = [
      for (final (i, card) in byId.indexed)
        card.match.isPoolMatch ? byName[i] : card,
    ];

    CampaignShareData shareOf(List<TournamentMatchCardViewModel> cards) =>
        categoryOf(
          'fem',
          cards: cards,
          viewer: {'fem': 'carol'},
        ).viewerStory!.campaign;
    List<String> rowsOf(CampaignShareData data) => [
      for (final row in data.rows)
        if (row is CampaignMatchRow)
          '${row.phaseLabel}|${row.opponentName}|${row.setScore}|'
              '${row.partials.join(',')}',
    ];

    final share = shareOf(mixed);
    expect(share.placement, CampaignPlacement.champion);
    expect((share.wins, share.losses), (5, 0));
    expect(rowsOf(share), hasLength(5));
    expect(rowsOf(share), rowsOf(shareOf(byId)));
  });

  test('final cancelada: o trilho não diz que ela falta', () {
    final fem = categoryOf(
      'fem',
      cards: [
        duel('fem', 1, 'Semi-Final', 'carol', 'tati', sets: [(21, 9)]),
        duel(
          'fem',
          2,
          'Final',
          'carol',
          'bia',
          status: TournamentMatchStatus.canceled,
        ),
      ],
      viewer: {'fem': 'carol'},
    );

    expect(fem.pendingMessage, 'A final foi cancelada.');
    expect(fem.railStatus, 'Sem pódio');
  });

  group('homônimas na mesma equipe', () {
    const ana = 'Ana Silva';
    TournamentMatchCardPlayerViewModel anaWith(String photo) =>
        TournamentMatchCardPlayerViewModel(
          initials: 'AS',
          avatarColor: player(ana).avatarColor,
          avatarUrl: photo,
          name: ana,
        );

    PodiumCategoryView viewOf({
      required String uid,
      required List<String> names,
      required List<TournamentMatchCardPlayerViewModel> players,
      String categoryId = 'fem',
    }) {
      final base = duel(categoryId, 1, 'Final', 'xx', 'bia', sets: [(21, 9)]);
      return categoryOf(
        categoryId,
        cards: [
          TournamentMatchCardViewModel(
            match: base.match,
            teamA: TournamentMatchCardTeamViewModel(
              displayName: '$ana / $ana',
              players: players,
              rosterSize: names.length,
              rosterNames: names,
              rosterUids: [for (final (i, _) in names.indexed) 'ana-$i'],
            ),
            teamB: base.teamB,
          ),
        ],
        viewer: {categoryId: 'xx'},
        uid: uid,
      );
    }

    test('dupla: só a logada é "Você" e cada uma tem a própria foto', () {
      final athletes = viewOf(
        uid: 'ana-1',
        names: const [ana, ana],
        players: [anaWith('foto-0'), anaWith('foto-1')],
      ).steps[0].athletes;

      expect([for (final a in athletes) a.isViewer], [false, true]);
      expect([for (final a in athletes) a.photoUrl], ['foto-0', 'foto-1']);
    });

    test('quarteto: a homônima sem foto carregada não herda a da outra', () {
      final athletes = viewOf(
        uid: 'ana-3',
        categoryId: 'quarteto',
        names: const [ana, 'Bia Sá', 'Cris Luz', ana],
        players: [anaWith('foto-0'), player('Bia Sá')],
      ).steps[0].athletes;

      expect(
        [for (final a in athletes) a.isViewer],
        [false, false, false, true],
      );
      expect(athletes.first.photoUrl, 'foto-0');
      expect(athletes.last.photoUrl, isNull);
    });
  });

  group('avançou do grupo, com a posição desconhecida', () {
    String groupOutcome(List<TournamentMatchCardViewModel> knockout) =>
        categoryOf(
          'fem',
          cards: [
            duel('fem', 1, 'group', 'rosa', 'gabi', pool: 'A', sets: [(21, 9)]),
            duel('fem', 2, 'group', 'rosa', 'tati', pool: 'A'),
            ...knockout,
            duel('fem', 9, 'Final', 'carol', 'bia', sets: [(21, 9)]),
          ],
          viewer: {'fem': 'rosa'},
        ).outsider!.campaign!.stages.first.outcome;

    test('mata-mata cancelado ou por jogar ainda é ter avançado', () {
      expect(
        groupOutcome([
          duel(
            'fem',
            3,
            'Semi-Final',
            'rosa',
            'bia',
            status: TournamentMatchStatus.canceled,
          ),
        ]),
        'avançou',
      );
      expect(
        groupOutcome([duel('fem', 3, 'Semi-Final', 'rosa', 'bia')]),
        'avançou',
      );
    });

    test('sem escalação fora do grupo, não avançou', () {
      expect(groupOutcome(const []), 'não avançou');
    });

    test('Rainha da Praia: escalada na fase seguinte cancelada', () {
      const nina = 's-nina', tati = 's-tati', lu = 's-lu', gabi = 's-gabi';
      final matches = [
        kobMatch(
          id: 'r1',
          categoryId: 'rainha',
          sideA: [nina, tati],
          sideB: [lu, gabi],
          winner: 'A',
          score: (21, 10),
        ),
        kobMatch(
          id: 'r2',
          categoryId: 'rainha',
          stage: 2,
          groupId: '2',
          matchNumber: 2,
          sideA: [nina, lu],
          sideB: [tati, 's-outra'],
          status: TournamentMatchStatus.canceled,
        ),
        kobMatch(
          id: 'rf',
          categoryId: 'rainha',
          matchNumber: 4,
          isFinal: true,
          sideA: [nina, lu],
          sideB: [tati, gabi],
          finalistA: nina,
          finalistB: tati,
          winner: 'A',
          score: (21, 17),
        ),
      ];
      String outcomeOf(String teamId) {
        final view = categoryOf(
          'rainha',
          cards: [for (final m in matches) kobCard(m, soloNames)],
          viewer: {'rainha': teamId},
        );
        return (view.outsider?.campaign ??
                view.steps.firstWhere((s) => s.isViewer).campaign)!
            .stages
            .first
            .outcome;
      }

      expect(outcomeOf(lu), 'avançou');
      // Jogou a final só como parceira: não avançou por mérito.
      expect(outcomeOf(gabi), 'não avançou');
    });
  });

  test('trilho nunca sai só com espaços', () {
    for (final cards in [exampleCards(), <TournamentMatchCardViewModel>[]]) {
      for (final viewer in [
        const <String, String>{},
        const {'fem': 'rosa', 'quarteto': 'rede', 'misto': 'rafa'},
      ]) {
        final screen = screenOf(cards: cards, viewer: viewer, counts: const {});
        for (final category in screen.categories) {
          expect(category.railStatus, category.railStatus.trim());
        }
      }
    }
    // Sem quem contar, sai vazio de verdade.
    expect(PodiumWords(femOffer).entriesLabel(0), '');
  });
}
