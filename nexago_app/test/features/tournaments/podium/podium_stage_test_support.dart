import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_stage.dart';

/// Apoio dos testes do palco do pódio: fontes reais, casca com a largura do
/// aparelho e as categorias de exemplo (nomes fictícios).

Future<void> loadPodiumFonts() async {
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono')
    ..addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-Bold.ttf'),
    );
  await Future.wait([sora.load(), mono.load()]);
}

const bracketAction = PodiumActionView(
  kind: PodiumActionKind.openBracket,
  label: 'Ver a chave da categoria',
);

const outsiderCampaign = PodiumCampaignView(
  summary: '',
  stages: [
    PodiumCampaignStageView(score: '15-21', label: 'Semi', outcome: 'perdeu'),
    PodiumCampaignStageView(
      score: '18-21',
      label: 'Disputa de 3º',
      outcome: 'perdeu',
      isDecisive: true,
    ),
  ],
);

PodiumAthleteView athlete(String name, {bool isViewer = false}) {
  final words = name.split(' ');
  return PodiumAthleteView(
    name: name,
    initials: '${words.first[0]}${words.last[0]}',
    isViewer: isViewer,
  );
}

/// Um degrau; sem [team], os nomes dos atletas vão um por linha.
PodiumStepView stepOf(
  int place,
  List<String> names, {
  String? team,
  bool isViewer = false,
}) => PodiumStepView(
  place: place,
  teamId: 't$place',
  nameLines: team == null ? names : [team],
  athletes: [for (final name in names) athlete(name)],
  isViewer: isViewer,
  panelTitle: '',
  panelSubtitle: '',
  semanticLabel: '$placeº lugar, ${team ?? names.join(' e ')}',
);

PodiumCategoryView categoryOf(
  String id,
  List<PodiumStepView> steps, {
  bool isIndividual = false,
  PodiumOutsiderView? outsider,
}) => PodiumCategoryView(
  categoryId: id,
  categoryName: id,
  stage: PodiumCategoryStage.decided,
  railStatus: '',
  action: bracketAction,
  isIndividual: isIndividual,
  steps: steps,
  outsider: outsider,
);

final feminino = categoryOf('feminino', [
  stepOf(1, ['Carol Nunes', 'Dani Farias']),
  stepOf(2, ['Bia Rocha', 'Lu Prado'], isViewer: true),
  stepOf(3, ['Tati Melo', 'Nina Costa']),
]);

final masculino = categoryOf('masculino', [
  stepOf(1, ['Léo Antunes', 'Caio Braga']),
  stepOf(2, ['Davi Reis', 'Igor Sales']),
]);

PodiumOutsiderView outsiderOf({
  PodiumCampaignView? campaign = outsiderCampaign,
  String? placeLabel = '4º',
  String title = 'Você, com a Rede Furada',
}) => PodiumOutsiderView(
  placeLabel: placeLabel,
  title: title,
  subtitle: 'Parou na disputa de 3º lugar',
  athlete: athlete('Enzo Vidal', isViewer: true),
  campaign: campaign,
  semanticLabel: 'Você ficou em 4º lugar com a Rede Furada',
);

final quarteto = categoryOf('quarteto', [
  stepOf(1, [
    'Rafa Lima',
    'Ju Paes',
    'Davi Reis',
    'Carol Nunes',
  ], team: 'Sacadas do Cerrado'),
  stepOf(2, [
    'Léo Antunes',
    'Dani Farias',
    'Igor Sales',
    'Nina Costa',
  ], team: 'Areia Movediça'),
  stepOf(3, [
    'Caio Braga',
    'Tati Melo',
    'Gabi Torres',
    'Vini Moura',
  ], team: 'Bloqueio Duplo'),
], outsider: outsiderOf());

final trio = categoryOf('trio', [
  stepOf(1, ['Rafa Lima', 'Ju Paes', 'Davi Reis'], team: 'Sacadas do Cerrado'),
  stepOf(2, ['Léo Antunes', 'Dani Farias', 'Igor Sales'], team: 'Areia Fina'),
  stepOf(3, ['Caio Braga', 'Tati Melo', 'Gabi Torres'], team: 'Bloqueio'),
]);

final rainha = categoryOf('rainha', [
  stepOf(1, ['Nina Costa']),
  stepOf(2, ['Tati Melo']),
  stepOf(3, ['Lu Prado']),
], isIndividual: true);

/// Pior caso: seis nomes de duas linhas e a logada no degrau mais alto.
final nomesLongos = categoryOf('longos', [
  stepOf(1, [
    'Maria Carolina Albuquerque de Vasconcelos',
    'Daniela Farias Montenegro',
  ], isViewer: true),
  stepOf(2, ['Ana Beatriz Rocha Cavalcanti', 'Luciana Prado Bittencourt']),
  stepOf(3, ['Tatiana Vasconcelos Melo', 'Nina Costa Figueiredo']),
]);

PodiumFinalistView finalistOf(
  String id,
  List<String> names, {
  bool isViewer = false,
  String? profileTeamId,
}) => PodiumFinalistView(
  teamId: id,
  nameLines: names,
  athletes: [for (final name in names) athlete(name)],
  isViewer: isViewer,
  profileTeamId: profileTeamId,
  semanticLabel: 'Finalistas ${names.join(' e ')}',
);

PodiumCategoryView pendingOf(List<PodiumFinalistView> finalists) =>
    PodiumCategoryView(
      categoryId: 'misto',
      categoryName: 'Misto Livre',
      stage: finalists.isEmpty
          ? PodiumCategoryStage.open
          : PodiumCategoryStage.awaitingFinal,
      railStatus: 'Falta a final',
      action: bracketAction,
      finalists: finalists,
      pendingTitle: finalists.isEmpty
          ? 'Pódio em aberto'
          : 'Falta jogar a final',
      pendingMessage: 'O pódio sobe aqui quando o resultado sair.',
    );

final misto = pendingOf([
  finalistOf('f1', ['Rafa Lima', 'Ju Paes'], profileTeamId: 'p1'),
  finalistOf('f2', ['Gabi Torres', 'Enzo Vidal'], isViewer: true),
]);

final aberta = pendingOf(const []);

/// Altura que a montagem dá ao palco em cada ponto do encolhimento.
double stageHeightAt(PodiumCategoryView category, double collapse) {
  final full = PodiumStage.expandedHeightOf(category);
  return full + (PodiumStage.collapsedHeight - full) * collapse;
}

Future<void> pumpPodium(
  WidgetTester tester,
  Widget child, {
  double width = 390,
  ThemeData? theme,
  double textScale = 1,
  bool disableAnimations = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      themeAnimationDuration: Duration.zero,
      theme: theme ?? AppTheme.dark,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 844),
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(
          body: Align(alignment: Alignment.topCenter, child: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> pumpStage(
  WidgetTester tester,
  PodiumCategoryView category, {
  int selected = 1,
  double collapse = 0,
  double width = 390,
  ThemeData? theme,
  double textScale = 1,
  bool disableAnimations = true,
  ValueChanged<int>? onSelectPlace,
  ValueChanged<PodiumFinalistView>? onOpenFinalist,
}) => pumpPodium(
  tester,
  SizedBox(
    height: stageHeightAt(category, collapse),
    child: PodiumStage(
      category: category,
      selectedPlace: selected,
      collapse: collapse,
      onSelectPlace: onSelectPlace ?? (_) {},
      onOpenFinalist: onOpenFinalist,
    ),
  ),
  width: width,
  theme: theme,
  textScale: textScale,
  disableAnimations: disableAnimations,
);
