import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_steps_bar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_marks.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_rail.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_sheet.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_regulation_sheet.dart';

import '../../../core/theme/state_tone_contrast.dart';
import 'before_poster_support.dart';
import 'tournament_poster_test_support.dart';

Finder _card(String id) => find.byWidgetPredicate(
  (w) => w is PosterCategoryCard && w.category.id == id,
);

/// Pontos de vaga: as pastilhas de 6 de altura do cartão.
int _dots(WidgetTester tester, String id) => tester
    .widgetList<Container>(
      find.descendant(of: _card(id), matching: find.byType(Container)),
    )
    .where((c) => c.constraints?.maxHeight == 6)
    .length;

Finder _inkRing(String id) => find.descendant(
  of: _card(id),
  matching: find.byWidgetPredicate((w) {
    final d = w is DecoratedBox && w.position == DecorationPosition.foreground
        ? w.decoration
        : null;
    final border = d is BoxDecoration ? d.border : null;
    return border is Border &&
        border.top.width == 2 &&
        border.top.color == AppColors.brand;
  }),
);

Widget _rail(
  List<PosterCategory> categories, {
  ValueChanged<PosterCategory>? onToggle,
  ValueChanged<PosterCategory>? onDetails,
  VoidCallback? onOpenAll,
  String? hint,
}) => scrolled(
  PosterCategoryRail(
    categories: categories,
    onToggle: onToggle ?? (_) {},
    onDetails: onDetails ?? (_) {},
    onOpenAll: onOpenAll,
    hint: hint,
  ),
);

/// Abre a folha de [category]; a lista devolvida recebe o que ela responder.
Future<List<PosterCategoryResult?>> _openSheet(
  WidgetTester tester,
  PosterCategory category, {
  PosterEnv? env,
}) async {
  final results = <PosterCategoryResult?>[];
  await _openAny(
    tester,
    (context) async =>
        results.add(await showPosterCategorySheet(context, category: category)),
    env: env,
  );
  return results;
}

