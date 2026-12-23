import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';

/// Apoio dos testes da folha do ranking e da folha "Como pontua": as visões do
/// contrato montadas à mão, com os dados fictícios do protótipo.

const _months = ['ago', 'set', 'out', 'nov', 'dez', 'jan'];
const _cutSpots = 8;
const _maxStagePoints = 500;

/// Colocação, pontos e se conta; nulo = sem pontos.
typedef _Result = (int, int, bool)?;

const List<(String, String, int, List<_Result>)> _femTeams = [
  (
    'Marina Prado',
    'Jú Sampaio',
    1900,
    [
      (1, 500, true), (2, 400, true), (1, 500, true), (3, 320, false), //
      (1, 500, true),
    ],
  ),
  (
    'Carol Dias',
    'Rafa Lemos',
    1800,
    [
      (2, 400, true), (1, 500, true), (3, 320, false), (1, 500, true), //
      (2, 400, true),
    ],
  ),
  (
    'Thaís Moura',
    'Gabi Nunes',
    1440,
    [
      (3, 320, true), (3, 320, true), (2, 400, true), (2, 400, true), //
      (4, 260, false),
    ],
  ),
  (
    'Lívia Castro',
    'Duda Reis',
    1040,
    [
      (4, 260, true), (5, 200, true), (4, 260, true), (5, 200, false), //
      (3, 320, true),
    ],
  ),
  (
    'Paula Viana',
    'Isa Torres',
    920,
    [
      (5, 200, true), (4, 260, true), (5, 200, true), (4, 260, true), //
      (5, 200, false),
    ],
  ),
  (
    'Nina Araújo',
    'Bel Franco',
    800,
    [
      (5, 200, true), (5, 200, true), (5, 200, true), null, (5, 200, true), //
    ],
  ),
  (
    'Cris Lopes',
    'Mel Barros',
    720,
    [
      (9, 120, true), (5, 200, true), (5, 200, true), (5, 200, true), //
      (9, 120, false),
    ],
  ),
  (
    'Aline Souza',
    'Teca Ramos',
    640,
    [
      (5, 200, true), (9, 120, true), (9, 120, true), (9, 120, false), //
      (5, 200, true),
    ],
  ),
  (
    'Bia Rezende',
    'Lara Couto',
    560,
    [
      (9, 120, true), null, (5, 200, true), (9, 120, true), (9, 120, true), //
    ],
  ),
  (
    'Vivi Mendes',
    'Sol Pires',
    480,
    [
      (9, 120, true), (9, 120, true), (9, 120, true), (9, 120, true), //
      (13, 60, false),
    ],
  ),
  (
    'Tati Rocha',
    'Lu Farias',
    420,
    [
      (13, 60, true), (9, 120, true), (13, 60, false), (9, 120, true), //
      (9, 120, true),
    ],
  ),
  (
    'Rê Campos',
    'Mari Leal',
    360,
    [
      null, (13, 60, true), (9, 120, true), (13, 60, true), (9, 120, true), //
    ],
  ),
  (
    'Débora Luz',
    'Kika Alves',
    180,
    [
      (13, 60, true), (13, 60, true), null, null, (13, 60, true), //
    ],
  ),
  (
    'Fê Guedes',
    'Jana Melo',
    120,
    [
      null, null, (13, 60, true), (13, 60, true), null, //
    ],
  ),
];

String _points(int value) => value < 1000
    ? '$value'
    : '${value ~/ 1000}.${(value % 1000).toString().padLeft(3, '0')}';

LeagueSeasonResultKind _kindOf(_Result result) => switch (result) {
  null => LeagueSeasonResultKind.missed,
  (_, _, true) => LeagueSeasonResultKind.counted,
  (_, _, false) => LeagueSeasonResultKind.discarded,
};

List<LeagueSeasonBar> _barsOf(List<_Result> results) => [
  for (final result in results)
    LeagueSeasonBar(
      kind: _kindOf(result),
      fraction: (result?.$2 ?? 0) / _maxStagePoints,
    ),
  const LeagueSeasonBar(kind: LeagueSeasonResultKind.pending),
];

