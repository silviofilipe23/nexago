import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_panel.dart';

// Categorias de exemplo do desenho aprovado, já no formato que a tela recebe.

const goldAccent = Color(0xFFE3B341);
const goldInk = Colors.black;

const sharePodium = PodiumActionView(
  kind: PodiumActionKind.sharePodium,
  label: 'Compartilhar meu pódio',
);
const shareCampaign = PodiumActionView(
  kind: PodiumActionKind.shareCampaign,
  label: 'Compartilhar minha campanha',
);
const openBracket = PodiumActionView(
  kind: PodiumActionKind.openBracket,
  label: 'Ver a chave da categoria',
);

PodiumAthleteView athlete(String name) {
  final words = name.split(' ');
  return PodiumAthleteView(
    name: name,
    initials: words.first[0] + words.last[0],
  );
}

List<PodiumAthleteView> athletes(List<String> names) =>
    names.map(athlete).toList(growable: false);

/// Um degrau; [team] nulo = dupla ou atleta, chamado pelos nomes.
PodiumStepView step({
  required int place,
  required List<String> names,
  required String title,
  required String subtitle,
  String? team,
  String? prize,
  bool showsFinalScore = false,
  bool isViewer = false,
  PodiumCampaignView? campaign,
  String? profileLabel = 'Perfil da dupla',
}) => PodiumStepView(
  place: place,
  teamId: 'team-$place',
  nameLines: team == null ? names : [team],
  athletes: athletes(names),
  panelTitle: title,
  panelSubtitle: subtitle,
  semanticLabel: '$placeº lugar, ${team ?? names.join(' e ')}',
  prizeLabel: prize,
  showsFinalScore: showsFinalScore,
  isViewer: isViewer,
  campaign: campaign,
  profileTeamId: profileLabel == null ? null : 'team-$place',
  profileLabel: profileLabel,
);

/// Placar a partir dos pontos de cada set (vencedor, perdedor).
PodiumFinalScoreView finalScore({
  required String winner,
  required String loser,
  required List<(int, int)> sets,
}) {
  final won = sets.where((s) => s.$1 > s.$2).length;
  final single = sets.length == 1;
  final winnerTotal = '${single ? sets.first.$1 : won}';
  final loserTotal = '${single ? sets.first.$2 : sets.length - won}';
  return PodiumFinalScoreView(
    matchId: 'match-final',
    winner: PodiumFinalSideView(
      name: winner,
      total: winnerTotal,
      partials: [
        for (final s in sets)
          PodiumPartialView(text: '${s.$1}', won: s.$1 > s.$2),
      ],
    ),
    loser: PodiumFinalSideView(
      name: loser,
      total: loserTotal,
      partials: [
        for (final s in sets)
          PodiumPartialView(text: '${s.$2}', won: s.$2 > s.$1),
      ],
    ),
    semanticLabel: 'Placar da final: $winner $winnerTotal, $loser $loserTotal.',
  );
}

const championCampaign = PodiumCampaignView(
  summary: '5 jogos, 5 vitórias',
  stages: [
    PodiumCampaignStageView(
      score: '2V 0D',
      label: 'Grupo B',
      outcome: '1º do grupo',
    ),
    PodiumCampaignStageView(
      score: '21-14',
      label: 'Quartas',
      outcome: 'venceu',
      matchId: 'match-quartas',
    ),
    PodiumCampaignStageView(
      score: '21-19',
      label: 'Semifinal',
      outcome: 'venceu',
      matchId: 'match-semi',
    ),
    PodiumCampaignStageView(
      score: '2 × 1',
      label: 'Final',
      outcome: 'venceu',
      isDecisive: true,
      matchId: 'match-final',
    ),
  ],
);

const runnerUpCampaign = PodiumCampaignView(
  summary: '5 jogos, 3 vitórias',
  stages: [
    PodiumCampaignStageView(
      score: '1V 1D',
      label: 'Grupo A',
      outcome: '2º do grupo',
    ),
    PodiumCampaignStageView(
      score: '21-17',
      label: 'Quartas',
      outcome: 'venceu',
      matchId: 'match-quartas-2',
    ),
    PodiumCampaignStageView(
      score: '22-20',
      label: 'Semifinal',
      outcome: 'venceu',
      matchId: 'match-semi-2',
    ),
    PodiumCampaignStageView(
      score: '1 × 2',
      label: 'Final',
      outcome: 'perdeu',
      isDecisive: true,
      matchId: 'match-final',
    ),
  ],
);

