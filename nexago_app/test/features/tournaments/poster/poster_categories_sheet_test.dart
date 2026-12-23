// A folha "Ver todas" na página inteira: grupos, filtro, escolha e detalhes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_action_bar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_marks.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_pick_tile.dart';

import '../../../core/theme/state_tone_contrast.dart';
import 'before_poster_support.dart' show envName, loadPosterFonts, posterEnvs;
import 'tournament_detail_page_support.dart';
import 'tournament_poster_test_support.dart';

/// Uma no fim das vagas e uma lotada, com fila.
const _enrollment = {'int-m': 14, 'ava-m': 16, 'open-m': 10, 'mix': 8};

/// As oito do protótipo, na ordem do organizador.
List<TournamentCategoryOffer> _eightOffers() => [
  _offer('ini-m', 'Iniciante Masculino', 'male', 'iniciante_2', eventAt(8)),
  _offer('ini-f', 'Iniciante Feminino', 'female', 'iniciante_2', eventAt(8)),
  _offer(
    'int-m',
    'Intermediário Masculino',
    'male',
    'intermediario_2',
    eventAt(9, 30),
  ),
  _offer(
    'int-f',
    'Intermediário Feminino',
    'female',
    'intermediario_2',
    eventAt(11),
    closed: true,
  ),
  _offer('ava-m', 'Avançado Masculino', 'male', 'avancado_2', eventAt(13)),
  _offer('open-m', 'Open Masculino', 'male', 'open', eventAt(9, 0, 17)),
  _offer('open-f', 'Open Feminino', 'female', 'open', eventAt(9, 0, 17)),
  _offer('mix', 'Misto Livre', 'mixed', '', eventAt(14, 0, 17)),
];

TournamentCategoryOffer _offer(
  String id,
  String name,
  String gender,
  String level,
  DateTime startsAt, {
  bool closed = false,
}) => posterOffer(
  id: id,
  name: name,
  gender: gender,
  level: level,
  startsAt: startsAt,
  closed: closed,
  prizes: [posterPrize('1', 900)],
);

PageData _before() => PageData(
  tournament: pageTournament(posterTournament(offers: _eightOffers())),
  profile: posterProfile(gender: 'Masculino'),
  enrollment: _enrollment,
);

PageData _during() => PageData(
  tournament: pageTournament(
    posterTournament(
      offers: _eightOffers(),
      status: TournamentListingStatus.live,
      raw: 'live',
    ),
  ),
  now: eventAt(10, 40).toLocal(),
  profile: posterProfile(gender: 'Masculino'),
  enrollment: _enrollment,
  cards: [
    posterCard(
      'm1',
      a: 'rj',
      category: 'ini-m',
      status: TournamentMatchStatus.inProgress,
    ),
  ],
);

final _sheet = find.byType(BottomSheet);

Finder _inSheet(String text) =>
    find.descendant(of: _sheet, matching: find.text(text));

Finder _tile(String id) => find.byWidgetPredicate(
  (widget) => widget is PosterPickTile && widget.category.id == id,
);

Finder _inBar(String text) => find.descendant(
  of: find.byType(PosterActionBar),
  matching: find.text(text),
);

