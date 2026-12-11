import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_providers.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/arenas/domain/arenas_providers.dart';
import 'package:nexago_app/features/arenas/domain/club_discovery_providers.dart';
import 'package:nexago_app/features/arenas/presentation/club_sessions_discovery_page.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';

const _phone = Size(390, 1400);
const _tablet = Size(1024, 1600);

const _goiania = AthleteProfile(
  id: 'me',
  name: 'Atleta',
  sport: '',
  level: '',
  city: 'Goiânia',
);

final _today = () {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}();

String _key(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}'
    '-${d.day.toString().padLeft(2, '0')}';

String _dayKey(int offset) => _key(_today.add(Duration(days: offset)));

ArenaClubSession _session(
  String id, {
  int dayOffset = 1,
  String arenaId = 'vegeton',
  String arenaName = 'Vegeton Beach Club',
  int capacity = 24,
  int confirmed = 12,
  String startTime = '09:00',
  String endTime = '13:00',
  double price = 5,
  bool onsite = true,
}) {
  return ArenaClubSession(
    id: id,
    clubId: 'club-$id',
    arenaId: arenaId,
    arenaName: arenaName,
    clubName: 'Clubinho nexaGO',
    date: _dayKey(dayOffset),
    startTime: startTime,
    endTime: endTime,
    courtIds: const ['c1', 'c2', 'c3', 'c4'],
    courtNames: const [],
    capacity: capacity,
    priceReais: price,
    cancelWindowHours: 2,
    allowOnsitePayment: onsite,
    confirmedCount: confirmed,
    pendingCount: 0,
    status: 'scheduled',
    source: 'series',
  );
}

ClubParticipant _participant(String sessionId, String athleteId) {
  return ClubParticipant(
    sessionId: sessionId,
    athleteId: athleteId,
    athleteName: 'Atleta $athleteId',
    clubId: 'club',
    arenaId: 'arena',
    arenaName: 'Arena',
    clubName: 'Clubinho',
    date: _dayKey(1),
    startTime: '09:00',
    endTime: '13:00',
    status: 'confirmed',
    paymentMethod: 'pix',
    amountReais: 5,
    refundStatus: 'none',
  );
}

// Na ordem do provider (pelo relógio): hoje, amanhã, depois de amanhã.
final _defaultSessions = [
  _session(
    'noite',
    dayOffset: 0,
    arenaId: 'goyaz',
    arenaName: 'Arena Goyaz',
    capacity: 20,
    confirmed: 16,
    startTime: '19:00',
    endTime: '22:00',
    price: 15,
  ),
  _session('manha', dayOffset: 1),
  _session('domingo', dayOffset: 2, capacity: 16, confirmed: 8, price: 10),
];

Future<GoRouter> _pumpPage(
  WidgetTester tester, {
  List<ArenaClubSession>? sessions,
  List<ClubParticipant> mine = const [],
  List<ClubParticipant> listOfEach = const [],
  AthleteProfile? profile = _goiania,
  Size size = _phone,
  Map<String, double>? distances,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('início')),
      ),
      GoRoute(
        path: AppRoutes.clubSessionsDiscovery,
        name: AppRouteNames.clubSessionsDiscovery,
        builder: (_, __) => const ClubSessionsDiscoveryPage(),
      ),
      GoRoute(
        path: AppRoutes.clubSession,
        name: AppRouteNames.clubSession,
        builder: (_, state) =>
            Scaffold(body: Text('sessão ${state.pathParameters['sessionId']}')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        openClubSessionsProvider.overrideWith(
          (ref) => Stream.value(sessions ?? _defaultSessions),
        ),
        athleteProfileProvider.overrideWith((ref) => Stream.value(profile)),
        partnerArenasStreamProvider.overrideWith(
          (ref) => Stream.value(const <ArenaListItem>[]),
        ),
        myClubParticipationsProvider.overrideWith((ref) => Stream.value(mine)),
        clubArenaDistancesProvider.overrideWithValue(distances),
        clubSessionParticipantsProvider.overrideWith(
          (ref, sessionId) => Stream.value(listOfEach),
        ),
      ],
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  router.push(AppRoutes.clubSessionsDiscovery);
  await tester.pumpAndSettle();
  return router;
}

