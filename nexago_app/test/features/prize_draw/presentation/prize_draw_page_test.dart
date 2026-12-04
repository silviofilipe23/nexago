import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/prize_draw/presentation/prize_draw_page.dart';
import 'package:nexago_app/features/prize_draw/presentation/widgets/prize_draw_tournament_card.dart';

import '../support/prize_draw_fixtures.dart';
import '../support/prize_draw_harness.dart';

const _page = PrizeDrawPage(tournamentId: testTournamentId);

final _openDraw = drawOf(
  [
    prizeMap(id: 'acai', name: 'Vale açaí 500 ml', quantity: 10),
    prizeMap(
      id: 'kit',
      name: 'Kit viseira + munhequeira',
      requirements: [followRequirement('r1'), followRequirement('r2')],
    ),
    prizeMap(
      id: 'raquete',
      name: 'Raquete de beach tennis',
      eligibility: 'registered',
    ),
  ],
  counts: {'acai': 212, 'kit': 134, 'raquete': 86},
);

Map<String, Object?> _win(String prizeId) => {
      'prizeId': prizeId,
      'awardIndex': 0,
      'pickupCode': 'BR-7K2M',
    };

void main() {
  late FakePrizeDrawService service;

  setUp(() => service = FakePrizeDrawService());

  testWidgets('participar de todos pula requisito e travado', (tester) async {
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(draw: _openDraw),
      service: service,
    );

    expect(find.text('Participar de todos que posso (1)'), findsOneWidget);
    expect(find.text('Ver requisitos'), findsOneWidget);
    expect(find.text('2 REQUISITOS'), findsOneWidget);
    expect(find.text('SÓ INSCRITOS'), findsOneWidget);
    expect(find.text('Ver categorias e me inscrever'), findsOneWidget);

    await tester.tap(find.text('Participar de todos que posso (1)'));
    await tester.pumpAndSettle();

    expect(service.joins.single.prizeIds, ['acai']);
    expect(find.textContaining('Seu número da sorte é 047'), findsOneWidget);
  });

  testWidgets('inscrito vê o brinde só inscritos liberado', (tester) async {
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(draw: _openDraw),
      service: service,
      registered: true,
    );
    expect(find.text('Participar de todos que posso (2)'), findsOneWidget);
    expect(find.text('Ver categorias e me inscrever'), findsNothing);
  });

  testWidgets('Ver requisitos abre a 02b do brinde', (tester) async {
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(draw: _openDraw),
      service: service,
    );
    await tester.tap(find.text('Ver requisitos'));
    await tester.pumpAndSettle();
    expect(find.text('ROTA:requisitos:kit'), findsOneWidget);
  });

  testWidgets('participando mostra o número da sorte e sai pelo botão', (
    tester,
  ) async {
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(
        draw: _openDraw,
        entry: entryOf(prizeIds: ['acai']),
      ),
      service: service,
    );
    expect(find.text('Você está em 1 brinde'), findsOneWidget);
    expect(find.text('047'), findsOneWidget);
    expect(find.text('Você está nos brindes sem requisito'), findsOneWidget);

    await tester.tap(find.text('Participando'));
    await tester.pumpAndSettle();
    expect(service.leaves, ['acai']);
  });

  testWidgets('erro do servidor vira frase amigável', (tester) async {
    service.error = Exception('boom');
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(draw: _openDraw),
      service: service,
    );
    await tester.tap(find.text('Participar'));
    await tester.pumpAndSettle();
    expect(
      find.text(
          'Não foi possível entrar no brinde. Tente de novo em instantes.'),
      findsOneWidget,
    );
  });

  testWidgets('ganhou: código de retirada e volta para o resultado', (
    tester,
  ) async {
    final draw = drawOf([
      prizeMap(
        id: 'kit',
        name: 'Kit viseira + munhequeira',
        sponsorName: 'Loja X',
        awards: [awardMap(index: 0)],
      ),
    ], status: 'live');
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(
        draw: draw,
        entry: entryOf(prizeIds: ['kit'], wins: [_win('kit')]),
      ),
      service: service,
    );
    expect(find.text('Você ganhou!'), findsOneWidget);
    expect(find.text('BR-7K2M'), findsOneWidget);
    expect(find.text('Oferecido por Loja X'), findsWidgets);

    await tester.tap(find.text('Ver resultado do sorteio'));
    await tester.pumpAndSettle();
    expect(find.text('Você ganhou!'), findsNothing);
    expect(find.text('JÁ SORTEADOS'), findsOneWidget);
    expect(find.text('Aguardando'), findsOneWidget);
  });

  testWidgets('Compartilhar no story abre a montagem do brinde', (
    tester,
  ) async {
    final draw = drawOf([
      prizeMap(id: 'kit', awards: [awardMap(index: 0, status: 'delivered')]),
    ]);
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(
        draw: draw,
        entry: entryOf(prizeIds: ['kit'], wins: [_win('kit')]),
      ),
      service: service,
    );
    expect(find.text('Brinde retirado. Aproveite!'), findsOneWidget);
    await tester.tap(find.text('Compartilhar no story'));
    await tester.pumpAndSettle();
    expect(find.text('ROTA:story:kit'), findsOneWidget);
  });

  testWidgets('prêmio perdido por ausência aparece com clareza', (
    tester,
  ) async {
    final draw = drawOf([
      prizeMap(
        id: 'kit',
        name: 'Kit viseira',
        quantity: 2,
        awards: [awardMap(index: 0, status: 'absent')],
      ),
    ], status: 'live');
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(
        draw: draw,
        entry: entryOf(prizeIds: ['kit'], wins: [_win('kit')]),
      ),
      service: service,
    );
    expect(find.text('Você ganhou!'), findsNothing);
    expect(find.textContaining('mas não estava na mesa'), findsOneWidget);
    expect(find.text('Ausente'), findsOneWidget);
  });

  testWidgets('ao vivo: brinde em sorteio e "você está neste brinde"', (
    tester,
  ) async {
    final draw = drawOf(
        [
          prizeMap(id: 'acai', name: 'Vale açaí'),
          prizeMap(id: 'kit', name: 'Kit viseira', quantity: 3),
        ],
        status: 'live',
        counts: {'kit': 134});
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(
        draw: draw,
        entry: entryOf(prizeIds: ['acai']),
      ),
      service: service,
    );
    expect(find.text('SORTEANDO AGORA · BRINDE 1 DE 2'), findsOneWidget);
    expect(find.text('Você está neste brinde'), findsOneWidget);
    expect(find.text('AO VIVO'), findsOneWidget);
  });

  testWidgets('sem brinde publicado mostra o vazio', (tester) async {
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(
        draw: drawOf([prizeMap(id: 'a', status: 'draft')]),
      ),
      service: service,
    );
    expect(find.text('Nenhum brinde por aqui ainda'), findsOneWidget);
  });

  testWidgets('tema claro renderiza sem erro', (tester) async {
    await pumpPrizeDrawScreen(
      tester,
      page: _page,
      repository: FakePrizeDrawRepository(draw: _openDraw),
      service: service,
      theme: AppTheme.light,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Vale açaí 500 ml'), findsOneWidget);
  });

  group('card do detalhe do torneio', () {
    testWidgets('aparece com brinde publicado e abre a lista', (tester) async {
      await pumpPrizeDrawScreen(
        tester,
        page: const Scaffold(
          body: PrizeDrawTournamentCard(tournamentId: testTournamentId),
        ),
        repository: FakePrizeDrawRepository(draw: _openDraw),
        service: service,
      );
      expect(find.text('3 brindes esperando um dono'), findsOneWidget);
      expect(find.text('2 abertos a todos · 1 só inscritos'), findsOneWidget);
      expect(find.text('Ver brindes e participar'), findsOneWidget);
    });

    testWidgets('some sem sorteio', (tester) async {
      await pumpPrizeDrawScreen(
        tester,
        page: const Scaffold(
          body: PrizeDrawTournamentCard(tournamentId: testTournamentId),
        ),
        repository: FakePrizeDrawRepository(),
        service: service,
      );
      expect(find.byType(PrizeDrawHeroCard), findsNothing);
    });
  });
}
