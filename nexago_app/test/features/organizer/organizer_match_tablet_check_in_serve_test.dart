import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/organizer/domain/category_ops/category_ops_models.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/match_ops_models.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/mesa_sun/mesa_sun.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_match_check_in_tablet.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_match_live_table_start_serve.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_match_live_table_widgets.dart';

const _landscape = Size(1180, 820);
const _portrait = Size(820, 1180);
const _phone = Size(390, 844);

class _SunOn extends MesaSunModeNotifier {
  @override
  bool build() => true;
}

LiveTableTeamData _team(String label, String p1, String p2) =>
    LiveTableTeamData(
      label: label,
      player1: OrganizerCategoryPlayerInfo(uid: 'u-$p1', name: p1),
      player2: OrganizerCategoryPlayerInfo(uid: 'u-$p2', name: p2),
    );

final _teamA = _team('Gustavo / Rodrigo', 'Gustavo Lima', 'Rodrigo Alves');
final _teamB = _team('Henrique / Caio', 'Henrique Souza', 'Caio Melo');

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = _landscape,
  bool sun = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [if (sun) mesaSunModeProvider.overrideWith(_SunOn.new)],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: MesaSunScope(child: Scaffold(body: child)),
      ),
    ),
  );
  await tester.pump();
}

/// Registro das ações do check-in.
class _Calls {
  final List<String> log = [];
  void add(String call) => log.add(call);
}

CheckInTabletSide _side(
  _Calls calls,
  String key,
  String letter,
  LiveTableTeamData team,
  MatchCheckInStatus status, {
  bool updating = false,
}) {
  return CheckInTabletSide(
    key: key,
    letter: letter,
    team: team,
    status: status,
    seed: letter == 'A' ? 1 : 4,
    updating: updating,
    onCheckIn: () => calls.add('checkIn:$key'),
    onUndo: () => calls.add('undo:$key'),
    onWo: () => calls.add('wo:$key'),
  );
}

Widget _checkIn(
  _Calls calls, {
  MatchCheckInStatus a = MatchCheckInStatus.pending,
  MatchCheckInStatus b = MatchCheckInStatus.pending,
  DateTime? scheduleTime,
  String selectedCourtId = 'Q1',
  bool assigning = false,
  bool checkInComplete = false,
  bool hasCourt = true,
  bool canRelease = false,
}) {
  final label = selectedCourtId.isEmpty ? '' : selectedCourtId;
  return CheckInTabletLayout(
    kicker: 'JOGO #1 · MASC OPEN · FASE DE GRUPOS',
    onBack: () => calls.add('back'),
    toleranceMin: 15,
    scheduleTime: scheduleTime,
    courts: const [
      TournamentCourt(id: 'Q1', name: 'Q1', order: 1),
      TournamentCourt(id: 'Q2', name: 'Q2', order: 2),
      TournamentCourt(id: 'Q3', name: 'Q3', order: 3),
    ],
    busyCourtIds: const {'Q3'},
    selectedCourtId: selectedCourtId,
    courtLabel: label,
    assigningCourt: assigning,
    onCourtSelected: (id) => calls.add('court:$id'),
    sideA: _side(calls, 'teamA', 'A', _teamA, a),
    sideB: _side(calls, 'teamB', 'B', _teamB, b),
    upcoming: const [],
    checkInComplete: checkInComplete,
    hasCourt: hasCourt,
    canRelease: canRelease,
    releasing: false,
    onRelease: () => calls.add('release'),
  );
}

Widget _serve(List<LiveTableStartConfig> confirmed, {int? setNumber = 1}) =>
    LiveTableStartServeScreen(
      teamA: _teamA,
      teamB: _teamB,
      courtLabel: 'Quadra Q3',
      setNumber: setNumber,
      onBack: () {},
      onConfirm: confirmed.add,
    );

