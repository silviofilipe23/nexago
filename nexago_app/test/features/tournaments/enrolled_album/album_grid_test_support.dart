import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_grid.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_grid_motion.dart';

// Categorias de exemplo do desenho aprovado, no formato que a grade recebe.

const goiania = 'Goiânia';
const aparecida = 'Aparecida de Goiânia';

String uidOf(String name) => name.toLowerCase().replaceAll(' ', '-');

EnrolledAlbumPerson person(
  String name, {
  String? level = 'Iniciante',
  String? city = goiania,
  bool isViewer = false,
  String? where,
}) {
  final words = name.split(' ');
  return EnrolledAlbumPerson(
    uid: uidOf(name),
    name: isViewer ? 'Você' : name,
    fullName: name,
    initials: words.first[0] + (words.length > 1 ? words.last[0] : ''),
    levelLabel: level,
    city: city,
    isViewer: isViewer,
    whereLine: where,
    semanticLabel: 'Perfil de $name',
  );
}

/// Dupla ou equipe; sem [team], chamada pelos atletas.
EnrolledAlbumTile entry(
  List<EnrolledAlbumPerson> members, {
  String? team,
  bool isMine = false,
  bool hasProfile = true,
}) {
  final names = [for (final member in members) member.fullName];
  final unit = members.length == 2 ? 'dupla' : 'equipe';
  return EnrolledAlbumTile(
    registrationId: 'reg-${uidOf(team ?? names.first)}',
    teamId: hasProfile ? 'team-${uidOf(team ?? names.first)}' : '',
    titleLines: team == null ? names : [team],
    rosterLines: team == null ? const [] : names,
    openTitle:
        team ??
        (isMine
            ? 'Sua $unit'
            : names.map((name) => name.split(' ').first).join(' e ')),
    members: members,
    isMine: isMine,
    mineLabel: isMine ? 'Sua $unit' : null,
    profileLabel: hasProfile ? 'Ver perfil da $unit' : null,
    semanticLabel: team ?? names.join(' e '),
  );
}

EnrolledAlbumTile solo(EnrolledAlbumPerson member, {bool isMine = false}) =>
    EnrolledAlbumTile(
      registrationId: 'reg-${member.uid}',
      titleLines: [member.fullName],
      rosterLines: [
        if (member.levelLabel case final level?) level,
        if (member.city case final city?) city,
      ],
      openTitle: member.fullName,
      members: [member],
      isMine: isMine,
      mineLabel: isMine ? 'Você' : null,
      isExpandable: false,
      semanticLabel: member.fullName,
    );

EnrolledAlbumSlot freeSlot({
  String? hint,
  EnrolledAlbumSlotTap tap = EnrolledAlbumSlotTap.none,
}) => EnrolledAlbumSlot(
  kind: EnrolledAlbumSlotKind.free,
  title: 'Vaga livre',
  hint: hint,
  tap: tap,
  semanticLabel: hint == null ? 'Vaga livre' : 'Vaga livre, $hint',
);

const enterSlot = EnrolledAlbumSlot(
  kind: EnrolledAlbumSlotKind.free,
  title: 'Vaga livre',
  hint: 'Entrar nesta vaga',
  tap: EnrolledAlbumSlotTap.action,
  semanticLabel: 'Vaga livre, inscrever minha dupla',
);

const reservedSlot = EnrolledAlbumSlot(
  kind: EnrolledAlbumSlotKind.reserved,
  title: '2 vagas em confirmação',
  hint: 'Aguardando pagamento ou parceiro',
  semanticLabel: '2 vagas em confirmação',
);

const bundleSlot = EnrolledAlbumSlot(
  kind: EnrolledAlbumSlotKind.freeBundle,
  title: '7 vagas livres',
  hint: 'Entrar nesta vaga',
  tap: EnrolledAlbumSlotTap.action,
  semanticLabel: '7 vagas livres, inscrever minha dupla',
);