PodiumCampaignView thirdPlaceMatch({required bool won}) => PodiumCampaignView(
  summary: won ? '4 jogos, 3 vitórias' : '4 jogos, 2 vitórias',
  stages: [
    const PodiumCampaignStageView(
      score: '17-21',
      label: 'Semifinal',
      outcome: 'perdeu',
      matchId: 'match-semi-3',
    ),
    PodiumCampaignStageView(
      score: won ? '21-18' : '18-21',
      label: 'Disputa de 3º',
      outcome: won ? 'venceu' : 'perdeu',
      isDecisive: true,
      matchId: 'match-third',
    ),
  ],
);

final femCategory = PodiumCategoryView(
  categoryId: 'fem',
  categoryName: 'Feminino Iniciante',
  stage: PodiumCategoryStage.decided,
  railStatus: 'Você, 2º lugar',
  isViewerHighlighted: true,
  initialPlace: 2,
  action: sharePodium,
  award: const PodiumAwardView(
    athleteName: 'Dani Farias',
    caption: 'Melhor jogadora, eleita por votação',
  ),
  finalScore: finalScore(
    winner: 'Carol Nunes e Dani Farias',
    loser: 'Bia Rocha e Lu Prado',
    sets: const [(21, 18), (17, 21), (15, 12)],
  ),
  steps: [
    step(
      place: 1,
      names: const ['Carol Nunes', 'Dani Farias'],
      title: 'Campeãs',
      subtitle: '1º entre 12 duplas',
      prize: 'R\$ 900',
      showsFinalScore: true,
      campaign: championCampaign,
    ),
    step(
      place: 2,
      names: const ['Bia Rocha', 'Lu Prado'],
      title: 'Você foi vice-campeã',
      subtitle: '2º entre 12 duplas',
      prize: 'R\$ 450',
      showsFinalScore: true,
      isViewer: true,
      campaign: runnerUpCampaign,
    ),
    step(
      place: 3,
      names: const ['Tati Melo', 'Nina Costa'],
      title: '3º lugar',
      subtitle: 'Entre 12 duplas',
      prize: 'R\$ 150',
      campaign: thirdPlaceMatch(won: true),
    ),
  ],
);

final mascCategory = PodiumCategoryView(
  categoryId: 'masc',
  categoryName: 'Masculino Intermediário',
  stage: PodiumCategoryStage.decided,
  railStatus: '14 duplas',
  action: openBracket,
  finalScore: finalScore(
    winner: 'Léo Antunes e Caio Braga',
    loser: 'Davi Reis e Igor Sales',
    sets: const [(21, 16), (21, 19)],
  ),
  steps: [
    step(
      place: 1,
      names: const ['Léo Antunes', 'Caio Braga'],
      title: 'Campeões',
      subtitle: '14 duplas, sem disputa de 3º lugar',
      prize: 'R\$ 1.800',
      showsFinalScore: true,
    ),
    step(
      place: 2,
      names: const ['Davi Reis', 'Igor Sales'],
      title: 'Vice-campeões',
      subtitle: '14 duplas, sem disputa de 3º lugar',
      prize: 'R\$ 900',
      showsFinalScore: true,
    ),
  ],
);

final mistoCategory = PodiumCategoryView(
  categoryId: 'misto',
  categoryName: 'Misto Livre',
  stage: PodiumCategoryStage.awaitingFinal,
  railStatus: 'Falta a final',
  action: openBracket,
  pendingTitle: 'Falta jogar a final',
  pendingPanelTitle: 'Duas duplas na final',
  pendingMessage: 'O pódio sobe aqui quando o resultado sair.',
  finalists: [
    PodiumFinalistView(
      teamId: 'f1',
      nameLines: const ['Rafa Lima', 'Ju Paes'],
      athletes: athletes(const ['Rafa Lima', 'Ju Paes']),
      semanticLabel: 'Finalista, Rafa Lima e Ju Paes',
    ),
    PodiumFinalistView(
      teamId: 'f2',
      nameLines: const ['Gabi Torres', 'Enzo Vidal'],
      athletes: athletes(const ['Gabi Torres', 'Enzo Vidal']),
      semanticLabel: 'Finalista, Gabi Torres e Enzo Vidal',
    ),
  ],
);

