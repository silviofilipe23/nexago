import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_action_bar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_rail.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_cover.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_facts_block.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_prizes_section.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_teams_strip.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_top_bar.dart';

// Dados do protótipo aprovado.

const sampleHeader = PosterHeader(
  title: 'Open de Verão Areia Viva',
  sport: 'beachVolleyball',
  statusLabel: 'Inscrições abertas',
  statusTone: SpotlightTone.win,
  eyebrow: 'VÔLEI DE PRAIA',
);

const longHeader = PosterHeader(
  title: 'Campeonato Interestadual de Vôlei de Praia do Cerrado Goiano',
  sport: 'beachVolleyball',
  statusLabel: 'Inscrições encerradas',
  statusTone: SpotlightTone.muted,
  eyebrow: 'VÔLEI DE PRAIA · 2ª ETAPA',
  reviewBadge: '★ 4,6 · 23 avaliações',
  barSubtitle: 'Em andamento · 12 jogos ao vivo',
);

const sampleFacts = PosterFacts(
  dateTitle: '16 e 17 jan',
  dateSubtitle: 'sáb e dom, em 24 dias',
  placeTitle: 'Arena Areia Viva',
  placeSubtitle: 'Goiânia',
);

const longFacts = PosterFacts(
  dateTitle: '30 jan a 2 fev',
  dateSubtitle: 'sex, sáb, dom e seg, em 38 dias',
  placeTitle: 'Complexo Esportivo Municipal Jardim Atlântico Norte',
  placeSubtitle: 'São José do Vale do Rio Preto',
);

const sampleCapacity = PosterCapacity(
  label: '10 vagas restantes',
  counter: '38/48 duplas',
  fill: 38 / 48,
  note: 'Inscrições até qui 14 jan, 23:59',
);

const samplePrizeLines = [
  PosterPrizeLine(positionLabel: '1º', amountLabel: r'R$ 900', highlight: true),
  PosterPrizeLine(positionLabel: '2º', amountLabel: r'R$ 450'),
  PosterPrizeLine(positionLabel: '3º', amountLabel: r'R$ 150'),
];

PosterCategory femCategory({bool selected = false}) => PosterCategory(
  id: 'fem',
  name: 'Feminino Iniciante',
  kindLine: 'Dupla feminina · Grupos + mata-mata',
  priceLabel: r'R$ 120',
  priceCaption: 'por dupla',
  prizeLabel: r'R$ 1.500',
  spotsLabel: '4 vagas restantes',
  spotsCounter: '12/16',
  enrolled: 12,
  total: 16,
  chipLabel: 'Você pode jogar',
  chipTone: SpotlightTone.win,
  action: PosterCategoryAction.register,
  prizes: samplePrizeLines,
  selected: selected,
);

const mixCategory = PosterCategory(
  id: 'mix',
  name: 'Misto Livre',
  kindLine: 'Dupla mista · Eliminatória simples',
  priceLabel: r'R$ 120',
  priceCaption: 'por dupla',
  prizeLabel: r'R$ 1.500',
  spotsLabel: '4 vagas restantes',
  spotsCounter: '12/16',
  enrolled: 12,
  total: 16,
  chipLabel: 'Você pode jogar',
  chipTone: SpotlightTone.win,
  action: PosterCategoryAction.register,
  prizes: samplePrizeLines,
);

const blockedCategory = PosterCategory(
  id: 'masc',
  name: 'Masculino Intermediário',
  kindLine: 'Dupla masculina · Grupos + mata-mata',
  priceLabel: r'R$ 140',
  priceCaption: 'por dupla',
  prizeLabel: r'R$ 3.000',
  spotsLabel: '2 vagas restantes',
  spotsCounter: '14/16',
  enrolled: 14,
  total: 16,
  chipLabel: 'Só masculino',
  action: PosterCategoryAction.none,
  blockedMessage: 'Só duplas masculinas podem se inscrever nesta categoria.',
  prizes: samplePrizeLines,
);