Future<PageHarness> _openAll(
  WidgetTester tester,
  PageData data, {
  ThemeData? theme,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final page = await pumpDetailPage(
    tester,
    data,
    theme: theme,
    size: size,
    textScale: textScale,
  );
  await tester.dragUntilVisible(
    find.text('Ver todas'),
    find.byType(CustomScrollView),
    const Offset(0, -200),
  );
  await tapOn(tester, find.text('Ver todas'));
  return page;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await loadPosterFonts();
  });

  testWidgets('título, grupos e as oito linhas sem rolar', (tester) async {
    await _openAll(tester, _before());

    expect(_inSheet('8 categorias'), findsOneWidget);
    final tops = [
      for (final title in [
        'Você pode jogar',
        'Fila de espera',
        'Não disponíveis para você',
      ])
        tester.getTopLeft(_inSheet(title)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.byType(PosterPickTile), findsNWidgets(8));
    for (final tile in find.byType(PosterPickTile).evaluate()) {
      final rect = tester.getRect(find.byWidget(tile.widget));
      expect(rect.height, greaterThanOrEqualTo(56));
      expect(rect.bottom, lessThanOrEqualTo(844));
    }
    expect(
      find.descendant(of: _sheet, matching: find.textContaining('Inscrever')),
      findsNothing,
    );
  });

  testWidgets('marcar fecha, leva o trilho ao cartão; de novo desmarca', (
    tester,
  ) async {
    await _openAll(tester, _before());
    await tester.tap(_tile('ava-m'));
    await settle(tester);

    expect(_sheet, findsNothing);
    expect(_inBar('Avançado Masculino'), findsOneWidget);
    final card = find.byWidgetPredicate(
      (w) => w is PosterCategoryCard && w.category.id == 'ava-m',
    );
    expect(tester.getRect(card).left, moreOrLessEquals(20, epsilon: 1));

    await tapOn(tester, find.text('Ver todas'));
    await tester.tap(_tile('ava-m'));
    await settle(tester);
    expect(_sheet, findsNothing);
    expect(_inBar('Inscrever minha dupla'), findsOneWidget);
  });

  testWidgets('bloqueada não tem círculo e abre os detalhes por cima', (
    tester,
  ) async {
    final page = await _openAll(tester, _before());
    expect(
      find.descendant(
        of: _tile('ini-m'),
        matching: find.byType(PosterPickMark),
      ),
      findsNothing,
    );
    await tester.tap(_tile('ini-m'));
    await settle(tester);
    expect(_sheet, findsNWidgets(2));
    expect(find.text('Escolher esta categoria'), findsNothing);

    await tester.tap(_inSheet('Grupos e jogos').last);
    await settle(tester);
    expect(_sheet, findsNothing);
    expect(locationOf(page), contains('ini-m'));
  });

  testWidgets('filtro mostra um gênero só e não encolhe a folha', (
    tester,
  ) async {
    await _openAll(tester, _before());
    final height = tester.getSize(_sheet).height;
    await tester.tap(_inSheet('Misto'));
    await settle(tester);

    expect(find.byType(PosterPickTile), findsOneWidget);
    expect(_tile('mix'), findsOneWidget);
    expect(_inSheet('Fila de espera'), findsNothing);
    expect(tester.getSize(_sheet).height, height);
  });

  testWidgets('a linha diz o que o toque faz', (tester) async {
    final semantics = tester.ensureSemantics();
    await _openAll(tester, _before());
    Finder label(Pattern pattern) =>
        find.descendant(of: _sheet, matching: find.bySemanticsLabel(pattern));
    expect(
      label(
        RegExp(
          r'^Intermediário Masculino, Do seu nível, .*Toque para escolher$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      label(
        RegExp(r'^Iniciante Masculino, Abaixo do seu nível, .*Ver detalhes$'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('no evento lista por horário e o toque abre a categoria', (
    tester,
  ) async {
    final page = await _openAll(tester, _during());
    expect(_inSheet('8 categorias'), findsOneWidget);
    expect(_inSheet('Ao vivo agora'), findsOneWidget);
    expect(_inSheet('Ainda hoje'), findsOneWidget);
    expect(_inSheet('Amanhã, domingo'), findsOneWidget);
    expect(
      find.descendant(of: _sheet, matching: find.byType(PosterPickMark)),
      findsNothing,
    );
    await tester.tap(_inSheet('Iniciante Masculino'));
    await settle(tester);
    expect(_sheet, findsNothing);
    expect(locationOf(page), contains('ini-m'));
  });

  for (final env in posterEnvs) {
    testWidgets('cabe e é legível: ${envName(env)}', (tester) async {
      for (final data in [_before(), _during()]) {
        await _openAll(
          tester,
          data,
          theme: env.theme,
          size: env.size,
          textScale: env.textScale,
        );
        expect(tester.takeException(), isNull);
        expectStateTonesLegible(tester, _sheet);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  }
}