/// Final por jogar entre duas equipes de [size] atletas.
PodiumCategoryView pendingTeams(int size, {String title = ''}) {
  const names = [
    ['Rafa Lima', 'Ju Paes', 'Davi Reis', 'Carol Nunes'],
    ['Caio Braga', 'Tati Melo', 'Gabi Torres', 'Vini Moura'],
  ];
  return PodiumCategoryView(
    categoryId: 'pendente-$size',
    categoryName: 'Misto por equipes',
    stage: PodiumCategoryStage.awaitingFinal,
    railStatus: 'Falta a final',
    action: openBracket,
    pendingPanelTitle: title,
    finalists: [
      for (final (index, team) in names.indexed)
        PodiumFinalistView(
          teamId: 'e$index',
          nameLines: ['Equipe ${index + 1}'],
          athletes: athletes(team.take(size).toList()),
          semanticLabel: 'Finalista, Equipe ${index + 1}',
        ),
    ],
  );
}

final quartetoCategory = PodiumCategoryView(
  categoryId: 'quarteto',
  categoryName: 'Quarteto Misto 4x4',
  stage: PodiumCategoryStage.decided,
  railStatus: 'Você, 4º lugar',
  isViewerHighlighted: true,
  initialPlace: PodiumPanel.outsiderPlace,
  action: shareCampaign,
  finalScore: finalScore(
    winner: 'Sacadas do Cerrado',
    loser: 'Areia Movediça',
    sets: const [(21, 17), (21, 15)],
  ),
  outsider: PodiumOutsiderView(
    placeLabel: '4º',
    title: 'Você, com a Rede Furada',
    subtitle: 'Parou na disputa de 3º lugar',
    athlete: athlete('Enzo Vidal'),
    panelTitle: 'Você ficou em 4º',
    panelSubtitle: 'Rede Furada',
    campaign: thirdPlaceMatch(won: false),
    semanticLabel: '4º lugar, você, com a Rede Furada',
  ),
  steps: [
    step(
      place: 1,
      team: 'Sacadas do Cerrado',
      names: const ['Rafa Lima', 'Ju Paes', 'Davi Reis', 'Carol Nunes'],
      title: 'Campeões',
      subtitle: 'Sacadas do Cerrado',
      prize: 'R\$ 1.200',
      showsFinalScore: true,
      profileLabel: 'Perfil da equipe',
    ),
    step(
      place: 2,
      team: 'Areia Movediça',
      names: const ['Léo Antunes', 'Dani Farias', 'Igor Sales', 'Nina Costa'],
      title: 'Vice-campeões',
      subtitle: 'Areia Movediça',
      prize: 'R\$ 600',
      showsFinalScore: true,
      profileLabel: 'Perfil da equipe',
    ),
    step(
      place: 3,
      team: 'Bloqueio Duplo',
      names: const ['Caio Braga', 'Tati Melo', 'Gabi Torres', 'Vini Moura'],
      title: '3º lugar',
      subtitle: 'Bloqueio Duplo',
      campaign: thirdPlaceMatch(won: true),
      profileLabel: 'Perfil da equipe',
    ),
  ],
);

final rainhaCategory = PodiumCategoryView(
  categoryId: 'rainha',
  categoryName: 'Rainha da Praia',
  stage: PodiumCategoryStage.decided,
  railStatus: '8 atletas',
  isIndividual: true,
  action: openBracket,
  note: 'Formato individual: na final, cada finalista joga com um parceiro.',
  steps: [
    for (final (index, name) in const [
      'Nina Costa',
      'Tati Melo',
      'Lu Prado',
    ].indexed)
      step(
        place: index + 1,
        names: [name],
        title: const ['Campeã', 'Vice-campeã', '3º lugar'][index],
        subtitle: '${index + 1}º entre 8 atletas',
        profileLabel: null,
      ),
  ],
);

