import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_logic.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_live_score.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import 'domain_fixtures.dart';

const _live = TournamentMatchStatus.inProgress;
const _completed = TournamentMatchStatus.completed;
const _canceled = TournamentMatchStatus.canceled;

/// O que o protótipo não tinha e o torneio de verdade tem.
void main() {
  test('sem partidas não há tela', () {
    expect(
      buildCategoryScoreboardView(
        cards: const [],
        athleteTeamIds: visitor,
        followedMatchIds: const {},
        winProbabilityA: const {},
        now: saturdayNow,
      ),
      isNull,
    );
  });

  group('sem horário', () {
    final view = viewOf([
      card(1, a: 'nina', b: 'sol', pool: 'A', time: at(sunday, '09:00')),
      card(2, a: 'bia', b: 'duda', pool: 'A', court: ''),
      card(3, a: 'tati', b: 're', pool: 'B'),
      card(4, slotA: 'Vencedor Jogo #1', slotB: 'Vencedor Jogo #2'),
    ]);

    test('vai para seções próprias, depois das datadas', () {
      expect(view.outline, [
        'A seguir | horário previsto, domingo, 14/03 | 1 | j1',
        'A seguir | sem horário definido | 2 | j2 j3',
        'A definir |  | 1 | j4',
      ]);
      expect(view.sections[1].id, 'scheduled:none');
    });

    test('a linha mostra traços e a quadra a definir', () {
      expect(view.row('j2').timeLabel, '--:--');
      expect(view.row('j2').placeLabel, 'a definir');
      expect(view.row('j2').semanticsLabel, endsWith('horário a definir'));
    });

    test('no palco diz "Horário a definir" e não puxa os outros sem hora', () {
      final mine = viewOf([
        card(2, a: 'bia', b: 'duda', pool: 'A', court: ''),
        card(3, a: 'tati', b: 're', pool: 'B'),
      ], teams: biaTeams);

      final page = mine.stagePages.single;
      expect(page.clockTime, '--:--');
      expect(page.clockCaption, 'Horário a definir');
      expect(page.courtLabel, 'Quadra a definir');
      expect(page.shortLabel, 'jogo 2');
      expect(mine.strip.single.caption, 'Seu primeiro jogo, horário a definir');
    });

    test('no bloco laranja a legenda é "a definir"', () {
      final next = viewOf([
        card(1, a: 'nina', b: 'sol', pool: 'A', status: _live),
        card(2, a: 'bia', b: 'duda', pool: 'A', court: ''),
      ], teams: biaTeams).myNext;

      expect((next?.timeLabel, next?.timeCaption), ('--:--', 'a definir'));
      expect(next?.placeLabel, 'Quadra a definir, jogo 2');
      expect(next?.footLeading, 'Grupo A');
      expect(next?.footTrailing, isEmpty);
    });
  });

  group('cancelada', () {
    final cards = [
      ...saturdayCards(),
      card(
        17,
        a: 'bia',
        b: 'malu',
        pool: 'A',
        status: _canceled,
        time: at(saturday, '08:00'),
      ),
    ];
    final view = viewOf(cards, teams: biaTeams);

    test('fica fora do palco, da régua e das contagens', () {
      expect(view.pageIds, ['j9', 'j10']);
      expect(view.head.ticks, hasLength(16));
      expect(view.head.title, '8 de 16 jogos encerrados');
      expect(view.myNext?.matchId, 'j11');
    });

    test('aparece na última seção, sem placar, e abre o detalhe', () {
      expect(view.outline.last, 'Cancelados |  | 1 | j17');
      final row = view.row('j17');
      expect(row.state, ScoreboardMatchState.canceled);
      expect(row.opensDetail, isTrue);
      expect(row.sideA.cells, isEmpty);
      expect(row.timeLabel, isEmpty);
      expect(row.semanticsLabel, endsWith('cancelado'));
    });

    test('respeita o filtro', () {
      expect(
        viewOf(cards, filter: 'phase:Final').outline.join(),
        isNot(contains('Cancelados')),
      );
    });

    test('categoria inteira cancelada ainda tem palco', () {
      final all = viewOf([cards.last]);

      expect(all.stagePages.single.statusLabel, 'Cancelado');
      expect(all.stagePages.single.follow, isNull);
      expect(all.head.title, '1 jogo cancelado');
      expect(all.head.ticks, isEmpty);
      expect(all.strip.single.caption, 'Jogo cancelado');
    });
  });

  group('partida fixada no palco', () {
    test('entra por último e não mexe no resto da folha', () {
      final view = saturdayView(pinned: 'j12');

      expect(view.pageIds, ['j9', 'j10', 'j12']);
      expect(view.stagePages.map((p) => p.isPinned), [false, false, true]);
      expect(view.outline, saturdayView().outline);
    });

    test('a fixada do próprio atleta mantém o bloco laranja', () {
      final view = saturdayView(pinned: 'j11');

      expect(view.page('j11').statusLabel, 'Seu próximo jogo');
      expect((view.page('j11').chance?.percentA), 58);
      expect(view.myNext?.matchId, 'j11');
      expect(view.peek, ScoreboardPeek.myNext);
    });

    test('a que já está em quadra ou não existe é ignorada', () {
      expect(saturdayView(pinned: 'j9').pageIds, ['j9', 'j10']);
      expect(saturdayView(pinned: 'nada').pageIds, ['j9', 'j10']);
    });

    test('outro jogo do atleta diz "Seu jogo", não "próximo"', () {
      final view = viewOf(
        openingCards(),
        teams: biaTeams,
        now: openingNow,
        pinned: 'j5',
      );

      expect(view.page('j5').statusLabel, 'Seu jogo');
      expect(view.page('j5').statusTone, ScoreboardStatusTone.mine);
    });

    test('a definir em outro dia escreve o dia por extenso', () {
      final page = saturdayView(pinned: 'j16').page('j16');

      expect(page.statusLabel, 'A definir');
      expect(page.clockCaption, 'Previsto para domingo, 14/03');
      expect(page.phaseLabel, 'Final, melhor de 3');
      expect(page.isGold, isFalse);
      expect((page.follow, page.chance), (null, null));
      expect(
        page.semanticsLabel,
        endsWith('previsto para domingo, 14/03, 11:00'),
      );
    });
  });

  group('filtros', () {
    List<String> ids(CategoryScoreboardView v) => [
      for (final s in v.sections) ...s.rows.map((r) => r.matchId),
    ];

    test('meus jogos traz a campanha e só os dela', () {
      final view = saturdayView(filter: ScoreboardFilterIds.mine);

      expect(view.head.title, 'Meus jogos');
      expect(view.head.subtitle, '1 vitória, 1 derrota');
      expect(ids(view), ['j5', 'j1']);
      expect(view.myNext?.matchId, 'j11');
      expect(view.filterButtonLabel, 'Meus jogos');
      expect(
        view.head.ticks.where((t) => t != ScoreboardTick.filteredOut),
        hasLength(3),
      );
    });

    test('meus jogos sem nenhum encerrado conta os jogos', () {
      expect(openingView(filter: 'mine').head.subtitle, '3 jogos');
    });

    test('meu grupo e grupos abrem com o que está em quadra', () {
      final mine = saturdayView(filter: ScoreboardFilterIds.myGroup);
      expect(mine.outline, [
        'Em quadra agora |  | 1 | j9',
        'Encerrados | mais recente primeiro | 4 | j6 j5 j2 j1',
      ]);
      expect(mine.head.subtitle, '6 jogos');

      final groups = saturdayView(filter: ScoreboardFilterIds.groups);
      expect(groups.outline.first, 'Em quadra agora |  | 2 | j9 j10');
      expect(groups.head.subtitle, '12 jogos');
    });

    test('fase do mata-mata esconde o bloco laranja', () {
      final view = saturdayView(filter: 'phase:Semifinais');

      expect(ids(view), ['j13', 'j14']);
      expect(view.head.subtitle, '2 jogos');
      expect(view.myNext, isNull);
      expect(view.peek, ScoreboardPeek.myNext);
    });

    test('a linha ao vivo tem a célula do set em curso e vai ao palco', () {
      final row = saturdayView(filter: 'groups').row('j9');

      expect(
        (row.placeLabel, row.placeTone),
        ('Ao vivo', ScoreboardRowTone.live),
      );
      expect(row.sideA.cells.single.text, '14');
      expect(row.sideA.cells.single.tone, ScoreboardCellTone.live);
      expect(row.opensDetail, isFalse);
      expect(row.follow, isNull);
    });

    test('filtro desconhecido vale "Tudo"', () {
      final view = saturdayView(filter: 'phase:Quartas de final');

      expect(view.selectedFilter.id, ScoreboardFilterIds.all);
      expect(view.outline, saturdayView().outline);
    });

    test('uma fase só, sem grupos, não vira filtro', () {
      expect(viewOf([liveFinal()]).filters.map((f) => f.id), ['all']);
    });

    test('mata-mata genérico usa o rótulo dos chips', () {
      final view = viewOf([
        card(1, a: 'bia', b: 'sol', type: 'knockout'),
        card(2, a: 'nina', b: 're', type: 'knockout'),
        card(3),
      ]);

      expect(view.filters.map((f) => f.label), ['Tudo', 'Semifinais', 'Final']);
      expect(view.row('j1').timeCaption, 'Semifinais');
    });
  });

  group('melhor de 3', () {
    test('ao vivo no 1º set mostra o que vem depois na quadra', () {
      final page = viewOf([
        card(
          1,
          a: 'sol',
          b: 'bia',
          type: 'Semi-Final',
          status: _live,
          time: at(saturday, '14:00'),
          sets: const [(5, 3)],
        ),
        card(2, a: 'nina', b: 're', time: at(saturday, '16:00')),
      ]).stagePages.single;

      expect(page.phaseLabel, 'Semifinais, 1º set');
      expect(page.infoLine, 'Depois, nesta quadra: jogo 2');
      expect(page.statusLabel, 'Ao vivo');
      expect(page.sideA.setsLabel, '0 sets');
    });

    test('ao vivo no 3º set lista as duas parciais', () {
      final page = viewOf([
        card(
          1,
          a: 'sol',
          b: 'bia',
          status: _live,
          sets: const [(21, 19), (18, 21), (3, 2)],
        ),
      ]).stagePages.single;

      expect(page.infoLine, 'Sets 1 a 1, parciais 21 a 19 e 18 a 21');
      expect(page.phaseLabel, 'Final, 3º set');
    });

    test('decidida e ainda aberta na mesa não inventa um 3º set', () {
      final page = viewOf([
        card(
          1,
          a: 'sol',
          b: 'bia',
          status: _live,
          sets: const [(21, 19), (21, 18)],
        ),
      ]).stagePages.single;

      expect(page.phaseLabel, 'Final, 2º set');
      expect((page.sideA.score, page.sideB.score), ('2', '0'));
    });

    test('ao vivo só com o placar agregado mostra pontos e sets', () {
      final page = viewOf([
        card(
          1,
          a: 'sol',
          b: 'bia',
          status: _live,
          liveScore: const MatchLiveScore(
            setsA: 1,
            setsB: 0,
            currentGamesA: 7,
            currentGamesB: 9,
          ),
        ),
      ]).stagePages.single;

      expect((page.sideA.score, page.sideB.score), ('7', '9'));
      expect(page.sideA.setsLabel, '1 set');
      expect(page.infoLine, 'Sets 1 a 0');
      expect(page.phaseLabel, 'Final, 2º set');
    });

    test('final encerrada: sets no placar, perdedor apagado, em ouro', () {
      final view = viewOf([
        done(16, at(sunday, '11:00'), 'sol', 'bia', const [(21, 19), (21, 18)]),
      ], now: decisionNow);
      final page = view.stagePages.single;

      expect((page.sideA.score, page.sideB.score), ('2', '0'));
      expect((page.sideA.isDimmed, page.sideB.isDimmed), (false, true));
      expect(page.isGold, isTrue);
      expect(page.infoLine, 'Sets 21 a 19, 21 a 18');
      expect(page.phaseLabel, 'Final, melhor de 3');
      expect(page.follow, isNull);
      expect(view.head.title, '1 de 1 jogo encerrado');
      expect(view.stageSemanticsLabel, 'Último jogo');
      expect(view.strip.single.caption, 'Último jogo, encerrado');
      expect(view.strip.single.lines.last.label, 'Quadra 1, jogo 16, 2 a 0');
      expect(view.strip.single.tone, ScoreboardStripTone.gold);
    });
  });

  test('categoria toda encerrada põe o último jogo no palco', () {
    final view = viewOf(
      [...decisionCards().take(15)],
      teams: biaTeams,
      now: decisionNow,
    );

    expect(view.pageIds, ['j15']);
    expect(view.stagePages.single.statusLabel, 'Encerrado');
    expect(view.head.title, '15 de 15 jogos encerrados');
    expect(view.head.subtitle, isEmpty);
    expect(view.myNext, isNull);
  });

  test('final ainda por jogar não é anunciada como em quadra', () {
    final cards = [
      ...decisionCards().take(15),
      card(16, a: 'sol', b: 'bia', time: at(sunday, '11:00')),
    ];

    expect(
      viewOf(cards, now: decisionNow).head.title,
      '15 de 16 jogos encerrados',
    );
  });

  test('set único encerrado mostra a parcial no placar', () {
    final page = saturdayView(pinned: 'j2').page('j2');

    expect((page.sideA.score, page.sideB.score), ('17', '21'));
    expect(page.sideA.isDimmed, isTrue);
    expect(page.infoLine, isEmpty);
  });

  test('W.O. não inventa placar e diz como foi', () {
    final view = viewOf([
      card(
        1,
        a: 'bia',
        b: 'sol',
        pool: 'A',
        status: _completed,
        winner: 'sol',
        resultA: '0',
        resultB: 'W.O.',
      ),
    ]);
    final page = view.stagePages.single;

    expect((page.sideA.score, page.sideB.score), ('–', '–'));
    expect(page.infoLine, 'Vitória por W.O.');
    expect(page.sideA.isDimmed, isTrue);
    expect(view.row('j1').sideB.cells, isEmpty);
    expect(
      page.semanticsLabel,
      endsWith('encerrado, venceu Sol e Vivi por W.O.'),
    );
    expect(view.outline, ['Encerrados | mais recente primeiro | 1 | j1']);
  });

  test('lado a definir: o próximo da Bia pode ser contra uma vaga', () {
    final view = viewOf([
      card(1, a: 'nina', b: 'sol', pool: 'A', status: _live, time: saturdayNow),
      card(2, a: 'bia', slotB: 'Vencedor Jogo #1', time: at(sunday, '11:00')),
      card(3, type: 'Third Place', time: at(sunday, '12:00')),
    ], teams: biaTeams);

    expect(view.myNext?.rivalLabel, 'contra Vencedor Jogo #1');
    expect(view.myNext?.timeCaption, 'previsto, dom.');
    expect(view.myNext?.follow, isNull);
    expect(view.outline, ['A definir | domingo, 14/03 | 2 | j3']);
    expect(view.head.ticks[1], ScoreboardTick.mineNext);
  });

  test('chamada para a quadra ganha estado próprio, laranja só se é dele', () {
    final cards = [
      card(
        1,
        a: 'bia',
        b: 'sol',
        pool: 'A',
        time: at(saturday, '16:00'),
        queueStatus: 'on_court',
      ),
    ];
    final mine = viewOf(cards, teams: biaTeams);

    expect(mine.stagePages.single.statusLabel, 'Chamado para a quadra');
    expect(mine.stagePages.single.statusTone, ScoreboardStatusTone.mine);
    expect(
      mine.strip.single.caption,
      'Seu primeiro jogo, chamado para a quadra',
    );
    expect(
      viewOf(cards).stagePages.single.statusTone,
      ScoreboardStatusTone.quiet,
    );
  });

  test('jogando agora, o que vem depois é o próximo, não o primeiro', () {
    final view = viewOf(
      [
        card(1, a: 'bia', b: 'sol', pool: 'A', status: _live),
        card(2, a: 'bia', b: 'duda', pool: 'A', time: at(saturday, '16:00')),
      ],
      teams: biaTeams,
      pinned: 'j2',
    );

    expect(view.page('j2').statusLabel, 'Seu próximo jogo');
  });

  test('a chance do bloco laranja é a do lado do atleta', () {
    final view = viewOf(
      [
        card(1, a: 'nina', b: 'sol', pool: 'A', status: _live),
        card(2, a: 'duda', b: 'bia', pool: 'A', time: at(saturday, '16:00')),
      ],
      teams: biaTeams,
      chances: const {'j1': 0.9, 'j2': 0.424},
    );

    expect(view.myNext?.footTrailing, 'Chance de vitória 58%');
    expect(view.page('j1').chance, isNull);
  });

  group('partida sem número', () {
    final cards = [
      card(
        0,
        id: 'viva',
        a: 'nina',
        b: 'sol',
        pool: 'A',
        status: _live,
        time: at(saturday, '15:00'),
        sets: const [(4, 2)],
      ),
      card(
        0,
        id: 'minha',
        a: 'bia',
        b: 'duda',
        pool: 'A',
        time: at(saturday, '16:00'),
      ),
      card(
        0,
        id: 'outra',
        a: 'tati',
        b: 're',
        pool: 'B',
        court: '',
        time: at(saturday, '17:00'),
      ),
    ];
    final view = viewOf(cards, teams: biaTeams, pinned: 'outra');

    test('rótulos vazios e frases que continuam fazendo sentido', () {
      final page = view.page('viva');
      expect(page.gameLabel, isEmpty);
      expect(page.shortLabel, 'jogo da Quadra 1');
      expect(page.infoLine, 'Depois, nesta quadra: jogo das 16:00, o seu');
      expect(page.semanticsLabel, startsWith('Grupo A, Quadra 1, Nina'));
      expect(
        page.follow?.semanticsLabel,
        'Seguir este jogo, o placar vai para a tela bloqueada',
      );
      expect(view.page('outra').shortLabel, 'outro jogo');
      expect(view.myNext?.placeLabel, 'Quadra 1');
      expect(view.myNext?.footLeading, 'Lá agora: 4 a 2');
      expect(view.strip.single.caption, 'Quadra 1');
      expect(
        view.strip.single.semanticsLabel,
        startsWith('Voltar ao palco neste jogo. '),
      );
    });

    test('a linha não tem número', () {
      expect(view.row('outra').numberLabel, isEmpty);
      expect(
        view.row('outra').semanticsLabel,
        startsWith('Pôr no palco este jogo. '),
      );
      final closed = viewOf([
        done(0, at(saturday, '09:00'), 'bia', 'sol', const [(21, 9)]),
      ]);
      expect(
        closed.sections.single.rows.single.semanticsLabel,
        startsWith('Abrir a partida. '),
      );
    });
  });

  group('o dia é o de São Paulo', () {
    // 22:30 de sábado em São Paulo já é domingo em UTC.
    final lateGame = card(
      1,
      a: 'bia',
      b: 'sol',
      pool: 'A',
      time: DateTime.utc(2027, 3, 14, 1, 30),
    );

    test('jogo da noite continua sendo de hoje', () {
      final view = viewOf([lateGame], now: DateTime.utc(2027, 3, 14, 0, 10));

      expect(view.stagePages.single.clockTime, '22:30');
      expect(view.stagePages.single.clockCaption, 'Previsto para hoje');
      expect(view.sections.single.id, 'scheduled:2027-03-13');
    });

    test('visto no domingo, o encerrado diz "no sábado"', () {
      final view = viewOf([
        done(2, at(saturday, '22:30'), 'bia', 'sol', const [(21, 9)]),
        done(3, at(sunday, '09:00'), 'nina', 're', const [(21, 9)]),
        done(4, at(monday, '09:00'), 'tati', 're', const [(21, 9)]),
      ], now: decisionNow);

      expect(view.sections.map((s) => s.title), [
        'Encerrados na segunda',
        'Encerrados hoje',
        'Encerrados no sábado',
      ]);
    });
  });

  test('encerrados vão pela hora em que acabaram, não pela prevista', () {
    final view = viewOf([
      card(
        1,
        a: 'bia',
        b: 'sol',
        pool: 'A',
        status: _completed,
        time: at(saturday, '09:00'),
        endedAt: at(saturday, '14:00'),
        sets: const [(21, 9)],
      ),
      done(2, at(saturday, '11:00'), 'nina', 're', const [(21, 9)], pool: 'A'),
      card(3, a: 'tati', b: 're', pool: 'B', status: _completed),
    ]);

    expect(view.sections.map((s) => (s.title, s.subtitle)), [
      ('Encerrados hoje', '13/03'),
      ('Encerrados', 'sem data'),
    ]);
    expect(view.sections.first.rows.map((r) => r.matchId), ['j1', 'j2']);
  });

  group('nome na linha apertada', () {
    String nameOf(List<String> roster, {String? displayName}) {
      final team = TournamentMatchCardTeamViewModel(
        displayName: displayName ?? roster.take(2).join(' / '),
        players: const [],
        rosterNames: roster,
      );
      return viewOf([
        card(1, a: 'x', b: 'sol', pool: 'A', teamA: team),
      ]).row('j1').sideA.name;
    }

    test('abrevia o segundo nome, pulando a partícula', () {
      expect(nameOf(['Maria Eduarda', 'Ana da Silva']), 'Maria E. / Ana S.');
      expect(nameOf(['Bia Rocha', 'Lu Prado']), 'Bia Rocha / Lu Prado');
    });

    test('inicial que é emoji sai inteira', () {
      expect(nameOf(['Maria 🏐Eduarda', 'Ana Carolina']), 'Maria 🏐. / Ana C.');
      expect(
        nameOf(['🏐Maria Eduarda', 'Ana Carolina']),
        '🏐Maria E. / Ana C.',
      );
    });

    test('elenco de 5 vira dois nomes e o resto', () {
      expect(
        nameOf(['Ninacarolina', 'Carolmariana', 'Sol', 'Vivi', 'Duda']),
        'Ninacarolina, Carolmariana e mais 3',
      );
    });

    test('nome próprio da equipe não é trocado pelo elenco', () {
      const name = 'Sacadas do Cerrado Futebol e Areia';
      expect(nameOf(['Nina', 'Carol'], displayName: name), name);
    });
  });

  group('scoreboardChanceCandidates', () {
    List<String> ids(
      List<TournamentMatchCardViewModel> cards, {
      Set<String> teams = biaTeams,
      String? pinned,
    }) => [
      for (final match in scoreboardChanceCandidates(
        cards: cards,
        athleteTeamIds: teams,
        pinnedMatchId: pinned,
      ))
        match.id,
    ];

    test('relógios do palco e o próximo do atleta, sem repetir', () {
      expect(ids(openingCards()), ['j1', 'j2']);
      expect(ids(saturdayCards()), ['j11']);
      expect(ids(saturdayCards(), pinned: 'j12'), ['j12', 'j11']);
      expect(ids(saturdayCards(), pinned: 'j11'), ['j11']);
    });

    test('ao vivo e a definir ficam de fora', () {
      expect(ids(saturdayCards(), teams: visitor, pinned: 'j13'), isEmpty);
      expect(ids(const []), isEmpty);
    });
  });

  test('Rei da Quadra e Rei/Rainha da Praia seguem na lista antiga', () {
    expect(scoreboardSupportsCategory(saturdayCards()), isTrue);
    expect(scoreboardSupportsCategory(const []), isTrue);
    expect(
      scoreboardSupportsCategory([
        ...saturdayCards(),
        card(20, type: 'koc_round'),
      ]),
      isFalse,
    );
    expect(scoreboardSupportsCategory([card(20, type: 'kob_final')]), isFalse);
  });

  test('Rei/Rainha da Praia nunca oferece seguir', () {
    final view = viewOf([
      card(1, a: 'x', b: 'y', type: 'kob_round', time: at(saturday, '16:00')),
    ]);

    expect(view.stagePages.single.follow, isNull);
  });
}