void main() {
  group('Check-in da partida no tablet', () {
    testWidgets('cabeçalho, tolerância parada e quadras com a ocupação', (
      tester,
    ) async {
      await _pump(tester, _checkIn(_Calls()));

      expect(find.text('Check-in da partida'), findsOneWidget);
      expect(find.text('JOGO #1 · MASC OPEN · FASE DE GRUPOS'), findsOneWidget);
      expect(find.text('Tolerância de 15 min'), findsOneWidget);
      expect(find.text('15:00'), findsOneWidget);
      expect(find.text('Q1 selecionada'), findsOneWidget);
      expect(find.text('EM JOGO'), findsOneWidget);
      expect(find.text('LIVRE AGORA'), findsNWidgets(2));
      expect(find.text('0 / 2 prontas'), findsOneWidget);
    });

    testWidgets('tolerância vencida zera o relógio e libera o W.O.', (
      tester,
    ) async {
      await _pump(
        tester,
        _checkIn(_Calls(), scheduleTime: DateTime(2020, 1, 1, 9)),
      );
      expect(find.text('Prazo de tolerância esgotado'), findsOneWidget);
      expect(find.text('00:00'), findsOneWidget);
      expect(
        find.text('Sem comparecimento? Você já pode declarar W.O.'),
        findsOneWidget,
      );
    });

    testWidgets('tocar numa quadra escolhe; enquanto grava, não', (
      tester,
    ) async {
      final calls = _Calls();
      await _pump(tester, _checkIn(calls));
      await tester.tap(find.byKey(const ValueKey('check-in-court-Q2')));
      expect(calls.log, ['court:Q2']);

      final busy = _Calls();
      await _pump(tester, _checkIn(busy, assigning: true));
      await tester.tap(find.byKey(const ValueKey('check-in-court-Q2')));
      expect(busy.log, isEmpty);
      expect(find.text('Q1 selecionada'), findsNothing);
    });

    testWidgets('dupla pendente: confirmar check-in e W.O.', (tester) async {
      final calls = _Calls();
      await _pump(tester, _checkIn(calls));

      expect(find.text('DUPLA A · SEED 1'), findsOneWidget);
      expect(find.text('Aguardando'), findsNWidgets(2));
      expect(find.text('Ainda não chegou'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('check-in-confirm-teamA')));
      await tester.tap(find.byKey(const ValueKey('check-in-wo-teamB')));
      expect(calls.log, ['checkIn:teamA', 'wo:teamB']);
    });

    testWidgets('presente desfaz e não oferece W.O.; W.O. não tem ação', (
      tester,
    ) async {
      final calls = _Calls();
      await _pump(
        tester,
        _checkIn(
          calls,
          a: MatchCheckInStatus.present,
          b: MatchCheckInStatus.wo,
        ),
      );

      expect(find.text('Check-in feito'), findsOneWidget);
      expect(find.text('Em quadra · pronta'), findsOneWidget);
      expect(find.text('W.O. registrado'), findsOneWidget);
      expect(find.text('Ausente após a tolerância'), findsOneWidget);
      expect(find.text('1 / 2 prontas'), findsOneWidget);
      expect(find.byKey(const ValueKey('check-in-wo-teamA')), findsNothing);
      expect(find.byKey(const ValueKey('check-in-wo-teamB')), findsNothing);
      expect(
        find.byKey(const ValueKey('check-in-confirm-teamB')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('check-in-undo-teamA')));
      expect(calls.log, ['undo:teamA']);
    });

    testWidgets('doca: aguardando, falta quadra e tudo pronto', (
      tester,
    ) async {
      final calls = _Calls();
      await _pump(tester, _checkIn(calls));
      expect(find.text('Aguardando confirmação das duplas'), findsOneWidget);
      await tester.tap(find.text('Aguardando check-in'));
      expect(calls.log, isEmpty);

      await _pump(
        tester,
        _checkIn(
          calls,
          selectedCourtId: '',
          checkInComplete: true,
          hasCourt: false,
        ),
      );
      expect(find.text('Falta escolher a quadra'), findsOneWidget);
      expect(find.text('Defina a quadra'), findsOneWidget);

      await _pump(
        tester,
        _checkIn(
          calls,
          a: MatchCheckInStatus.present,
          b: MatchCheckInStatus.present,
          checkInComplete: true,
          canRelease: true,
        ),
      );
      expect(find.text('Tudo pronto na Q1'), findsOneWidget);
      await tester.tap(find.text('Liberar partida'));
      expect(calls.log, ['release']);
    });
  });

  group('Quem começa sacando no tablet', () {
    for (final (name, size) in const [
      ('deitado', _landscape),
      ('em pé', _portrait),
    ]) {
      testWidgets('$name: começa sem saque e com o botão travado', (
        tester,
      ) async {
        final confirmed = <LiveTableStartConfig>[];
        await _pump(tester, _serve(confirmed), size: size);

        expect(find.text('Quem começa sacando?'), findsOneWidget);
        expect(find.text('2 · LADO INICIAL (VISTA DA MESA)'), findsOneWidget);
        expect(find.text('Defina quem começa sacando'), findsOneWidget);
        expect(find.text('Escolher saque'), findsNWidgets(2));
        expect(find.text('ESQUERDA'), findsOneWidget);
        expect(find.text('REDE'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Escolha quem saca'));
        expect(confirmed, isEmpty);
      });
    }

    testWidgets('escolher a dupla e o 1º sacador pela foto e começar', (
      tester,
    ) async {
      final confirmed = <LiveTableStartConfig>[];
      await _pump(tester, _serve(confirmed, setNumber: 2));

      await tester.tap(find.byKey(const ValueKey('start-serve-pick-B')));
      await tester.tap(find.byKey(const ValueKey('start-serve-server-B-2')));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Saca 1º'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('start-serve-court-serves-B')),
        findsOneWidget,
      );
      expect(
          find.text('Caio (Henrique / Caio) começa sacando'), findsOneWidget);
      expect(
        find.text('Lado esquerdo: Gustavo / Rodrigo · '
            'Lado direito: Henrique / Caio'),
        findsOneWidget,
      );
      expect(find.text('1º sacador: Caio'), findsOneWidget);

      await tester.tap(find.text('Iniciar Set 2'));
      expect(confirmed, hasLength(1));
      final config = confirmed.single;
      expect(config.servingSide, 'B');
      expect(config.slotA, 1);
      expect(config.slotB, 2);
      expect(config.leftSide, 'A');
      expect(config.toss, isFalse);
    });

    testWidgets('cor da camisa e inverter lados entram na configuração', (
      tester,
    ) async {
      final confirmed = <LiveTableStartConfig>[];
      await _pump(tester, _serve(confirmed));

      // A pega o amarelo de B: as duas trocam, como no celular.
      await tester.tap(find.byKey(const ValueKey('kit-A-yellow')));
      await tester.tap(find.byKey(const ValueKey('start-serve-swap')));
      await tester.tap(find.byKey(const ValueKey('start-serve-pick-A')));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Camisa Amarelo'), findsOneWidget);
      expect(find.text('Camisa Azul'), findsOneWidget);
      expect(
        find.text('Lado esquerdo: Henrique / Caio · '
            'Lado direito: Gustavo / Rodrigo'),
        findsOneWidget,
      );

      await tester.tap(find.text('Iniciar Set 1'));
      final config = confirmed.single;
      expect(config.kitA.id, 'yellow');
      expect(config.kitB.id, 'blue');
      expect(config.leftSide, 'B');
    });

    testWidgets('"Sortear saque" escolhe uma dupla e marca o sorteio', (
      tester,
    ) async {
      final confirmed = <LiveTableStartConfig>[];
      await _pump(tester, _serve(confirmed));

      await tester.tap(find.byKey(const ValueKey('start-serve-draw')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Saca 1º'), findsOneWidget);

      await tester.tap(find.text('Iniciar Set 1'));
      expect(confirmed.single.toss, isTrue);
      expect(['A', 'B'], contains(confirmed.single.servingSide));
    });

    testWidgets('sem número do set, o botão diz só "Iniciar set"', (
      tester,
    ) async {
      await _pump(tester, _serve([], setNumber: null));
      await tester.tap(find.byKey(const ValueKey('start-serve-pick-A')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Iniciar set'), findsOneWidget);
    });

    testWidgets('Modo Sol no tablet: desenha sem erro e mantém o botão', (
      tester,
    ) async {
      await _pump(tester, _serve([]), sun: true);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('mesa-sun-toggle')), findsOneWidget);
      expect(find.text('Escolha quem saca'), findsOneWidget);
    });

    testWidgets('no celular continua a tela de passos', (tester) async {
      await _pump(tester, _serve([]), size: _phone);
      expect(find.text('1 · DUPLA QUE SACA'), findsOneWidget);
      expect(find.byKey(const ValueKey('start-serve-pick-A')), findsNothing);
    });
  });
}