const bigCategory = PosterCategory(
  id: 'big',
  name: 'Quarteto Misto Intermediário Avançado Sub-21 Veteranos',
  kindLine:
      'Equipe mista de quatro atletas · Dupla eliminatória com repescagem',
  priceLabel: r'R$ 1.480,50',
  priceCaption: 'por equipe',
  prizeLabel: r'R$ 125.000',
  spotsLabel: '3 vagas restantes',
  spotsCounter: '61/64',
  spotsTone: SpotlightTone.pending,
  enrolled: 61,
  total: 64,
  chipLabel: 'Lista de espera',
  chipTone: SpotlightTone.pending,
  action: PosterCategoryAction.waitlist,
);

/// Sem prêmio, de graça e sem capacidade definida.
const freeCategory = PosterCategory(
  id: 'free',
  name: 'Kids',
  kindLine: 'Individual',
  priceLabel: 'Gratuita',
  priceCaption: '',
  spotsLabel: 'Vagas a confirmar',
  action: PosterCategoryAction.register,
);

List<PosterCategory> sampleCategories({bool selected = false}) => [
  femCategory(selected: selected),
  mixCategory,
  blockedCategory,
];

const worstCategories = [
  bigCategory,
  freeCategory,
  blockedCategory,
  mixCategory,
  PosterCategory(
    id: 'mine',
    name: 'Feminino Avançado',
    kindLine: 'Dupla feminina',
    priceLabel: 'A confirmar',
    priceCaption: '',
    spotsLabel: 'Lotada',
    spotsCounter: '24/24',
    spotsTone: SpotlightTone.muted,
    enrolled: 24,
    total: 24,
    chipLabel: 'Sua categoria',
    chipTone: SpotlightTone.brand,
    action: PosterCategoryAction.viewRegistration,
    isMine: true,
  ),
  PosterCategory(
    id: 'one',
    name: 'Final única',
    kindLine: 'Dupla',
    priceLabel: r'R$ 80',
    priceCaption: 'por dupla',
    spotsLabel: 'Última vaga',
    spotsCounter: '0/1',
    total: 1,
    action: PosterCategoryAction.register,
  ),
  PosterCategory(
    id: 'closed',
    name: 'Masculino Livre',
    kindLine: 'Dupla masculina',
    priceLabel: r'R$ 120',
    priceCaption: 'por dupla',
    spotsLabel: '8 vagas restantes',
    chipLabel: 'Encerrada',
    enrolled: 8,
    total: 16,
    action: PosterCategoryAction.none,
  ),
];

PosterTeam _team(String id, String label, String full, List<String> initials) =>
    PosterTeam(
      teamId: id,
      label: label,
      fullName: full,
      members: [for (final i in initials) PosterAvatar(initials: i)],
    );

final sampleTeams = PosterTeamsPreview(
  moreCount: 32,
  teams: [
    _team('t1', 'Bia e Lu', 'Bia Rocha e Lu Prado', ['BR', 'LP']),
    _team('t2', 'Carol e Dani', 'Carol Nunes e Dani Farias', ['CN', 'DF']),
    _team(
      't3',
      'Quarteto Fantástico da Areia',
      'Quarteto Fantástico da Areia',
      ['QA', 'QB', 'QC', 'QD'],
    ),
  ],
);

const samplePrizes = PosterPrizes(
  totalLabel: r'R$ 6.000',
  caption: 'em prêmios, divididos por categoria',
  rows: [
    PosterPrizeRow(
      categoryId: 'fem',
      title: 'Feminino Iniciante',
      subtitle: 'Grupos + mata-mata',
      first: r'R$ 900',
      second: r'R$ 450',
      third: r'R$ 150',
    ),
    PosterPrizeRow(
      categoryId: 'mix',
      title: 'Misto Livre',
      first: r'R$ 900',
      second: r'R$ 450',
      third: r'R$ 150',
    ),
    PosterPrizeRow(
      categoryId: 'masc',
      title: 'Masculino Intermediário',
      first: r'R$ 1.800',
      second: r'R$ 900',
      third: r'R$ 300',
    ),
  ],
);

const worstPrizes = PosterPrizes(
  totalLabel: r'R$ 1.250.000,50',
  caption: 'em prêmios, divididos por categoria',
  rows: [
    PosterPrizeRow(
      categoryId: 'big',
      title: 'Quarteto Misto Intermediário Avançado Sub-21 Veteranos',
      subtitle: 'Dupla eliminatória com repescagem',
      first: r'R$ 125.000,50',
      second: r'R$ 62.500,00',
    ),
    PosterPrizeRow(categoryId: 'a', title: 'Kids', first: r'R$ 100'),
  ],
);