Future<void> _openAny(
  WidgetTester tester,
  Future<void> Function(BuildContext context) open, {
  PosterEnv? env,
}) async {
  await pumpPoster(
    tester,
    Builder(
      builder: (context) => Center(
        child: GestureDetector(
          onTap: () => open(context),
          child: const Text('abrir'),
        ),
      ),
    ),
    env: env,
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await loadPosterFonts();
  });

  testWidgets('tocar no corpo marca; bloqueada abre a folha; rodapé também', (
    tester,
  ) async {
    final toggled = <String>[];
    final detailed = <String>[];
    var all = 0;
    await pumpPoster(
      tester,
      _rail(
        [...sampleCategories(), freeCategory],
        onToggle: (c) => toggled.add(c.id),
        onDetails: (c) => detailed.add(c.id),
        onOpenAll: () => all++,
      ),
    );
    await tester.tap(find.text('Categorias'));
    expect(all, 0, reason: 'o título não navega');
    await tester.tap(find.text('Ver todas'));
    await tester.tap(find.text('Feminino Iniciante'));
    await tester.tap(find.text('Prêmios, grupos e jogos').first);
    await tester.drag(_card('fem'), const Offset(-900, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masculino Intermediário'));

    expect(toggled, ['fem']);
    expect(detailed, ['fem', 'masc']);
    expect(all, 1);
  });

  testWidgets('marcada ganha anel de 2 e bolinha; semântica acompanha', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpPoster(tester, _rail(sampleCategories(selected: true)));

    expect(_inkRing('fem'), findsOneWidget);
    expect(_inkRing('mix'), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(
      tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Feminino Iniciante, Você pode jogar')),
      ),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  group('cabeçalho', () {
    testWidgets('contagem e linha de apoio; pílula só com 4 ou mais', (
      tester,
    ) async {
      const hint = 'Você pode entrar em 2.';
      await pumpPoster(
        tester,
        _rail(sampleCategories(), onOpenAll: () {}, hint: hint),
      );
      expect(find.text('3'), findsOneWidget);
      expect(find.text(hint), findsOneWidget);
      expect(find.text('Ver todas'), findsNothing);

      await pumpPoster(
        tester,
        _rail([...sampleCategories(), freeCategory], onOpenAll: () {}),
      );
      expect(find.text('4'), findsOneWidget);
      expect(find.text(hint), findsNothing);
      final pill = find.bySemanticsLabel('Ver todas as categorias');
      expect(tester.getSize(pill).height, greaterThanOrEqualTo(44));
    });
  });

  testWidgets('com horário mostra quando; sem, a linha de tipo', (
    tester,
  ) async {
    await pumpPoster(tester, _rail([femCategory()]));
    expect(find.text('Dupla feminina · Grupos + mata-mata'), findsOneWidget);

    await pumpPoster(
      tester,
      _rail([
        PosterCategory(
          id: 'fem',
          name: 'Feminino Iniciante',
          kindLine: 'Dupla feminina',
          priceLabel: r'R$ 120',
          priceCaption: 'por dupla',
          spotsLabel: '4 vagas restantes',
          action: PosterCategoryAction.register,
          startsAt: eventAt(9, 30),
        ),
      ]),
    );
    expect(find.text('Sáb, 16/01 · 09:30'), findsOneWidget);
    expect(find.text('Dupla feminina'), findsNothing);
  });

  testWidgets('bloqueada não tem círculo; a dele não fica apagada', (
    tester,
  ) async {
    await pumpPoster(tester, _rail([femCategory(), ...worstCategories]));
    Finder mark(String id) =>
        find.descendant(of: _card(id), matching: find.byType(PosterPickMark));
    expect(mark('fem'), findsOneWidget);
    expect(mark('masc'), findsNothing);
    expect(mark('closed'), findsNothing);
    expect(blockedCategory.isDimmed, isTrue);
    expect(worstCategories.firstWhere((c) => c.isMine).isDimmed, isFalse);
  });

  testWidgets('marcada fora do trilho: ele anda até o cartão', (tester) async {
    PosterCategory last({required bool selected}) => PosterCategory(
      id: 'last',
      name: 'Última',
      kindLine: '',
      priceLabel: r'R$ 1',
      priceCaption: '',
      spotsLabel: 'Última vaga',
      action: PosterCategoryAction.register,
      selected: selected,
    );
    List<PosterCategory> all({required bool selected}) => [
      ...sampleCategories(),
      last(selected: selected),
      freeCategory,
      bigCategory,
    ];
    await pumpPoster(tester, _rail(all(selected: false)));
    expect(tester.getRect(_card('last')).left, greaterThan(390));

    await pumpPoster(tester, _rail(all(selected: true)));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(_card('last')).left,
      moreOrLessEquals(20, epsilon: 1),
    );
  });

  testWidgets('cartão de 232 com o próximo aparecendo; para com snap', (
    tester,
  ) async {
    await pumpPoster(tester, _rail(sampleCategories()));
    expect(tester.getRect(_card('fem')).width, 232);
    expect(tester.getRect(_card('mix')).left, lessThan(390));

    await tester.drag(_card('fem'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(_card('mix')).left, moreOrLessEquals(20, epsilon: 1));
  });

  testWidgets('em 320 o próximo cartão continua aparecendo', (tester) async {
    await pumpPoster(
      tester,
      _rail(sampleCategories()),
      env: (theme: AppTheme.dark, size: smallPhone, textScale: 1),
    );
    expect(tester.getRect(_card('mix')).left, lessThanOrEqualTo(296));
  });

  testWidgets('tocar num cartão cortado traz ele para a margem', (
    tester,
  ) async {
    await pumpPoster(tester, _rail(sampleCategories()));
    await tester.tapAt(tester.getTopLeft(_card('mix')) + const Offset(20, 60));
    await tester.pumpAndSettle();
    expect(tester.getRect(_card('mix')).left, moreOrLessEquals(20, epsilon: 1));
  });

  testWidgets('uma categoria só ocupa a largura toda', (tester) async {
    await pumpPoster(tester, _rail([femCategory()]));
    expect(tester.getRect(_card('fem')).width, 350);
  });

  testWidgets('sem categorias a seção some', (tester) async {
    await pumpPoster(tester, _rail(const []));
    expect(find.text('Categorias'), findsNothing);
  });

  testWidgets('pontos até 24 vagas, barra acima, nada sem capacidade', (
    tester,
  ) async {
    await pumpPoster(tester, _rail([femCategory(), ...worstCategories]));
    expect(_dots(tester, 'fem'), 16);
    expect(_dots(tester, 'mine'), 24);
    expect(_dots(tester, 'one'), 1);
    expect(_dots(tester, 'big'), 0);
    expect(_dots(tester, 'free'), 0);
    Finder bar(String id) =>
        find.descendant(of: _card(id), matching: find.byType(SpotlightFillBar));
    expect(bar('big'), findsOneWidget);
    expect(bar('free'), findsNothing);
  });

  testWidgets('sem prêmio: rodapé e valores não falam em prêmio', (
    tester,
  ) async {
    await pumpPoster(tester, _rail(const [freeCategory]));
    expect(find.text('Gratuita'), findsOneWidget);
    expect(find.text('Grupos e jogos'), findsOneWidget);
    expect(find.textContaining('prêmios'), findsNothing);
  });

  group('folha da categoria', () {
    testWidgets('pódio 2º, 1º, 3º; escolher fecha e avisa', (tester) async {
      final results = await _openSheet(tester, femCategory());
      final xs = [
        '2º',
        '1º',
        '3º',
      ].map((p) => tester.getCenter(find.text(p)).dx).toList();
      expect(xs, orderedEquals([...xs]..sort()));

      await tester.tap(find.text('Escolher esta categoria'));
      await tester.pumpAndSettle();
      expect(results.single?.choice, PosterCategoryChoice.toggle);
      expect(results.single?.category.id, 'fem');
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('"Grupos e jogos" fecha e avisa', (tester) async {
      final results = await _openSheet(tester, freeCategory);
      await tester.tap(find.text('Grupos e jogos'));
      await tester.pumpAndSettle();
      expect(results.single?.choice, PosterCategoryChoice.open);
    });

    testWidgets('já marcada diz que é a escolhida, sem botão', (tester) async {
      await _openSheet(tester, femCategory(selected: true));
      expect(find.text('Categoria escolhida'), findsOneWidget);
      expect(find.text('Escolher esta categoria'), findsNothing);
    });

    testWidgets('bloqueada mostra o motivo no lugar do botão', (tester) async {
      await _openSheet(tester, blockedCategory);
      expect(find.text(blockedCategory.blockedMessage!), findsOneWidget);
      expect(find.text('Escolher esta categoria'), findsNothing);
    });

    testWidgets('fila e gratuita também se escolhem; nenhuma inscreve', (
      tester,
    ) async {
      for (final category in [bigCategory, freeCategory]) {
        await _openSheet(tester, category);
        expect(find.text('Escolher esta categoria'), findsOneWidget);
        expect(find.textContaining('Inscrever'), findsNothing);
        expect(find.textContaining('Entrar na fila'), findsNothing);
        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();
      }
    });
  });

  for (final env in posterEnvs) {
    testWidgets('folhas cabem e são legíveis: ${envName(env)}', (tester) async {
      for (final category in [
        femCategory(),
        femCategory(selected: true),
        bigCategory,
        blockedCategory,
      ]) {
        await _openSheet(tester, category, env: env);
        expectStateTonesLegible(tester, find.byType(BottomSheet));
        expectBrandTextLegible(tester, find.byType(BottomSheet));
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
      }

      await _openAny(
        tester,
        (context) => showPosterRegulationSheet(
          context,
          text:
              'Inscrição por dupla.\n\nFormato: grupos.\n\n\n${'Texto longo. ' * 200}',
        ),
        env: env,
      );
      expect(find.text('Regulamento'), findsOneWidget);
      expect(find.text('Inscrição por dupla.'), findsOneWidget);
      expect(find.text('Formato: grupos.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cartões legíveis: ${envName(env)}', (tester) async {
      await pumpPoster(
        tester,
        _rail(
          [femCategory(selected: true), ...worstCategories],
          onOpenAll: () {},
          hint: 'Você pode entrar em 5. A do seu nível vem primeiro.',
        ),
        env: env,
      );
      final rail = find.byType(PosterCategoryRail);
      expect(
        expectStateTonesLegible(tester, rail),
        containsAll(<Object>['Você pode jogar', 'Lista de espera', 'marca']),
      );
      expect(expectBrandTextLegible(tester, rail), contains('Sua categoria'));
      expect(tester.takeException(), isNull);
    });
  }
}
