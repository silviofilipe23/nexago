import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/prize_draw/application/prize_draw_actions.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw_entry.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw_labels.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw_logic.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw_results.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_story.dart';

import '../support/prize_draw_fixtures.dart';

void main() {
  group('parsing', () {
    test('doc vazio vira rascunho sem brinde, sem exceção', () {
      final draw = PrizeDraw.fromMap('t', const {});
      expect(draw.status, PrizeDrawStatus.draft);
      expect(draw.prizes, isEmpty);
      expect(draw.rules.onePrizePerAthlete, isTrue);
      expect(draw.rules.requirePresence, isTrue);
      expect(draw.drawAt, isNull);
    });

    test('ignora brinde sem id e lê campos opcionais ausentes', () {
      final draw = PrizeDraw.fromMap('t', {
        'status': 'open',
        'prizes': [
          {'name': 'sem id'},
          {'id': 'p1', 'status': 'published'},
          'lixo',
        ],
        'entrantCounts': {'p1': 3, 'p2': 'x'},
      });
      expect(draw.prizes, hasLength(1));
      final prize = draw.prizes.single;
      expect(prize.name, '');
      expect(prize.quantity, 1);
      expect(prize.eligibility, PrizeEligibility.registered);
      expect(prize.requirements, isEmpty);
      expect(prize.awards, isEmpty);
      expect(draw.entrantsOf('p1'), 3);
      expect(draw.entrantsOf('p2'), 0);
    });

    test('rascunho não aparece entre os publicados', () {
      final draw = drawOf([
        prizeMap(id: 'a'),
        prizeMap(id: 'b', status: 'draft'),
      ]);
      expect(draw.publishedPrizes.map((p) => p.id), ['a']);
    });

    test('unidades restantes descontam só pending e delivered', () {
      final draw = drawOf([
        prizeMap(
          id: 'a',
          quantity: 3,
          awards: [
            awardMap(index: 0, status: 'delivered'),
            awardMap(index: 1, uid: 'x', status: 'absent'),
            awardMap(index: 2, uid: 'y', status: 'pending'),
          ],
        ),
      ]);
      expect(draw.prizes.single.remainingUnits, 1);
    });

    test('entrada lê declarações e wins, tolerante a lixo', () {
      final entry = PrizeDrawEntry.fromMap('u', {
        'luckyNumber': 12,
        'prizeIds': ['a', 3, ''],
        'declarations': {
          'a': {'r1': DateTime(2026), 'r2': DateTime(2026)},
        },
        'wins': [
          {'prizeId': 'a', 'awardIndex': 0, 'pickupCode': 'BR-7K2M'},
          {'prizeId': 'b'},
        ],
      });
      expect(entry.prizeIds, ['a']);
      expect(entry.declaredFor('a'), {'r1', 'r2'});
      expect(entry.declaredFor('z'), isEmpty);
      expect(entry.wins.single.pickupCode, 'BR-7K2M');
      expect(entry.instagramHandle, isNull);
    });

    test('resposta do join lê rejeições com motivo desconhecido', () {
      final result = JoinPrizeDrawResult.fromMap({
        'luckyNumber': 47,
        'joined': ['a'],
        'rejected': [
          {'prizeId': 'b', 'reason': 'not_registered'},
          {'prizeId': 'c', 'reason': 'novo_motivo'},
        ],
      });
      expect(result.rejected.map((r) => r.reason), [
        JoinRejectionReason.notRegistered,
        JoinRejectionReason.unknown,
      ]);
      expect(JoinPrizeDrawResult.fromMap(null).joined, isEmpty);
    });
  });

  group('estado do brinde', () {
    final draw = drawOf([
      prizeMap(id: 'open'),
      prizeMap(id: 'req', requirements: [followRequirement('r1')]),
      prizeMap(id: 'reg', eligibility: 'registered'),
    ]);

    PrizeTileState stateOf(
      String id, {
      PrizeDraw? source,
      PrizeDrawEntry? entry,
      bool registered = false,
    }) {
      final d = source ?? draw;
      return prizeTileState(
        draw: d,
        prize: d.prizeById(id)!,
        entry: entry,
        isRegistered: registered,
      );
    }

    test('aberto, com requisitos e travado para não inscrito', () {
      expect(stateOf('open'), PrizeTileState.open);
      expect(stateOf('req'), PrizeTileState.needsRequirements);
      expect(stateOf('reg'), PrizeTileState.locked);
      expect(stateOf('reg', registered: true), PrizeTileState.open);
    });

    test('participando quando a entrada tem o brinde', () {
      final entry = entryOf(prizeIds: ['req']);
      expect(stateOf('req', entry: entry), PrizeTileState.joined);
    });

    test('ganhou enquanto o award é pending ou delivered', () {
      for (final status in ['pending', 'delivered']) {
        final won = drawOf([
          prizeMap(id: 'a', awards: [awardMap(index: 0, status: status)]),
        ]);
        final entry = entryOf(
          prizeIds: ['a'],
          wins: [
            {'prizeId': 'a', 'awardIndex': 0, 'pickupCode': 'BR-1'},
          ],
        );
        expect(stateOf('a', source: won, entry: entry), PrizeTileState.won);
      }
    });

    test('award ausente deixa de contar como ganho', () {
      final lost = drawOf([
        prizeMap(
          id: 'a',
          quantity: 2,
          awards: [awardMap(index: 0, status: 'absent')],
        ),
      ]);
      final entry = entryOf(
        prizeIds: ['a'],
        wins: [
          {'prizeId': 'a', 'awardIndex': 0, 'pickupCode': 'BR-1'},
        ],
      );
      expect(stateOf('a', source: lost, entry: entry), PrizeTileState.joined);
      expect(standingWin(lost, entry), isNull);
      expect(myPrizeWins(lost, entry).single.isStanding, isFalse);
    });

    test('encerrado não aceita entrada', () {
      final closed = drawOf([prizeMap(id: 'open')], status: 'closed');
      expect(stateOf('open', source: closed), PrizeTileState.closed);
    });
  });

  group('participar de todos que posso', () {
    test('pula com requisito, travado e já participando', () {
      final draw = drawOf([
        prizeMap(id: 'a'),
        prizeMap(id: 'b'),
        prizeMap(id: 'req', requirements: [followRequirement('r1')]),
        prizeMap(id: 'reg', eligibility: 'registered'),
      ]);
      final ids = oneTapJoinablePrizeIds(
        draw: draw,
        entry: entryOf(prizeIds: ['b']),
        isRegistered: false,
      );
      expect(ids, ['a']);
      expect(joinAllLabel(ids.length), 'Participar de todos que posso (1)');
      expect(joinAllLabel(0), 'Você está nos brindes sem requisito');
    });
  });

  group('requisitos', () {
    final prize = drawOf([
      prizeMap(
        id: 'kit',
        requirements: [followRequirement('r1'), followRequirement('r2')],
      ),
    ]).prizes.single;

    test('confirmar só com tudo declarado e @ válido', () {
      expect(
        canConfirmRequirements(
          prize: prize,
          declared: {'r1'},
          instagramInput: '@marina',
        ),
        isFalse,
      );
      expect(
        canConfirmRequirements(
          prize: prize,
          declared: {'r1', 'r2'},
          instagramInput: '',
        ),
        isFalse,
      );
      expect(
        canConfirmRequirements(
          prize: prize,
          declared: {'r1', 'r2'},
          instagramInput: 'marina.costa',
        ),
        isTrue,
      );
      expect(missingRequirementCount(prize, {'r1'}), 1);
      expect(missingRequirementsLabel(2), 'Faltam 2 requisitos');
      expect(missingRequirementsLabel(1), 'Falta 1 requisito');
    });

    test('normaliza o @ a partir de @, nome ou link', () {
      expect(normalizeInstagramHandle('marina'), '@marina');
      expect(normalizeInstagramHandle(' @@marina.costa '), '@marina.costa');
      expect(
        normalizeInstagramHandle('https://www.instagram.com/marina_c/?hl=pt'),
        '@marina_c',
      );
      expect(normalizeInstagramHandle('meu perfil'), isNull);
      expect(normalizeInstagramHandle(null), isNull);
    });

    test('Abrir Instagram usa o link do post ou o perfil do @', () {
      const follow = PrizeRequirement(
        id: 'r',
        type: PrizeRequirementType.follow,
        handle: '@apoio',
      );
      const comment = PrizeRequirement(
        id: 'c',
        type: PrizeRequirementType.comment,
        handle: '@apoio',
        url: 'https://instagram.com/p/abc',
      );
      const custom = PrizeRequirement(
        id: 'x',
        type: PrizeRequirementType.custom,
        text: 'Passar no estande',
      );
      expect(instagramLinkFor(follow), 'https://instagram.com/apoio');
      expect(instagramLinkFor(comment), 'https://instagram.com/p/abc');
      expect(instagramLinkFor(custom), isNull);
      expect(requirementTitle(custom), 'Passar no estande');
      expect(requirementTitle(follow), 'Seguir @apoio no Instagram');
      expect(
          requirementDeclareLabel(PrizeRequirementType.postTag), 'Já postei');
    });
  });

  group('inscrição e card do torneio', () {
    test('paga fora da lista de espera conta como inscrito', () {
      expect(
        isRegisteredForPrizeDraw(
          paidByCategoryId: {'c1': true},
          waitlistByCategoryId: {'c1': true},
        ),
        isFalse,
      );
      expect(
        isRegisteredForPrizeDraw(
          paidByCategoryId: {'c1': false, 'c2': true},
          waitlistByCategoryId: const {},
        ),
        isTrue,
      );
    });

    test('card só com sorteio aberto e brinde publicado', () {
      expect(shouldShowPrizeDrawCard(null), isFalse);
      expect(
        shouldShowPrizeDrawCard(drawOf([prizeMap(id: 'a')], status: 'draft')),
        isFalse,
      );
      expect(
        shouldShowPrizeDrawCard(drawOf([prizeMap(id: 'a', status: 'draft')])),
        isFalse,
      );
      expect(shouldShowPrizeDrawCard(drawOf([prizeMap(id: 'a')])), isTrue);
    });

    test('textos do card', () {
      final draw = drawOf([
        prizeMap(id: 'a'),
        prizeMap(id: 'b'),
        prizeMap(id: 'c', eligibility: 'registered'),
      ]);
      expect(prizeDrawHeadline(3), '3 brindes esperando um dono');
      expect(
        prizeDrawEligibilitySummary(draw.prizes),
        '2 abertos a todos · 1 só inscritos',
      );
      expect(formatLuckyNumber(47), '047');
      expect(drawAtLabel(DateTime(2026, 12, 5, 18)), 'Sáb · 18:00');
    });
  });

  group('ao vivo', () {
    test('brinde atual é o do último award com unidade sobrando', () {
      final draw = drawOf(
        [
          prizeMap(
            id: 'acai',
            awards: [awardMap(index: 0, drawnAt: DateTime(2026, 12, 5, 18))],
          ),
          prizeMap(
            id: 'kit',
            quantity: 3,
            awards: [
              awardMap(
                index: 0,
                uid: 'x',
                drawnAt: DateTime(2026, 12, 5, 18, 5),
              ),
            ],
          ),
        ],
        status: 'live',
      );
      final current = currentLivePrize(draw)!;
      expect(current.id, 'kit');
      expect(livePrizePosition(draw, current), 2);
      expect(drawnAwards(draw).first.prize.id, 'kit');
      expect(currentLivePrize(drawOf([prizeMap(id: 'a')])), isNull);
    });
  });

  group('feedback do join', () {
    test('sucesso traz o número da sorte', () {
      final feedback = joinFeedback(
        const JoinPrizeDrawResult(luckyNumber: 7, joined: ['a', 'b']),
      );
      expect(feedback.isError, isFalse);
      expect(feedback.message, contains('007'));
    });

    test('recusa total vira erro com o motivo', () {
      final feedback = joinFeedback(
        const JoinPrizeDrawResult(
          luckyNumber: 7,
          rejected: [
            JoinRejection(
              prizeId: 'a',
              reason: JoinRejectionReason.notRegistered,
            ),
          ],
        ),
      );
      expect(feedback.isError, isTrue);
      expect(feedback.message, contains('inscrição paga'));
    });
  });

  test('story usa o @ do requisito como apoiador', () {
    final draw = drawOf([
      prizeMap(
        id: 'kit',
        sponsorName: 'Loja X',
        requirements: [followRequirement('r1', handle: 'lojax')],
        awards: [awardMap(index: 0)],
      ),
    ]);
    final entry = entryOf(
      prizeIds: ['kit'],
      wins: [
        {'prizeId': 'kit', 'awardIndex': 0, 'pickupCode': 'BR-1'},
      ],
    );
    final data = prizeStoryDataFrom(
      win: standingWin(draw, entry)!,
      tournamentName: ' Open de Verão ',
    );
    expect(data.sponsorLabel, '@lojax');
    expect(data.luckyNumberLabel, '047');
    expect(data.tournamentName, 'Open de Verão');
    expect(data.initials, 'MC');
  });
}
