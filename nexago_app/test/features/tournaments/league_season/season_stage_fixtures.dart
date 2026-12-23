import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_pager.dart';

/// Visões da liga montadas à mão com os dados fictícios do protótipo.

Future<void> loadSeasonFonts() async {
  final fonts = {
    'Sora': 'assets/fonts/Sora/Sora-Variable.ttf',
    'JetBrains Mono': 'assets/fonts/JetBrainsMono/JetBrainsMono-Bold.ttf',
    'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
  };
  await Future.wait([
    for (final MapEntry(key: family, value: asset) in fonts.entries)
      (FontLoader(family)..addFont(rootBundle.load(asset))).load(),
  ]);
}

const sport = 'beachVolleyball';

LeagueSeasonMark markOf(
  LeagueSeasonMarkKind kind,
  String caption, {
  String label = '',
  String? semanticLabel,
}) => LeagueSeasonMark(
  kind: kind,
  caption: caption,
  label: label,
  semanticLabel: semanticLabel ?? 'Etapa de $caption',
);

final viewerMarks = [
  markOf(LeagueSeasonMarkKind.doneWithResult, 'ago', label: '9º'),
  markOf(LeagueSeasonMarkKind.doneMissed, 'set'),
  markOf(LeagueSeasonMarkKind.doneWithResult, 'out', label: '5º'),
  markOf(LeagueSeasonMarkKind.doneWithResult, 'nov', label: '9º'),
  markOf(LeagueSeasonMarkKind.doneWithResult, 'dez', label: '9º'),
  markOf(LeagueSeasonMarkKind.open, 'jan', label: 'E6'),
  markOf(LeagueSeasonMarkKind.grandFinal, 'mar'),
];

final visitorMarks = [
  for (final month in ['ago', 'set', 'out', 'nov', 'dez'])
    markOf(LeagueSeasonMarkKind.done, month),
  viewerMarks[5],
  viewerMarks[6],
];

const viewerStanding = LeagueStageStandingNote(
  strong: 'Você está 80\u00A0pts atrás da zona da Grande Final.',
  text:
      'Seu pior resultado que conta é 120\u00A0pts. Um melhor aqui entra no '
      'lugar dele.',
);

const visitorStanding = LeagueStageStandingNote(
  strong: 'Circuito de 6 etapas.',
  text:
      'Valem os 4 melhores resultados da dupla. As 8 primeiras vão à Grande '
      'Final em março.',
);

LeagueStageOpenPage openPage({
  LeagueStageHeadline headline = const LeagueStageHeadline(
    lead: 'Faltam',
    value: '24',
    unit: 'dias',
  ),
  LeagueStageStandingNote? standing = viewerStanding,
  String statusLabel = 'Inscrições abertas',
  SpotlightTone statusTone = SpotlightTone.win,
  bool statusPulses = false,
  List<LeagueStageTournamentLink> otherTournaments = const [],
}) => LeagueStageOpenPage(
  stageId: 'e6',
  stageLabel: 'Etapa 6',
  tournamentId: 't6',
  tournamentName: 'Open de Verão Areia Viva',
  statusLabel: statusLabel,
  statusTone: statusTone,
  statusPulses: statusPulses,
  headline: headline,
  dateLine: '16 e 17 jan 2027, sáb e dom',
  placeLine: 'Arena Areia Viva, Goiânia',
  sport: sport,
  standing: standing,
  otherTournaments: otherTournaments,
);

const registerAction = LeagueStageAction(
  kind: LeagueStageActionKind.register,
  label: 'Inscrever-se na Etapa 6',
  categoryId: 'fi',
);

LeagueStageCategoryOffer categoryOffer({
  String name = 'Feminino Intermediário',
  int enrolled = 9,
  int total = 12,
  String spotsLabel = 'Sobram 3 vagas',
  String? spotsCounter = '9/12 duplas',
  SpotlightTone tone = SpotlightTone.pending,
  String? blockedMessage,
}) => LeagueStageCategoryOffer(
  categoryName: name,
  priceLabel: 'R\$\u00A0180',
  priceCaption: 'por dupla',
  deadlineLabel: 'até qui 14 jan, 23:59',
  spotsLabel: spotsLabel,
  spotsCounter: spotsCounter,
  enrolled: enrolled,
  total: total,
  tone: tone,
  blockedMessage: blockedMessage,
);

final viewerOffer = LeagueStageOfferView(
  action: registerAction,
  category: categoryOffer(),
);

final visitorOffer = LeagueStageOfferView(
  action: registerAction,
  category: categoryOffer(
    name: 'Masculino Intermediário',
    enrolled: 11,
    total: 16,
    spotsLabel: 'Sobram 5 vagas',
    spotsCounter: '11/16 duplas',
    tone: SpotlightTone.win,
  ),
);

LeagueStagePodiumStep stepOf(
  int place,
  List<String> names, {
  List<String>? initials,
}) => LeagueStagePodiumStep(
  place: place,
  placeLabel: '$placeº',
  teamId: 'team$place',
  nameLines: names,
  initials:
      initials ??
      [for (final n in names) n.split(' ').take(2).map((w) => w[0]).join()],
  semanticLabel: '$placeº lugar: ${names.join(' e ')}. Perfil da dupla',
);

final podiumSteps = [
  stepOf(2, ['Thaís Moura', 'Gabi Nunes']),
  stepOf(1, ['Marina Prado', 'Jú Sampaio']),
  stepOf(3, ['Carol Dias', 'Rafa Lemos']),
];

const countedResult = LeagueStageViewerResult(
  placeLabel: '5º',
  pointsLabel: '200\u00A0pts',
  counts: true,
  note: 'Conta para o ranking',
);

const missedNote = 'Sem pontos nesta etapa. Seus outros 4 resultados contam.';

