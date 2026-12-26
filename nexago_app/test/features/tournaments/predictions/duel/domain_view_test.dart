import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_session.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_source.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'duel_domain_fixtures.dart';

final _allPicked = {...biaPicks, 'j18': 'j18-A', 'j20': 'j20-A'};

PredictionDuelView _at(String id, [Map<String, String>? picks]) {
  final source = biaSource();
  final draft = picks ?? biaPicks;
  final session = PredictionDuelSession.start(source, draft);
  return duelView(source, draft, session.goTo(source, draft, id));
}

PredictionDuelView _cheering() {
  final source = biaSource();
  final session = PredictionDuelSession.start(source, _allPicked);
  return duelView(source, _allPicked, session.cheer(source, _allPicked));
}

List<TournamentMatchCardViewModel> _open(int count, {int perSlot = 2}) => [
  for (var i = 0; i < count; i++)
    duelCard(
      'g$i',
      number: i,
      time: '${8 + i ~/ perSlot ~/ 2}:${i ~/ perSlot % 2 * 30}',
    ),
];

void main() {
  group('alto', () {
    test('conta o que falta, no plural e no singular', () {
      expect(_at('j18').header.title, 'Faltam 2 palpites');
      expect(
        _at('j20', {...biaPicks, 'j18': 'j18-A'}).header.title,
        'Falta 1 palpite',
      );
      expect(_at('j18', _allPicked).header.title, 'Tudo palpitado');
      expect(_cheering().header.title, 'Agora é torcer');
    });

    test('"Ver os N", "Ver todos" e a categoria', () {
      expect(_at('j18').header.scopeLabel, 'Ver os 4');
      expect(
        _at('j18').header.scopeSemanticLabel,
        'Ver todos os jogos abertos',
      );
      expect(_cheering().header.scopeLabel, 'Ver todos');
      expect(duelView(duelSource(_open(1))).header.scopeLabel, 'Ver o jogo');

      final source = biaSource();
      final filtered = duelView(
        source,
        biaPicks,
        PredictionDuelSession.start(
          source,
          biaPicks,
        ).filteredBy(source, biaPicks, 'masc'),
      );
      expect(filtered.header.title, 'Categoria em dia');
      expect(filtered.header.scopeLabel, 'Masculino Intermediário');
      expect(
        filtered.header.scopeSemanticLabel,
        'Ver todos os jogos abertos, filtrando Masculino Intermediário',
      );
    });
  });

  group('quadra', () {
    test('jogo aberto', () {
      final game = _at('j18').current!;

      expect(game.phaseLabel, 'Semifinal, Feminino Iniciante');
      expect(game.whereLabel, 'Quadra 2, previsto 15:40');
      expect(
        game.semanticLabel,
        'Semifinal, Feminino Iniciante, Lu e Pri contra Nina e Carol',
      );
      expect(game.sideA.name, 'Lu e Pri');
      expect(game.sideA.semanticLabel, 'Palpitar em Lu e Pri');
      expect(game.sideA.athletes.map((a) => a.label), ['Lu', 'Pri']);
      expect(game.sideA.athletes.first.photoUrl, 'https://foto/Lu');
      expect((game.sideA.points, game.sideA.setsLabel), ('', ''));
      expect((game.pick, game.isLive, game.points), (null, false, 1));
    });

    test('final vale 4; palpite marca o lado', () {
      final game = _at('j20', _allPicked).current!;

      expect(game.isFinal, isTrue);
      expect(game.points, 4);
      expect(game.pick, PredictionDuelSide.a);
      expect(game.sideA.semanticLabel, 'Seu palpite, Malu e Zé');
      expect(game.sideB.semanticLabel, 'Palpitar em Isa e Théo');
    });

    test('ao vivo: placar do set em curso, e o set em curso não é vencido', () {
      final game = _cheering().current!;

      expect(game.whereLabel, 'Quadra 1, 2º set');
      expect((game.sideA.points, game.sideA.setsLabel), ('14', '1 set'));
      expect((game.sideB.points, game.sideB.setsLabel), ('11', '0 sets'));
      expect(game.sideA.semanticLabel, 'Travado, Hugo e Alê');
    });

    test('sem horário ou sem quadra, não inventa', () {
      String where({String? time, String? court, String courtId = ''}) =>
          duelView(
            duelSource([
              duelCard('m', time: time, court: court, courtId: courtId),
            ]),
          ).current!.whereLabel;

      expect(where(court: '3'), 'Quadra 3, horário a definir');
      expect(where(time: '09:05'), 'Previsto 09:05');
      expect(where(), 'Horário a definir');
      expect(where(courtId: '4'), 'Quadra 4, horário a definir');
      expect(where(courtId: 'aB3dE6gH9jK2mN5pQ8sT'), 'Horário a definir');
    });

    test('jogos em mais de um dia: o horário leva o dia', () {
      final view = duelView(
        duelSource([
          duelCard('sab', time: '09:00'),
          duelCard('dom', time: '09:00', day: 14),
        ]),
      );

      expect(view.games.map((g) => g.whereLabel), [
        'Quadra 1, previsto sáb 09:00',
        'Quadra 1, previsto dom 09:00',
      ]);
      expect(view.queueList.groups.map((g) => g.label), [
        'Previsto sáb 09:00',
        'Previsto dom 09:00',
      ]);
    });

    test('elenco: 1, 3 e 5 atletas, e só o rótulo da equipe', () {
      PredictionDuelTeam side(TournamentMatchCardTeamViewModel team) =>
          duelView(duelSource([duelCard('m', teamA: team)])).current!.sideA;

      expect(side(duelTeam('Ana')).name, 'Ana');
      expect(side(duelTeam('Ana Bia Lu')).name, 'Ana, Bia e Lu');

      final five = side(
        duelTeam('Ana Bia Lu Pri Mel', displayName: 'Areia Forte'),
      );
      expect(five.name, 'Areia Forte');
      expect(five.athletes.map((a) => a.label), [
        'Ana', 'Bia', 'Lu', 'Pri', 'Mel', //
      ]);
      expect(five.athletes.last.photoUrl, isNull);
      expect(five.athletes.last.initials, 'MS');

      final label = side(
        const TournamentMatchCardTeamViewModel(
          displayName: 'Areia Forte',
          players: [],
        ),
      );
      expect(label.name, 'Areia Forte');
      expect(label.athletes.single.label, isEmpty);
      expect(label.athletes.single.initials, 'AF');

      final email = side(
        const TournamentMatchCardTeamViewModel(
          displayName: 'ana@exemplo.com / Bia Silva',
          players: [],
          rosterNames: ['ana@exemplo.com', 'Bia Silva'],
        ),
      );
      expect(email.name, 'Atleta e Bia');

      final onlyId = side(
        const TournamentMatchCardTeamViewModel(displayName: 'm-A', players: []),
      );
      expect(onlyId.name, 'Equipe');
    });
  });

  group('segmentos', () {
    test('um por jogo, com cor e enchimento', () {
      final segments = _at('j18').segments;

      expect(segments.map((s) => s.fill), [0, 0, 1, 1]);
      expect(segments.map((s) => s.isCurrent), [true, false, false, false]);
      expect(segments[1].tone, PredictionDuelSegmentTone.finalGame);
      expect(
        segments.first.semanticLabel,
        'Lu e Pri contra Nina e Carol, falta palpite',
      );
      expect(
        segments.last.semanticLabel,
        'Caio e Juca contra Léo e Tom, palpite dado',
      );
      expect(_cheering().segments.first.tone, PredictionDuelSegmentTone.live);
    });

    test('12 jogos ainda são 12 segmentos; com 13, um por horário', () {
      expect(duelView(duelSource(_open(12))).segments, hasLength(12));

      final view = duelView(duelSource(_open(13)), {'g0': 'g0-A'});
      expect(view.games, hasLength(13));
      expect(view.segments, hasLength(7));
      expect(view.segments.first.fill, 0.5);
      expect(view.segments.first.matchId, 'g1');
      expect(
        view.segments.first.semanticLabel,
        'Jogos das 08:00, 1 de 2 com palpite',
      );
      expect(view.segments.where((s) => s.isCurrent), hasLength(1));
    });

    test('horários demais juntam vizinhos e não passam de 12', () {
      final view = duelView(duelSource(_open(28, perSlot: 1)));

      expect(view.segments.length, lessThanOrEqualTo(12));
      expect(
        view.segments.first.semanticLabel,
        'Jogos das 08:00 às 09:00, 0 de 3 com palpite',
      );
    });
  });

  group('pé', () {
    test('sem palpite', () {
      final footer = _at('j18').footer;
      expect(footer.title, 'Toque em quem vence');
      expect(footer.subtitle, 'Trava quando o jogo começar');
      expect(footer.nextLabel, 'Pular');
      expect(footer.nextSemanticLabel, 'Pular este jogo sem palpitar');
      expect(footer.canGoBack, isFalse);
      expect(footer.finishLabel, isNull);

      expect(_at('j20').footer.title, 'Quem leva o título?');
      expect(_at('j20').footer.canGoBack, isTrue);
    });

    test('com palpite', () {
      final footer = _at('j17').footer;
      expect(footer.title, 'Palpite gravado');
      expect(footer.subtitle, 'Toque no outro lado para trocar');
      expect(footer.nextLabel, isEmpty);
      expect(footer.nextSemanticLabel, 'Próximo jogo');
    });

    test('primeiro palpite de todos: ensina e a bola chama', () {
      final view = duelView(duelSource(_open(3)));
      expect(view.showHint, isTrue);
      expect(view.footer.subtitle, 'Se acertar, você ganha 1 ponto');
      expect(_at('j18').showHint, isFalse);
    });

    test('"Você foi de" some quando o jogo em cena é palpitado', () {
      final source = biaSource();
      final picks = {...biaPicks, 'j18': 'j18-A'};
      final session = PredictionDuelSession.start(
        source,
        biaPicks,
      ).advancedAfterPick(source, picks, pickedMatchId: 'j18');

      final footer = duelView(source, picks, session).footer;
      expect(footer.undoLabel, 'Você foi de Lu e Pri');
      expect(footer.undoMatchId, 'j18');
      expect(footer.undoSemanticLabel, 'Trocar o palpite em Lu e Pri');

      expect(duelView(source, _allPicked, session).footer.undoLabel, isNull);
    });

    test('tudo palpitado: um botão só', () {
      expect(_at('j18', _allPicked).footer.finishLabel, 'Torcer nos 2 ao vivo');
      expect(
        _at('j18', {..._allPicked}..remove('j15')).footer.finishLabel,
        'Torcer no jogo ao vivo',
      );

      String? review(int count) => duelView(duelSource(_open(count)), {
        for (var i = 0; i < count; i++) 'g$i': 'g$i-A',
      }).footer.finishLabel;
      expect(review(4), 'Rever meus 4 palpites');
      expect(review(1), 'Rever meu palpite');
      expect(_cheering().footer.finishLabel, isNull);
    });

    test('ao vivo: na frente, atrás e igual, com a torcida', () {
      final footer = _cheering().footer;
      expect(footer.title, 'Você está na frente');
      expect(footer.lead, PredictionDuelLead.ahead);
      expect(footer.subtitle, '14 de 26 foram com você');

      PredictionDuelFooter live(String sets) => duelView(
        duelSource([duelCard('m', status: kDuelLive, sets: sets)]),
        {'m': 'm-A'},
      ).footer;
      expect(live('18-21 5-0').title, 'Você está atrás');
      expect(live('').title, 'Tudo igual');
      expect(live('').subtitle, 'Travou quando o jogo começou');
    });
  });

  group('palco vazio', () {
    PredictionDuelEmptyStage? empty(PredictionDuelSource source) {
      final view = duelView(source);
      expect(view.games, isEmpty);
      expect(view.segments, isEmpty);
      expect(view.current, isNull);
      return view.emptyStage;
    }

    test('nenhuma partida, ou chave sem os lados', () {
      expect(empty(duelSource(const []))?.title, 'Nenhum jogo aberto');
      expect(
        empty(duelSource([duelCard('m', hasSides: false)]))?.title,
        'Nenhum jogo aberto',
      );
    });

    test('tudo terminado', () {
      final source = duelSource([
        duelCard('m', status: kDuelDone, winner: 'A', sets: '21-10'),
      ]);
      expect(empty(source)?.title, 'Palpites encerrados');
    });
  });

  group('segredo', () {
    test('palpite alheio em jogo aberto não muda nada na tela', () {
      final inA = biaSource(openPicks: 'A');
      final inB = biaSource(openPicks: 'B');

      expect(
        everythingIn(duelView(inA, biaPicks)),
        everythingIn(duelView(inB, biaPicks)),
      );
    });
  });

  test('sem ranking e sem torneio, o palco funciona', () {
    final source = duelSource(duelCards, hasTournament: false);
    final view = duelView(source, biaPicks);

    expect(view.current?.phaseLabel, 'Semifinal');
    expect(view.header.title, 'Faltam 2 palpites');
    expect(view.queueList.filters, isEmpty);
  });

  test('palpite numa equipe que saiu do jogo volta a faltar', () {
    final view = duelView(duelSource(_open(2)), {'g0': 'equipe-antiga'});

    expect(view.header.title, 'Faltam 2 palpites');
    expect(view.games.first.pick, isNull);
  });
}