Finder _card(String id) => find.byKey(Key('club-card-$id'));

Future<void> _openFilters(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('clubs-filters')));
  await tester.pumpAndSettle();
}

Future<void> _tapSheet(WidgetTester tester, String id) async {
  final target = find.byKey(Key('clubs-sheet-$id'));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _apply(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('clubs-sheet-apply')));
  await tester.pumpAndSettle();
}

/// Os chips rolam na horizontal: traz o chip para a tela antes de tocar.
Future<void> _tapDay(WidgetTester tester, String key) async {
  final chip = find.byKey(Key('clubs-day-$key'));
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('celular: topo com a cidade, chips de dia e cards em lista', (
    tester,
  ) async {
    await _pumpPage(tester);

    expect(find.text('JOGO ABERTO · GOIÂNIA'), findsOneWidget);
    expect(find.text('Clubinhos abertos'), findsOneWidget);
    expect(find.byKey(const Key('clubs-back')), findsOneWidget);

    expect(find.text('Todos'), findsOneWidget);
    expect(find.text('Hoje'), findsOneWidget);

    expect(_card('manha'), findsOneWidget);
    expect(find.text('12 vagas'), findsOneWidget);
    expect(find.text('4 quadras · 12/24 inscritos'), findsOneWidget);
    expect(find.text('/ atleta'), findsNWidgets(3));
    expect(find.textContaining(RegExp(r'(^|\s)5,00')), findsOneWidget);
    expect(find.text('Entrar na lista'), findsNWidgets(3));
    expect(find.text('CLUBINHO NEXAGO · ARENA GOYAZ'), findsOneWidget);

    // No celular não há contagem nem "quem está na lista".
    expect(find.byKey(const Key('clubs-count')), findsNothing);
    expect(find.textContaining('atletas na lista'), findsNothing);

    // Um card embaixo do outro.
    final first = tester.getTopLeft(_card('noite'));
    final second = tester.getTopLeft(_card('manha'));
    expect(second.dx, first.dx);
    expect(second.dy, greaterThan(first.dy));
  });

  testWidgets('o card do dia de hoje diz "Hoje"', (tester) async {
    await _pumpPage(tester);

    expect(find.text('Hoje · 19h às 22h'), findsOneWidget);
  });

  testWidgets('sem cidade no perfil, o selo diz só "JOGO ABERTO"', (
    tester,
  ) async {
    await _pumpPage(tester, profile: null);

    expect(find.text('JOGO ABERTO'), findsOneWidget);
  });

  testWidgets('chip de dia mostra só os clubinhos daquele dia', (tester) async {
    await _pumpPage(tester);

    await _tapDay(tester, _dayKey(2));

    expect(_card('domingo'), findsOneWidget);
    expect(_card('manha'), findsNothing);
    expect(_card('noite'), findsNothing);

    await _tapDay(tester, 'all');
    expect(_card('manha'), findsOneWidget);
  });

  testWidgets('filtro de arena: escolhe no painel e tira pela pílula', (
    tester,
  ) async {
    await _pumpPage(tester);

    await _openFilters(tester);
    await _tapSheet(tester, 'arena-goyaz');
    await _apply(tester);

    expect(_card('noite'), findsOneWidget);
    expect(_card('manha'), findsNothing);
    expect(find.byKey(const Key('clubs-active-arena')), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // selo do botão no celular

    await tester.tap(find.byKey(const Key('clubs-active-arena')));
    await tester.pumpAndSettle();

    expect(_card('manha'), findsOneWidget);
    expect(_card('domingo'), findsOneWidget);
    expect(find.byKey(const Key('clubs-active-arena')), findsNothing);
  });

  testWidgets('com uma arena só, o painel não mostra a seção de arena', (
    tester,
  ) async {
    await _pumpPage(tester, sessions: [_session('a'), _session('b')]);

    await _openFilters(tester);

    expect(find.byKey(const Key('clubs-sheet-arena-all')), findsNothing);
    expect(find.byKey(const Key('clubs-sheet-period-any')), findsOneWidget);
  });

  testWidgets('sem localização, a distância fica travada e oferece ativar', (
    tester,
  ) async {
    await _pumpPage(tester);

    await _openFilters(tester);

    expect(find.byKey(const Key('clubs-sheet-use-location')), findsOneWidget);
    await tester.tap(find.byKey(const Key('clubs-sheet-km-10')));
    await tester.pumpAndSettle();
    await _apply(tester);

    expect(find.byKey(const Key('clubs-active-km')), findsNothing);
    expect(_card('manha'), findsOneWidget);
  });

  testWidgets('distância: só as arenas dentro do raio', (tester) async {
    await _pumpPage(tester, distances: {'vegeton': 3.2, 'goyaz': 18});

    await _openFilters(tester);
    expect(find.byKey(const Key('clubs-sheet-use-location')), findsNothing);
    await _tapSheet(tester, 'km-10');
    await _apply(tester);

    expect(_card('manha'), findsOneWidget);
    expect(_card('domingo'), findsOneWidget);
    expect(_card('noite'), findsNothing);
    expect(find.text('Até 10 km'), findsOneWidget);
  });

  testWidgets('horário: noite deixa só o clubinho que começa depois das 18h',
      (tester) async {
    await _pumpPage(tester);

    await _openFilters(tester);
    await _tapSheet(tester, 'period-evening');
    expect(find.text('Ver 1 clubinho'), findsOneWidget);
    await _apply(tester);

    expect(_card('noite'), findsOneWidget);
    expect(_card('manha'), findsNothing);
    expect(find.byKey(const Key('clubs-active-period')), findsOneWidget);
  });

  testWidgets('preço, vagas e pagar na arena se somam', (tester) async {
    await _pumpPage(
      tester,
      sessions: [
        _session('barato'),
        _session('caro', price: 40),
        _session('cheio', confirmed: 24),
        _session('so-pix', onsite: false),
      ],
    );

    await _openFilters(tester);
    await _tapSheet(tester, 'price-20');
    await _tapSheet(tester, 'spots');
    await _tapSheet(tester, 'onsite');
    await _apply(tester);

    expect(_card('barato'), findsOneWidget);
    expect(_card('caro'), findsNothing);
    expect(_card('cheio'), findsNothing);
    expect(_card('so-pix'), findsNothing);
    expect(find.text('3'), findsOneWidget); // selo do botão no celular

    await tester.ensureVisible(find.byKey(const Key('clubs-active-clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('clubs-active-clear')));
    await tester.pumpAndSettle();

    expect(_card('caro'), findsOneWidget);
    expect(_card('cheio'), findsOneWidget);
    expect(_card('so-pix'), findsOneWidget);
  });

  testWidgets('limpar no painel desliga tudo', (tester) async {
    await _pumpPage(tester);

    await _openFilters(tester);
    await _tapSheet(tester, 'period-evening');
    await _apply(tester);
    await _openFilters(tester);
    await _tapSheet(tester, 'clear');
    expect(find.text('Ver 3 clubinhos'), findsOneWidget);
    await _apply(tester);

    expect(_card('manha'), findsOneWidget);
    expect(find.byKey(const Key('clubs-active-clear')), findsNothing);
  });

  testWidgets('fechar o painel sem aplicar não muda nada', (tester) async {
    await _pumpPage(tester);

    await _openFilters(tester);
    await _tapSheet(tester, 'period-evening');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(_card('manha'), findsOneWidget);
    expect(find.byKey(const Key('clubs-active-period')), findsNothing);
  });

  testWidgets('filtro sem resultado oferece ver todos de novo', (tester) async {
    await _pumpPage(tester);

    await _openFilters(tester);
    await _tapSheet(tester, 'arena-goyaz');
    await _apply(tester);
    await _tapDay(tester, _dayKey(2));

    expect(find.text('Nenhum clubinho com esse filtro'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clubs-clear-filters')));
    await tester.pumpAndSettle();

    expect(_card('manha'), findsOneWidget);
    expect(_card('noite'), findsOneWidget);
    expect(_card('domingo'), findsOneWidget);
  });

  testWidgets('quem já está na lista vê "Na lista ✓"; lista cheia, "Ver lista"',
      (tester) async {
    await _pumpPage(
      tester,
      sessions: [
        _session('dentro'),
        _session('cheio',
            arenaId: 'goyaz', arenaName: 'Arena Goyaz', confirmed: 24),
      ],
      mine: [_participant('dentro', 'me')],
    );

    expect(find.text('Na lista ✓'), findsOneWidget);
    expect(find.text('Lista cheia'), findsOneWidget);
    expect(find.text('Ver lista'), findsOneWidget);
    expect(find.text('Entrar na lista'), findsNothing);
  });

  testWidgets('poucas vagas aparecem no selo', (tester) async {
    await _pumpPage(tester);

    expect(find.text('4 vagas'), findsOneWidget);
  });

  testWidgets('tocar no card abre a sessão', (tester) async {
    await _pumpPage(tester);

    await tester.tap(find.text('Entrar na lista').first);
    await tester.pumpAndSettle();

    expect(find.text('sessão noite'), findsOneWidget);
  });

  testWidgets('voltar fecha a tela', (tester) async {
    await _pumpPage(tester);

    await tester.tap(find.byKey(const Key('clubs-back')));
    await tester.pumpAndSettle();

    expect(find.text('início'), findsOneWidget);
  });

  testWidgets('tablet: grade de 2 colunas, contagem e quem está na lista', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      size: _tablet,
      listOfEach: [_participant('x', 'ana'), _participant('x', 'bia')],
    );

    expect(find.text('Filtros'), findsOneWidget);
    expect(find.text('3 sessões disponíveis'), findsOneWidget);
    expect(find.textContaining('Hoje · '), findsWidgets);
    expect(find.text('12/24 atletas na lista'), findsOneWidget);
    expect(find.text('4h de jogo'), findsNWidgets(2));
    expect(find.text('3h de jogo'), findsOneWidget);
    expect(find.text('por atleta'), findsNWidgets(3));
    expect(find.text('A'), findsWidgets);

    final first = tester.getRect(_card('noite'));
    final second = tester.getRect(_card('manha'));
    final third = tester.getRect(_card('domingo'));
    expect(second.top, first.top);
    expect(second.left, greaterThan(first.right));
    expect(second.height, first.height);
    expect(third.top, greaterThan(first.bottom));
  });

  testWidgets('tablet: a pílula mostra quantos filtros estão ligados', (
    tester,
  ) async {
    await _pumpPage(tester, size: _tablet);

    await _openFilters(tester);
    await _tapSheet(tester, 'period-evening');
    await _tapSheet(tester, 'spots');
    await _apply(tester);

    expect(find.text('Filtros · 2'), findsOneWidget);
    expect(find.text('1 sessão disponível'), findsOneWidget);
  });

  testWidgets('tablet: a contagem acompanha o filtro de dia', (tester) async {
    await _pumpPage(tester, size: _tablet);

    await _tapDay(tester, _dayKey(1));

    expect(find.text('1 sessão disponível'), findsOneWidget);
  });

  testWidgets('sem clubinho aberto, o estado vazio', (tester) async {
    await _pumpPage(tester, sessions: const []);

    expect(find.text('Nenhum clubinho aberto'), findsOneWidget);
    expect(find.text('Clubinhos abertos'), findsOneWidget);
  });
}
