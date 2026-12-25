import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_groups_deck_logic.dart';

import 'groups_deck_fixtures.dart';

/// A vista Deslize tem de dizer, para os dados do desenho aprovado, as mesmas
/// frases do artboard.
void main() {
  group('atleta inscrito', () {
    final view = deckViewOf(deckCards());
    GroupsDeckPage page(String letter) =>
        view.pages.firstWhere((p) => p.letter == letter);

    test('abre no grupo do atleta e conta a fase', () {
      expect([for (final p in view.pages) p.letter], ['A', 'B', 'C', 'D']);
      expect(view.myPage, 1);
      expect(view.initialPage, 1);
      expect((view.doneMatches, view.totalMatches), (13, 24));
    });

    test('capa do grupo do atleta: posição, zona e desempate', () {
      final cover = page('B').cover;
      expect(cover.eyebrow, 'Grupo B, 4 de 6 jogos');
      expect(cover.title1, 'Você está em 2º');
      expect(cover.title1Tone, GroupsDeckTone.brand);
      expect(cover.title2, 'Passando hoje');
      expect(cover.title2Tone, GroupsDeckTone.win);
      expect(
        cover.sub.replaceAll('\u00a0', ' '),
        'Na frente do 3º no saldo: +4 contra −4',
      );
    });

    test('classificação do grupo B na ordem e com a forma de cada dupla', () {
      final b = page('B');
      expect(
        [for (final t in b.teams) t.shortName],
        ['Brandão / Farias', 'Prado / Moura', 'Rocha / Lima', 'Teles / Vaz'],
      );
      expect(b.teams[1].fullName, 'Lucas Prado e Rafael Moura');
      // b2 perdeu o jogo 3 e ganhou o 8.
      expect(b.teams[1].form, [false, true]);
      expect(b.teams[0].form, [true, true]);
      expect(
        [
          for (final t in b.teams)
            groupsDeckLensValue(GroupsDeckLens.diff, t.row)
        ],
        ['+14', '+4', '−4', '−14'],
      );
      expect(
        groupsDeckLensValue(GroupsDeckLens.points, b.teams[1].row),
        '93–89',
      );
      expect(b.cutAfter, 1);
      expect(b.cutLabel, '2 passam às quartas, domingo, 09:00');
      expect((b.doneMatches, b.liveMatches, b.totalMatches), (4, 0, 6));
    });

    test('faixa do próximo jogo do atleta', () {
      final next = page('B').myNext!;
      expect(next.isLive, isFalse);
      expect(next.big, '15:40');
      expect(next.line1, 'Seu próximo é o jogo 15, previsto');
      expect(next.line2, 'Quadra 2, contra Teles / Vaz');
      expect(next.match.matchNumber, 15);
    });

    test('jogos do grupo B: por vir na ordem do relógio, encerrados do último',
        () {
      final sections = page('B').sections;
      expect([for (final s in sections) s.title], ['Por vir', 'Encerrados']);
      expect(sections[0].trailing, '2 jogos');
      expect([for (final m in sections[0].matches) m.matchNumber], [15, 16]);
      expect(
          [for (final m in sections[1].matches) m.matchNumber], [8, 7, 4, 3]);
    });

    test('grupo encerrado: quem está nas quartas', () {
      final a = page('A');
      expect(a.state, GroupsDeckGroupState.complete);
      expect(a.cover.title1, 'Encerrado');
      expect(
        a.cover.sub.replaceAll('\u00a0', ' '),
        'Nas quartas: Antunes / Reis e Pires / Salles',
      );
      expect(
          [for (final t in a.teams) t.confirmed], [true, true, false, false]);
      expect(a.cutLabel, 'Classificados para as quartas, domingo, 09:00');
    });

    test('grupo com jogo em quadra: a capa é a partida ao vivo', () {
      final c = page('C');
      expect(c.isLive, isTrue);
      expect(c.cover.live?.matchNumber, 14);
      expect(c.cover.liveWhere, 'Jogo 14, Quadra 3, 1º set');
      // O jogo que está na capa não se repete na lista.
      expect([for (final s in c.sections) s.title], ['Por vir', 'Encerrados']);
      expect([for (final t in c.teams) t.onCourt], [false, false, true, true]);
      expect((c.doneMatches, c.liveMatches, c.totalMatches), (3, 1, 6));
    });

    test('grupo que não começou: a hora prevista do primeiro jogo', () {
      final d = page('D');
      expect(d.state, GroupsDeckGroupState.waiting);
      expect(d.started, isFalse);
      expect(d.cover.eyebrow, 'Grupo D, começa');
      expect(d.cover.clock, '16:00');
      expect(d.cover.sub, 'previsto, Quadra 4');
      expect(d.cutAfter, isNull);
      expect(d.sections.single.title, 'Ordem dos jogos');
      expect(d.waitingLegend,
          'As 4 duplas do grupo. Top 2 de cada grupo avançam.');
    });
  });

  group('visitante', () {
    final view = deckViewOf(deckCards(), myTeamId: '');

    test('abre no grupo que está ao vivo, sem capa de atleta', () {
      expect(view.myPage, -1);
      expect(view.initialPage, 2);
      final b = view.pages[1];
      expect(b.isMine, isFalse);
      expect(b.myNext, isNull);
      expect(b.cover.title1, 'Faltam 2 jogos');
      expect(b.cover.sub, 'O próximo é o jogo 15, previsto 15:40, Quadra 2');
    });
  });

  group('sem chave gerada', () {
    test('a linha de corte não afirma a rodada', () {
      final cards = [
        for (final card in deckCards())
          if (card.match.isPoolMatch) card,
      ];
      final b = deckViewOf(cards).pages[1];
      expect(b.cutLabel, '2 passam ao mata-mata');
    });
  });

  group('quando a chave começa', () {
    final matches = [for (final card in deckCards()) card.match];

    test('chave que já passou fica sem dia nem hora', () {
      final destination = groupsDeckDestinationOf(
        matches,
        now: deckNow.add(const Duration(days: 26)),
      );
      expect(destination.to, 'às quartas');
      expect(destination.whenSuffix, '');
    });

    test('chave no mesmo dia diz "hoje"; longe, a data', () {
      expect(
        groupsDeckDestinationOf(matches, now: deckAt('07:00', day: 11))
            .whenSuffix,
        ', hoje, 09:00',
      );
      expect(
        groupsDeckDestinationOf(
          matches,
          now: deckNow.subtract(const Duration(days: 20)),
        ).whenSuffix,
        ', 11/01, 09:00',
      );
    });
  });

  group('melhores campanhas', () {
    test('a posição no grupo não vira linha de corte nem "passando"', () {
      final cards = [
        for (final card in deckCards())
          if (card.match.isPoolMatch) card,
      ];
      final b = deckViewOf(cards, overallQualifiers: 8).pages[1];
      expect(b.cutAfter, isNull);
      expect(b.cover.title1, 'Você está em 2º');
      expect(b.cover.title2, 'Vaga em aberto');
      expect(b.cover.title2Tone, GroupsDeckTone.neutral);
      expect(b.waitingLegend, endsWith('8 melhores campanhas avançam.'));
    });
  });

  group('vagas extras', () {
    test('o 2º de "1 por grupo + melhores 2ºs" está em disputa', () {
      final cards = [
        for (final card in deckCards())
          if (card.match.isPoolMatch) card,
      ];
      final b = deckViewOf(cards, extraQualifiers: 2).pages[1];
      expect(b.cover.title2, 'Vaga em disputa');
      expect(b.cutAfter, 0);
      expect(b.cutLabel, '1 passa direto ao mata-mata');
    });
  });

  group('nomes', () {
    test('dupla vira sobrenomes; equipe e atleta ficam como estão', () {
      expect(
        groupsDeckShortTeamName('Lucas Prado / Rafael Moura'),
        'Prado / Moura',
      );
      expect(
          groupsDeckShortTeamName('Sacadas do Cerrado'), 'Sacadas do Cerrado');
      // Nome que cabe fica inteiro: apelido não é cortado pelo último nome.
      expect(groupsDeckShortTeamName('Léo / Caio Braga'), 'Léo / Caio Braga');
      expect(
        groupsDeckShortTeamName('Gato morto / Sabrina'),
        'Gato morto / Sabrina',
      );
      expect(
        groupsDeckShortTeamName('Karyna Linhares / Eliton Carlos Amazonas'),
        'Linhares / Amazonas',
      );
      expect(groupsDeckSigned(0), '0');
    });
  });
}
