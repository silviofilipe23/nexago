import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';

// Contrato escrito à mão com os dados do desenho aprovado: só o que a moldura
// (barra, cabeçalho, base, folha) lê. A grade tem as fixtures dela.

const tournamentName = 'Open de Verão Areia Viva';
const deadlineLine = 'Inscrições até 10 jan';
const longCategoryName = 'Masculino Intermediário 40+ Open';

/// Só para `hasModes`: a moldura não desenha blocos.
const _anyTile = EnrolledAlbumTile(
  registrationId: 'r1',
  titleLines: ['Carol Nunes', 'Dani Farias'],
  openTitle: 'Carol e Dani',
  members: [],
  semanticLabel: 'Carol Nunes e Dani Farias',
);

EnrolledAlbumAction _action(
  String categoryId,
  EnrolledAlbumActionKind kind,
  String label,
) => EnrolledAlbumAction(kind: kind, label: label, categoryId: categoryId);

// --- As seis categorias como Bia vê ------------------------------------

final femIniBia = EnrolledAlbumCategory(
  id: 'fem-ini',
  name: 'Feminino Iniciante',
  teamSize: 2,
  unitLabel: 'Duplas',
  countLine: '9 de 12 duplas',
  sheetCounter: '9 de 12',
  spotsLine: '3 vagas livres',
  railStatus: 'Sua dupla',
  group: EnrolledAlbumGroup.mine,
  tiles: const [_anyTile],
  action: _action(
    'fem-ini',
    EnrolledAlbumActionKind.myRegistration,
    'Ver minha inscrição',
  ),
);

final quarteto = EnrolledAlbumCategory(
  id: 'quarteto',
  name: 'Quarteto Misto 4x4',
  teamSize: 4,
  unitLabel: 'Equipes',
  countLine: '5 de 8 equipes',
  sheetCounter: '5 de 8',
  spotsLine: '3 vagas livres',
  railStatus: '3 vagas livres',
  canEnter: true,
  group: EnrolledAlbumGroup.playable,
  tiles: const [_anyTile],
  action: _action(
    'quarteto',
    EnrolledAlbumActionKind.register,
    'Inscrever minha equipe',
  ),
);

final rainhaBia = EnrolledAlbumCategory(
  id: 'rainha',
  name: 'Rainha da Praia',
  teamSize: 1,
  unitLabel: 'Atletas',
  countLine: '6 de 8 atletas',
  sheetCounter: '6 de 8',
  spotsLine: '2 vagas livres',
  spotsTone: EnrolledAlbumTone.warning,
  railStatus: '2 vagas livres',
  railTone: EnrolledAlbumTone.warning,
  canEnter: true,
  group: EnrolledAlbumGroup.playable,
  tiles: const [_anyTile],
  action: _action(
    'rainha',
    EnrolledAlbumActionKind.register,
    'Fazer minha inscrição',
  ),
);

final misto = EnrolledAlbumCategory(
  id: 'misto',
  name: 'Misto Livre',
  teamSize: 2,
  unitLabel: 'Duplas',
  countLine: '12 de 12 duplas',
  sheetCounter: '12 de 12',
  spotsLine: 'Lotada, com fila',
  spotsTone: EnrolledAlbumTone.warning,
  railStatus: 'Lotada, com fila',
  railTone: EnrolledAlbumTone.warning,
  group: EnrolledAlbumGroup.playable,
  tiles: const [_anyTile],
  action: _action(
    'misto',
    EnrolledAlbumActionKind.waitlist,
    'Entrar na fila de espera',
  ),
);

const mascIntBia = EnrolledAlbumCategory(
  id: 'masc-int',
  name: 'Masculino Intermediário',
  teamSize: 2,
  unitLabel: 'Duplas',
  countLine: '14 de 16 duplas',
  sheetCounter: '14 de 16',
  spotsLine: '2 vagas livres',
  spotsTone: EnrolledAlbumTone.warning,
  railStatus: 'Só masculina',
  group: EnrolledAlbumGroup.watching,
  tiles: [_anyTile],
  blockedLine: 'Aqui só entram duplas masculinas',
);

/// Ninguém inscrito: sem controle.
const mascIniBia = EnrolledAlbumCategory(
  id: 'masc-ini',
  name: 'Masculino Iniciante',
  teamSize: 2,
  unitLabel: 'Duplas',
  countLine: '0 de 12 duplas',
  sheetCounter: '0 de 12',
  spotsLine: '12 vagas livres',
  railStatus: 'Só masculina',
  group: EnrolledAlbumGroup.watching,
  blockedLine: 'Aqui só entram duplas masculinas',
);

// --- O que muda para Enzo ----------------------------------------------