const emptySlot = EnrolledAlbumSlot(
  kind: EnrolledAlbumSlotKind.empty,
  title: 'Nenhuma dupla confirmada ainda',
  hint: 'As 12 vagas estão livres',
  semanticLabel: 'Nenhuma dupla confirmada ainda',
);

EnrolledAlbumCategory category({
  String id = 'cat',
  int teamSize = 2,
  List<EnrolledAlbumTile> tiles = const [],
  List<EnrolledAlbumSlot> slots = const [],
}) => EnrolledAlbumCategory(
  id: id,
  name: id,
  teamSize: teamSize,
  unitLabel: teamSize == 2 ? 'Duplas' : 'Equipes',
  countLine: '${tiles.length} inscrições',
  sheetCounter: '${tiles.length}',
  railStatus: '',
  group: EnrolledAlbumGroup.playable,
  tiles: tiles,
  slots: slots,
  people: [for (final tile in tiles) ...tile.members],
);

final biaAndLu = entry([
  person('Bia Rocha', isViewer: true),
  person('Lu Prado'),
], isMine: true);
final carolAndDani = entry([person('Carol Nunes'), person('Dani Farias')]);
final tatiAndNina = entry([
  person('Tati Melo'),
  person('Nina Costa', city: aparecida),
]);
final sacadoras = entry([
  person('Mari Lopes'),
  person('Fê Barros'),
], team: 'As Sacadoras');
final longNames = entry([
  person('Maria Eduarda Albuquerque', city: 'Brasília'),
  person('Ana Carolina Vasconcelos', city: 'Brasília'),
]);

final femIniciante = category(
  id: 'fem-ini',
  tiles: [
    biaAndLu,
    carolAndDani,
    tatiAndNina,
    sacadoras,
    entry([person('Lara Pires'), person('Clara Duarte')]),
    entry([person('Sofia Reis'), person('Isa Moraes')]),
    entry([person('Rebeca Lins'), person('Paula Teles')]),
    entry([person('Aline Souto'), person('Bruna Xavier')]),
    longNames,
  ],
  slots: [
    freeSlot(hint: 'Chamar uma dupla', tap: EnrolledAlbumSlotTap.invite),
    freeSlot(),
    freeSlot(),
  ],
);

final mascIntermediario = category(
  id: 'masc-int',
  tiles: [
    for (final names in const [
      ['Léo Antunes', 'Caio Braga'],
      ['Davi Reis', 'Igor Sales'],
      ['Maximiliano Albuquerque', 'Wellington Nascimento'],
      ['Yuri Falcão', 'Alan Miranda'],
    ])
      entry([for (final name in names) person(name, level: 'Intermediário')]),
  ],
  slots: const [enterSlot, enterSlot],
);

final sacadasDoCerrado = entry(
  [
    person('Rafa Lima', level: 'Avançado'),
    person('Ju Paes', level: 'Intermediário'),
    person('Davi Reis', level: 'Intermediário'),
    person('Carol Nunes'),
  ],
  team: 'Sacadas do Cerrado',
  hasProfile: false,
);

final quarteto = category(
  id: 'quarteto',
  teamSize: 4,
  tiles: [
    sacadasDoCerrado,
    for (final (team, names) in const [
      (
        'Areia Movediça',
        ['Léo Antunes', 'Dani Farias', 'Igor Sales', 'Nina Costa'],
      ),
      (
        'Bloqueio Duplo',
        ['Fábio Couto', 'Tati Melo', 'Gabi Torres', 'Vini Moura'],
      ),
      (
        'Saque Viagem',
        ['Débora Luz', 'Breno Cardoso', 'Olívia Campos', 'Otávio Freire'],
      ),
    ])
      entry([for (final name in names) person(name)], team: team),
  ],
  slots: const [enterSlot],
);

final rainha = category(
  id: 'rainha',
  teamSize: 1,
  tiles: [
    solo(person('Nina Costa', city: aparecida)),
    solo(person('Tati Melo')),
    solo(person('Lu Prado')),
    solo(person('Camila Faria', level: 'Intermediário')),
  ],
  slots: const [enterSlot],
);