LeagueStageFinishedPage finishedPage({
  LeagueStageViewerResult? result = countedResult,
  String? missed,
  String? enrolled,
  List<LeagueStagePodiumStep>? podium,
  String tournamentId = 't3',
  String dateTitle = '10 e 11 out',
}) => LeagueStageFinishedPage(
  stageId: 'e3',
  stageLabel: 'Etapa 3',
  tournamentId: tournamentId,
  tournamentName: 'Open Pé na Areia',
  dateLine: '10 e 11 out 2026, sáb e dom',
  dateTitle: dateTitle,
  placeLine: 'Arena Pé na Areia, Aparecida de Goiânia',
  sport: sport,
  viewerResult: result,
  missedNote: missed,
  enrolledLabel: enrolled,
  podiumCategoryName: 'Feminino Intermediário',
  podium: podium ?? podiumSteps,
  scoredLabel: '13 duplas pontuaram',
);

const plannedPage = LeagueStagePlannedPage(
  stageLabel: 'Etapa 6',
  title: 'Etapa de Verão',
  dateLine: 'Janeiro de 2027',
  message:
      'O torneio desta etapa ainda não foi publicado. Ele aparece aqui quando '
      'as inscrições abrirem.',
  standing: viewerStanding,
);

const _seatNames = [
  'Marina e Jú',
  'Carol e Rafa',
  'Thaís e Gabi',
  'Lívia e Duda',
  'Paula e Isa',
  'Nina e Bel',
  'Cris e Mel',
  'Aline e Teca',
];

LeagueFinalPage finalPage({
  int seats = 8,
  int? viewerSeat,
  LeagueFinalStanding? standing = const LeagueFinalStanding(
    rankLabel: '9º',
    title: 'Sua dupla, 560\u00A0pts',
    note: 'Fora por 80\u00A0pts. Falta a Etapa 6.',
    tone: SpotlightTone.pending,
    semanticLabel: 'Ver o ranking completo. 9º, sua dupla, 560 pts',
  ),
  String? emptyMessage,
  String tournamentId = '',
}) => LeagueFinalPage(
  tournamentId: tournamentId,
  title: 'Grande Final',
  subtitle: 'Em março · 8 duplas por categoria',
  insideTitle: 'Dentro hoje no Feminino Intermediário',
  cutLabel: seats == 0 ? 'Vagas abertas' : 'Corte hoje: 640\u00A0pts',
  seats: [
    for (var i = 0; i < seats; i++)
      LeagueFinalSeat(
        rankLabel: '${i + 1}º',
        name: _seatNames[i % _seatNames.length],
        isViewer: i == viewerSeat,
        semanticLabel: '${i + 1}º, ${_seatNames[i % _seatNames.length]}',
      ),
  ],
  standing: standing,
  emptyMessage: emptyMessage,
);

/// Guarda os toques das páginas, na ordem.
class SeasonTaps {
  final List<String> log = [];

  SeasonPagerCallbacks get callbacks => SeasonPagerCallbacks(
    onStageAction: (page, action) =>
        log.add('action:${page.tournamentId}:${action.kind.name}'),
    onOpenTournament: (id) => log.add('tournament:$id'),
    onOpenPodium: (id) => log.add('podium:$id'),
    onOpenTeam: (id) => log.add('team:$id'),
    onOpenRanking: () => log.add('ranking'),
  );
}

/// Casca com o tema do app no tamanho do aparelho.
Future<void> pumpSeason(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool disableAnimations = true,
  EdgeInsets viewPadding = EdgeInsets.zero,
  double pixelRatio = 1,
}) async {
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = size * pixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      themeAnimationDuration: Duration.zero,
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          devicePixelRatio: pixelRatio,
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
          viewPadding: viewPadding,
          padding: viewPadding,
        ),
        child: Scaffold(body: child),
      ),
    ),
  );
  await tester.pump();
}

PageController seasonController({int initialPage = 0, double width = 390}) {
  final controller = PageController(
    initialPage: initialPage,
    viewportFraction: SeasonPager.viewportFractionFor(width),
  );
  addTearDown(controller.dispose);
  return controller;
}

SeasonPager pagerOf(
  List<LeagueSeasonPage> pages, {
  required PageController controller,
  required SeasonTaps taps,
  Map<String, LeagueStageOfferView>? offers,
  ValueChanged<int>? onPageChanged,
  double bottomInset = 96,
}) => SeasonPager(
  pages: pages,
  controller: controller,
  onPageChanged: onPageChanged ?? (_) {},
  offers: offers ?? {'t6': viewerOffer},
  bottomInset: bottomInset,
  callbacks: taps.callbacks,
  sport: sport,
);

/// Monta o carrossel com uma página só, na área que ele tem no aparelho, e
/// devolve os toques.
Future<SeasonTaps> pumpPage(
  WidgetTester tester,
  LeagueSeasonPage page, {
  Map<String, LeagueStageOfferView>? offers,
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.dark,
  double textScale = 1,
}) async {
  const topArea = 134.0;
  final taps = SeasonTaps();
  await pumpSeason(
    tester,
    Padding(
      padding: const EdgeInsets.only(top: topArea),
      child: pagerOf(
        [page],
        controller: seasonController(width: size.width),
        taps: taps,
        offers: offers,
      ),
    ),
    size: size,
    brightness: brightness,
    textScale: textScale,
  );
  return taps;
}

/// O menor alvo de toque aceito em todos os botões da tela.
void expectTapTargets(WidgetTester tester, Iterable<String> labels) {
  for (final label in labels) {
    final size = tester.getSize(find.bySemanticsLabel(label));
    expect(size.width, greaterThanOrEqualTo(44), reason: label);
    expect(size.height, greaterThanOrEqualTo(44), reason: label);
  }
}