final mascIntEnzo = EnrolledAlbumCategory(
  id: 'masc-int',
  name: 'Masculino Intermediário',
  teamSize: 2,
  unitLabel: 'Duplas',
  countLine: '14 de 16 duplas',
  sheetCounter: '14 de 16',
  spotsLine: '2 vagas livres',
  spotsTone: EnrolledAlbumTone.warning,
  railStatus: '2 vagas livres',
  railTone: EnrolledAlbumTone.warning,
  canEnter: true,
  group: EnrolledAlbumGroup.playable,
  tiles: const [_anyTile],
  action: _action(
    'masc-int',
    EnrolledAlbumActionKind.register,
    'Inscrever minha dupla',
  ),
);

const femIniEnzo = EnrolledAlbumCategory(
  id: 'fem-ini',
  name: 'Feminino Iniciante',
  teamSize: 2,
  unitLabel: 'Duplas',
  countLine: '9 de 12 duplas',
  sheetCounter: '9 de 12',
  spotsLine: '3 vagas livres',
  railStatus: 'Só feminina',
  group: EnrolledAlbumGroup.watching,
  tiles: [_anyTile],
  blockedLine: 'Aqui só entram duplas femininas',
);

const rainhaEnzo = EnrolledAlbumCategory(
  id: 'rainha',
  name: 'Rainha da Praia',
  teamSize: 1,
  unitLabel: 'Atletas',
  countLine: '6 de 8 atletas',
  sheetCounter: '6 de 8',
  spotsLine: '2 vagas livres',
  spotsTone: EnrolledAlbumTone.warning,
  railStatus: 'Só feminina',
  group: EnrolledAlbumGroup.watching,
  tiles: [_anyTile],
  blockedLine: 'Aqui só entram mulheres',
);

const mascIniEnzo = EnrolledAlbumCategory(
  id: 'masc-ini',
  name: 'Masculino Iniciante',
  teamSize: 2,
  unitLabel: 'Duplas',
  countLine: '0 de 12 duplas',
  sheetCounter: '0 de 12',
  spotsLine: '12 vagas livres',
  railStatus: 'Fora do seu nível',
  group: EnrolledAlbumGroup.watching,
  blockedLine: 'Seu nível passa do teto desta categoria',
);

final biaView = EnrolledAlbumView(
  tournamentName: tournamentName,
  deadlineLine: deadlineLine,
  initialCategoryId: 'fem-ini',
  categories: [femIniBia, quarteto, rainhaBia, misto, mascIntBia, mascIniBia],
  groups: const [
    EnrolledAlbumCategoryGroup(
      title: 'Você está dentro',
      categoryIds: ['fem-ini'],
    ),
    EnrolledAlbumCategoryGroup(
      title: 'Você pode jogar',
      categoryIds: ['quarteto', 'rainha', 'misto'],
    ),
    EnrolledAlbumCategoryGroup(
      title: 'Para acompanhar',
      categoryIds: ['masc-int', 'masc-ini'],
    ),
  ],
);

final enzoView = EnrolledAlbumView(
  tournamentName: tournamentName,
  deadlineLine: deadlineLine,
  initialCategoryId: 'masc-int',
  categories: [
    mascIntEnzo,
    quarteto,
    misto,
    femIniEnzo,
    rainhaEnzo,
    mascIniEnzo,
  ],
  groups: const [
    EnrolledAlbumCategoryGroup(
      title: 'Você pode jogar',
      categoryIds: ['masc-int', 'quarteto', 'misto'],
    ),
    EnrolledAlbumCategoryGroup(
      title: 'Para acompanhar',
      categoryIds: ['fem-ini', 'rainha', 'masc-ini'],
    ),
  ],
);

/// Nome comprido e, por padrão, sem ação nem motivo.
EnrolledAlbumCategory longCategory({
  EnrolledAlbumAction? action,
  String? blockedLine,
}) => EnrolledAlbumCategory(
  id: 'longa',
  name: longCategoryName,
  teamSize: 2,
  unitLabel: 'Duplas',
  countLine: '114 de 128 duplas',
  sheetCounter: '114 de 128',
  spotsLine: '14 vagas livres',
  railStatus: 'Fora da sua faixa de idade',
  group: EnrolledAlbumGroup.watching,
  tiles: const [_anyTile],
  action: action,
  blockedLine: blockedLine,
);

/// Tela de [width] × [height], com a fonte do sistema em [textScale] e, se
/// pedido, as áreas seguras de um iPhone.
void useScreen(
  WidgetTester tester, {
  double width = 390,
  double height = 844,
  double textScale = 1,
  bool safeAreas = false,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  if (safeAreas) {
    const insets = FakeViewPadding(top: safeTop, bottom: safeBottom);
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
  }
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

const double safeTop = 59;
const double safeBottom = 34;

// Uma instância só: tema recriado a cada `pumpWidget` anima a troca de tema.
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