/// Pior caso de largura: nomes compridos, prêmio alto e [sets] parciais.
PodiumCategoryView longCategory({
  List<(int, int)> sets = const [
    (21, 18),
    (17, 21),
    (21, 19),
    (24, 26),
    (15, 13),
  ],
}) => PodiumCategoryView(
  categoryId: 'longa',
  categoryName: 'Categoria Mista Intermediária Avançada 40+ do Cerrado',
  stage: PodiumCategoryStage.decided,
  railStatus: 'Você, 2º lugar',
  isViewerHighlighted: true,
  action: sharePodium,
  award: const PodiumAwardView(
    athleteName: 'Maria Aparecida Vasconcelos de Albuquerque',
    caption: 'Melhor jogadora da competição, eleita por votação dos atletas',
  ),
  finalScore: finalScore(
    winner: 'Maria Aparecida Vasconcelos e Wellington Albuquerque',
    loser: 'Bernardo Cavalcante e Francisca Montenegro',
    sets: sets,
  ),
  steps: [
    step(
      place: 1,
      names: const [
        'Maria Aparecida Vasconcelos',
        'Wellington Albuquerque',
        'Francisca Montenegro',
      ],
      title: 'Você foi vice-campeã invicta',
      subtitle: 'Associação Esportiva Recreativa Sacadas do Cerrado Goiano',
      prize: 'R\$ 128.450,00',
      showsFinalScore: true,
      campaign: const PodiumCampaignView(
        summary: '12 jogos, 11 vitórias, 1 empate técnico',
        stages: [
          PodiumCampaignStageView(
            score: '3V 0D',
            label: 'Grupo B',
            outcome: '1º do grupo',
          ),
          PodiumCampaignStageView(
            score: '21-14',
            label: 'Oitavas de final',
            outcome: 'venceu',
            matchId: 'm1',
          ),
          PodiumCampaignStageView(
            score: '21-19',
            label: 'Semifinal',
            outcome: 'venceu por W.O.',
            matchId: 'm2',
          ),
          PodiumCampaignStageView(
            score: '18-21',
            label: 'Disputa de 3º',
            outcome: 'perdeu',
            isDecisive: true,
            matchId: 'm3',
          ),
        ],
      ),
      profileLabel: 'Perfil da equipe',
    ),
  ],
);

final sampleCategories = [
  femCategory,
  mascCategory,
  mistoCategory,
  quartetoCategory,
  rainhaCategory,
];

/// Oito categorias: o trilho passa da tela dos dois lados.
final manyCategories = [
  ...sampleCategories,
  longCategory(),
  for (final (id, name) in const [
    ('fem-av', 'Feminino Avançado'),
    ('masc-av', 'Masculino Avançado'),
  ])
    PodiumCategoryView(
      categoryId: id,
      categoryName: name,
      stage: PodiumCategoryStage.open,
      railStatus: 'Em jogo',
      action: openBracket,
    ),
];

/// Tela de verdade: `MediaQuery` e superfície do mesmo tamanho.
void useScreen(WidgetTester tester, {double width = 390, double height = 844}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}

// Uma instância só: tema recriado a cada `pumpWidget` anima a troca de tema e
// esconde se o widget em teste anima ou não.
final _darkTheme = AppTheme.dark;
final _lightTheme = AppTheme.light;

/// O app em volta: tema e a escala de texto de 90%.
Widget podiumApp(
  Widget child, {
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: brightness == Brightness.dark ? _darkTheme : _lightTheme,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
    child: AppTextScale(child: child ?? const SizedBox.shrink()),
  ),
  home: Scaffold(body: child),
);

/// Sora e JetBrains Mono reais: a fonte de teste é bem mais larga e acusaria
/// estouro que não existe no aparelho. Chamar no `setUpAll`.
Future<void> loadPodiumFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  await Future.wait([sora.load(), mono.load()]);
}