List<LeagueSeasonCampaignCell> _campaignOf(List<_Result> results) => [
  for (final (index, result) in results.indexed)
    LeagueSeasonCampaignCell(
      kind: _kindOf(result),
      caption: _months[index],
      placeLabel: result == null ? '–' : '${result.$1}º',
      pointsLabel: result == null ? 'sem pts' : _points(result.$2),
      pageIndex: index,
      semanticLabel: 'Etapa ${index + 1}. Ir para a etapa',
    ),
  const LeagueSeasonCampaignCell(
    kind: LeagueSeasonResultKind.pending,
    caption: 'jan',
    placeLabel: '–',
    pointsLabel: 'aberta',
    pageIndex: 5,
    semanticLabel: 'Etapa 6: inscrições abertas. Ir para a etapa',
  ),
];

String _summaryOf(int index) => switch (index) {
  0 => 'Fez 2.220 pts. Descartou 320 da Etapa 4.',
  8 => 'Os 4 resultados contam. 80 pts atrás da zona da Grande Final.',
  _ => 'Resumo da dupla ${index + 1}.',
};

/// 14 duplas, Bia em 9º (fora do corte).
LeagueSeasonBoard femTeamsBoard({bool hasViewer = true}) => LeagueSeasonBoard(
  cutAfterIndex: _cutSpots - 1,
  cutLabel: 'Até aqui, Grande Final',
  rows: [
    for (final (index, (a, b, total, results)) in _femTeams.indexed)
      LeagueSeasonRow(
        id: 'fi-${index + 1}',
        rankLabel: '${index + 1}º',
        nameLines: [hasViewer && index == 8 ? '$a (você)' : a, b],
        pointsLabel: _points(total),
        bars: _barsOf(results),
        campaign: _campaignOf(results),
        summary: _summaryOf(index),
        profileKind: LeagueSeasonProfileKind.team,
        profileLabel: 'Perfil da dupla',
        semanticLabel: '${index + 1}º, $a e $b, ${_points(total)} pts',
        isViewer: hasViewer && index == 8,
        isOutsideCut: index >= _cutSpots,
      ),
  ],
);

/// 28 atletas, Bia em 17º, sem corte.
LeagueSeasonBoard femAthletesBoard({bool hasViewer = true}) {
  final athletes = [
    for (final (a, b, total, results) in _femTeams) ...[
      (a, b, total, results),
      (b, a, total, results),
    ],
  ];
  return LeagueSeasonBoard(
    rows: [
      for (final (index, (name, partner, total, results)) in athletes.indexed)
        LeagueSeasonRow(
          id: 'at-${index + 1}',
          rankLabel: '${index + 1}º',
          nameLines: [
            hasViewer && index == 16 ? '$name (você)' : name,
            'com $partner',
          ],
          pointsLabel: _points(total),
          bars: _barsOf(results),
          campaign: _campaignOf(results),
          summary: 'Pontos feitos com $partner.',
          profileKind: LeagueSeasonProfileKind.athlete,
          profileLabel: 'Perfil de ${name.split(' ').first}',
          semanticLabel: '${index + 1}º, $name, ${_points(total)} pts',
          isViewer: hasViewer && index == 16,
        ),
    ],
  );
}

const emptyMessage =
    'Ninguém pontuou nesta categoria ainda. O ranking aparece depois da '
    'primeira etapa jogada.';

LeagueSeasonCategory femCategory({bool hasViewer = true}) =>
    LeagueSeasonCategory(
      id: 'fi',
      name: 'Feminino Intermediário',
      progressNote: 'Após 5 de 6 etapas.',
      barsNote: 'Barra vazada: descartada.',
      isViewerCategory: hasViewer,
      teams: femTeamsBoard(hasViewer: hasViewer),
      athletes: femAthletesBoard(hasViewer: hasViewer),
    );

LeagueSeasonCategory _emptyCategory(String id, String name) =>
    LeagueSeasonCategory(
      id: id,
      name: name,
      progressNote: 'Após 5 de 6 etapas.',
      barsNote: 'Barra vazada: descartada.',
      teams: const LeagueSeasonBoard(emptyMessage: emptyMessage),
      athletes: const LeagueSeasonBoard(emptyMessage: emptyMessage),
    );