const startingAction = PosterAction(
  kind: PosterActionKind.register,
  caption: 'a partir de',
  value: r'R$ 120',
  label: 'Inscrever minha dupla',
);

const longAction = PosterAction(
  kind: PosterActionKind.register,
  caption: 'Quarteto Misto Intermediário Avançado',
  value: r'R$ 1.480,50',
  label: 'Inscrever minha equipe',
  categoryId: 'big',
);

// Montagem.

Future<void> loadPosterFonts() async {
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono')
    ..addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-Bold.ttf'),
    );
  await Future.wait([sora.load(), mono.load()]);
}

const smallPhone = Size(320, 568);
const phone = Size(390, 844);

typedef PosterEnv = ({ThemeData theme, Size size, double textScale});

/// Os dois temas × os dois aparelhos × texto normal e grande.
final List<PosterEnv> posterEnvs = [
  for (final theme in [AppTheme.dark, AppTheme.light])
    for (final size in [smallPhone, phone])
      for (final textScale in [1.0, 1.3])
        (theme: theme, size: size, textScale: textScale),
];

String envName(PosterEnv env) =>
    '${env.theme.brightness.name} ${env.size.width.round()} '
    'texto ${env.textScale}';

Future<void> pumpPoster(
  WidgetTester tester,
  Widget child, {
  PosterEnv? env,
  EdgeInsets safeArea = const EdgeInsets.only(top: 47, bottom: 34),
  bool disableAnimations = true,
}) async {
  final e = env ?? (theme: AppTheme.dark, size: phone, textScale: 1.0);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = e.size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: e.theme,
      debugShowCheckedModeBanner: false,
      // No builder: vale também para as folhas.
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(e.textScale),
          padding: safeArea,
          viewPadding: safeArea,
          disableAnimations: disableAnimations,
        ),
        child: app!,
      ),
      home: Scaffold(body: child),
    ),
  );
  await tester.pump();
}

/// Bloco solto, numa rolagem.
Widget scrolled(Widget child) => SingleChildScrollView(child: child);

/// A tela do "antes" montada como a página vai montar.
class BeforeScreen extends StatelessWidget {
  const BeforeScreen({
    super.key,
    this.header = sampleHeader,
    this.facts = sampleFacts,
    this.capacity = sampleCapacity,
    this.categories,
    this.prizes = samplePrizes,
    this.action = startingAction,
    this.titleAlwaysVisible = false,
    this.onBack,
    this.onShare,
    this.onAction,
  });

  final PosterHeader header;
  final PosterFacts facts;
  final PosterCapacity capacity;
  final List<PosterCategory>? categories;
  final PosterPrizes prizes;
  final PosterAction action;
  final bool titleAlwaysVisible;
  final VoidCallback? onBack;
  final VoidCallback? onShare;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final blocks = <Widget>[
      PosterCover(header: header),
      const SizedBox(height: 20),
      PosterFactsBlock(facts: facts),
      const SizedBox(height: 20),
      PosterCapacityBlock(capacity: capacity),
      const SizedBox(height: 24),
      PosterCategoryRail(
        categories: categories ?? sampleCategories(),
        onToggle: (_) {},
        onDetails: (_) {},
        onOpenAll: () {},
      ),
      const SizedBox(height: 28),
      PosterTeamsStrip(preview: sampleTeams, onOpenAll: () {}),
      const SizedBox(height: 28),
      PosterPrizesSection(prizes: prizes, onOpenCategory: (_) {}),
      SizedBox(height: PosterActionBar.reservedHeight(context)),
    ];
    return Stack(
      children: [
        PosterTopBarHost(
          header: header,
          coverHeight: PosterCover.heightFor(context),
          titleAlwaysVisible: titleAlwaysVisible,
          onBack: onBack ?? () {},
          onShare: onShare ?? () {},
          child: CustomScrollView(
            slivers: [
              for (final block in blocks) SliverToBoxAdapter(child: block),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: PosterActionBar(action: action, onPressed: onAction ?? () {}),
        ),
      ],
    );
  }
}