final searchNina = EnrolledAlbumSearchResult(
  query: 'nina',
  peopleTitle: 'Atletas',
  people: [person('Nina Costa', where: 'Em 3 categorias')],
  entries: [
    EnrolledAlbumSearchEntry(
      categoryId: 'fem-ini',
      categoryName: 'Feminino Iniciante',
      tile: tatiAndNina,
      titleLines: const [
        EnrolledAlbumSearchLine('Tati Melo'),
        EnrolledAlbumSearchLine('Nina Costa', isHit: true),
      ],
    ),
    EnrolledAlbumSearchEntry(
      categoryId: 'quarteto',
      categoryName: 'Quarteto Misto 4x4',
      tile: quarteto.tiles[1],
      titleLines: const [EnrolledAlbumSearchLine('Areia Movediça')],
      rosterLines: const [
        EnrolledAlbumSearchLine('Léo Antunes'),
        EnrolledAlbumSearchLine('Dani Farias'),
        EnrolledAlbumSearchLine('Igor Sales'),
        EnrolledAlbumSearchLine('Nina Costa', isHit: true),
      ],
    ),
    EnrolledAlbumSearchEntry(
      categoryId: 'rainha',
      categoryName: 'Rainha da Praia',
      tile: rainha.tiles.first,
      titleLines: const [EnrolledAlbumSearchLine('Nina Costa', isHit: true)],
    ),
  ],
);

const searchNothing = EnrolledAlbumSearchResult(
  query: 'zuleica',
  peopleTitle: 'Atletas',
  emptyLine: 'Nada com “zuleica”',
);

/// Tela de verdade: `MediaQuery` e superfície do mesmo tamanho.
void useScreen(
  WidgetTester tester, {
  double width = 390,
  double height = 844,
  double systemTextScale = 1,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  tester.platformDispatcher.textScaleFactorTestValue = systemTextScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

final _darkTheme = AppTheme.dark;
final _lightTheme = AppTheme.light;

/// O app em volta: tema e a escala de texto de 90%.
Widget albumApp(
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

Widget sliverHost(Widget sliver, {ScrollController? controller}) =>
    CustomScrollView(
      controller: controller,
      slivers: [
        sliver,
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );

/// Faz o papel da página: guarda quem está aberto e anota os toques.
class GridHost extends StatefulWidget {
  const GridHost({
    super.key,
    required this.category,
    this.initiallyOpen,
    this.controller,
    this.openTileKey,
  });

  final EnrolledAlbumCategory category;
  final String? initiallyOpen;
  final ScrollController? controller;
  final GlobalKey? openTileKey;

  @override
  State<GridHost> createState() => GridHostState();
}

class GridHostState extends State<GridHost> {
  late String? open = widget.initiallyOpen;
  final toggled = <String>[];
  final people = <String>[];
  final teams = <String>[];
  final slots = <EnrolledAlbumSlot>[];

  void toggle(String id) => setState(() {
    toggled.add(id);
    open = open == id ? null : id;
  });

  @override
  Widget build(BuildContext context) => sliverHost(
    AlbumGrid(
      category: widget.category,
      openRegistrationId: open,
      openTileKey: widget.openTileKey,
      onToggleTile: toggle,
      onOpenPerson: people.add,
      onOpenTeam: teams.add,
      onSlotTap: slots.add,
    ),
    controller: widget.controller,
  );
}

GridHostState hostOf(WidgetTester tester) =>
    tester.state<GridHostState>(find.byType(GridHost));

/// Quanto da entrada escalonada o bloco com [text] já fez (1 = no lugar).
double entranceOf(WidgetTester tester, String text) => tester
    .widget<FadeTransition>(
      find
          .descendant(
            of: find.ancestor(
              of: find.text(text),
              matching: find.byType(AlbumEntrance),
            ),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

/// Sora e JetBrains Mono reais: a fonte de teste é bem mais larga e acusaria
/// estouro que não existe no aparelho. Chamar no `setUpAll`.
Future<void> loadAlbumFonts() async {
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