final allCategories = [
  femCategory(),
  _emptyCategory('mo', 'Masculino Open'),
  _emptyCategory('mi', 'Masculino Intermediário'),
  _emptyCategory('fo', 'Feminino Open'),
  _emptyCategory('mx', 'Misto'),
];

const viewerStrip = LeagueSeasonStrip(
  rankLabel: '9º',
  eyebrow: 'Ranking · Feminino Intermediário',
  title: 'Você, 560 pts',
  status: 'fora da final',
  statusTone: SpotlightTone.pending,
  semanticLabel: 'Abrir o ranking. Você está em 9º, com 560 pts',
);

const visitorStrip = LeagueSeasonStrip(
  rankLabel: '1º',
  eyebrow: 'Ranking · Feminino Intermediário',
  title: 'Marina e Jú, 1.900 pts',
  semanticLabel: 'Abrir o ranking. Líder: Marina Prado e Jú Sampaio',
);

const viewerRules = LeagueSeasonRules(
  title: 'Valem os 4 melhores de 6',
  body:
      'Cada etapa dá pontos pela colocação da dupla. A partir do 5º resultado, '
      'o pior sai da conta.',
  exampleBars: [
    LeagueSeasonRuleBar(
      kind: LeagueSeasonResultKind.counted,
      caption: 'ago',
      pointsLabel: '500',
      fraction: 1,
    ),
    LeagueSeasonRuleBar(
      kind: LeagueSeasonResultKind.missed,
      caption: 'set',
      pointsLabel: 'sem pts',
    ),
    LeagueSeasonRuleBar(
      kind: LeagueSeasonResultKind.counted,
      caption: 'out',
      pointsLabel: '200',
      fraction: 0.4,
    ),
    LeagueSeasonRuleBar(
      kind: LeagueSeasonResultKind.discarded,
      caption: 'nov',
      pointsLabel: '320',
      fraction: 0.64,
    ),
    LeagueSeasonRuleBar(
      kind: LeagueSeasonResultKind.counted,
      caption: 'dez',
      pointsLabel: '120',
      fraction: 0.24,
    ),
    LeagueSeasonRuleBar(
      kind: LeagueSeasonResultKind.pending,
      caption: 'jan',
      pointsLabel: '?',
    ),
  ],
  exampleSum: 'Você: 120 + 200 + 120 + 120 = 560 pts',
  finalTitle: 'As 8 primeiras vão à Grande Final',
  finalBody: 'Em março, 8 duplas de cada categoria.',
  finalSpots: 8,
  regulation:
      'Circuito de vôlei de praia em duplas, com seis etapas entre agosto e '
      'janeiro.\n\nA dupla pontua junta: trocar de parceiro abre uma nova '
      'pontuação.',
  organizerName: 'Areia Viva Eventos',
  organizerId: 'org-1',
  organizerCaption: 'Organiza a liga · Goiânia, GO',
);

LeagueSeasonView seasonView({
  List<LeagueSeasonCategory>? categories,
  String viewerCategoryId = 'fi',
  LeagueSeasonStrip strip = viewerStrip,
}) => LeagueSeasonView(
  leagueId: 'circuito-areia-viva',
  title: 'Circuito Areia Viva',
  subtitle: 'Temporada 2026/27 · Goiânia, GO',
  sport: 'beach_volleyball',
  pages: const [],
  marks: const [],
  initialPageIndex: 5,
  categories: categories ?? allCategories,
  viewerCategoryId: viewerCategoryId,
  strip: strip,
  rules: viewerRules,
  shareText: '',
);

/// Sora real: a fonte de teste é bem mais larga e acusaria estouro que não
/// existe no aparelho. Chamar no `setUpAll`.
Future<void> loadSeasonRankFonts() async {
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  await sora.load();
}

/// O app em volta de [child], numa tela de [size].
Future<void> pumpSeason(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool disableAnimations = false,
  double pixelRatio = 1,
}) async {
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = size * pixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: child ?? const SizedBox.shrink(),
      ),
      home: Scaffold(body: child),
    ),
  );
  await tester.pumpAndSettle();
}
