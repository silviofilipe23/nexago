import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/data/arena_clubs_repository.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_providers.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/arenas/domain/arenas_providers.dart';
import 'package:nexago_app/features/arenas/presentation/club_session_detail_page.dart';

const testSessionId = 's1';
const testMyId = 'sil';

/// Sábado, 26 de dezembro de 2026, 14h40: o "agora" do desenho.
final testNow = DateTime(2026, 12, 26, 14, 40);

const testNames = [
  'Duda', 'Léo', 'Nanda', 'Caio', 'Bia', 'Rafa', //
  'Tati', 'Guto', 'Marina', 'Zeca', 'Ju',
];
const testLateNames = ['Pedro', 'Lívia', 'Beto', 'Dani', 'Fê'];

/// Datas em português (o `main` do app faz o mesmo) e as fontes reais: a fonte
/// de teste é bem mais larga e acusaria estouro que não existe no aparelho.
/// Chamar no `setUpAll`.
Future<void> setUpClubSessionTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), mono.load(), icons.load()]);
}

/// A sessão do desenho: Clubinho da Areia, hoje das 19h às 22h, 16 vagas.
ArenaClubSession testSession({
  int confirmed = 11,
  int pending = 1,
  int capacity = 16,
  double price = 25,
  int cancelWindowHours = 3,
  bool allowOnsitePayment = true,
  String status = 'scheduled',
  String clubName = 'Clubinho da Areia',
  String arenaName = 'Areia Norte',
  String? description = 'Beach tennis misto, nível intermediário. Rodízio de '
      'duplas a cada set e bolinhas por conta da arena.',
  List<String> courts = const ['Quadra 1', 'Quadra 2', 'Quadra 3'],
  DateTime? startAt,
  bool hasStartAt = true,
}) {
  final start = startAt ?? DateTime(2026, 12, 26, 19);
  String two(int n) => n.toString().padLeft(2, '0');
  return ArenaClubSession(
    id: testSessionId,
    clubId: 'c1',
    arenaId: 'a1',
    arenaName: arenaName,
    clubName: clubName,
    description: description,
    date: '${start.year}-${two(start.month)}-${two(start.day)}',
    startTime: '19:00',
    endTime: '22:00',
    startAt: hasStartAt ? start : null,
    courtIds: [for (var i = 0; i < courts.length; i++) 'q$i'],
    courtNames: courts,
    capacity: capacity,
    priceReais: price,
    cancelWindowHours: cancelWindowHours,
    allowOnsitePayment: allowOnsitePayment,
    confirmedCount: confirmed,
    pendingCount: pending,
    status: status,
    source: 'series',
  );
}

ClubParticipant testParticipant(
  String name, {
  String? id,
  String status = 'confirmed',
  String paymentMethod = 'pix',
  double amount = 25,
  String? photoUrl,
}) =>
    ClubParticipant(
      sessionId: testSessionId,
      athleteId: id ?? name.toLowerCase(),
      athleteName: name,
      athletePhotoUrl: photoUrl,
      clubId: 'c1',
      arenaId: 'a1',
      arenaName: 'Areia Norte',
      clubName: 'Clubinho da Areia',
      date: '2026-12-26',
      startTime: '19:00',
      endTime: '22:00',
      status: status,
      paymentMethod: paymentMethod,
      amountReais: amount,
      refundStatus: 'none',
    );

ClubParticipant testMe({
  String status = 'confirmed',
  String paymentMethod = 'pix',
}) =>
    testParticipant(
      'Sil',
      id: testMyId,
      status: status,
      paymentMethod: paymentMethod,
    );

final testConfirmed = [for (final n in testNames) testParticipant(n)];
final testPending = testParticipant('Nico', status: 'pending_payment');

/// Só o "Sair da lista": o resto não é chamado por esta tela.
class FakeClubsRepository extends Fake implements ArenaClubsRepository {
  int leaves = 0;
  Completer<ClubLeaveResult> result = Completer();

  @override
  Future<ClubLeaveResult> leaveSession({required String sessionId}) {
    leaves++;
    return result.future;
  }
}

/// Monta a página de verdade, com os streams na mão do teste.
class ClubSessionHarness {
  ClubSessionHarness(this.tester);

  final WidgetTester tester;
  final sessions = StreamController<ArenaClubSession?>.broadcast();
  final participants = StreamController<List<ClubParticipant>>.broadcast();
  final mine = StreamController<ClubParticipant?>.broadcast();
  final repository = FakeClubsRepository();
  late final GoRouter router;
  DateTime now = testNow;

  /// Vezes em que a tela pediu o PIX.
  int pixOpened = 0;

  Future<void> open({
    ArenaClubSession? session,
    List<ClubParticipant>? list,
    ClubParticipant? me,
    bool loggedIn = true,
    bool arenasLoading = false,
    String? coverUrl,
    Brightness brightness = Brightness.dark,
    bool reduceMotion = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    final insets = FakeViewPadding(top: 59, bottom: 34);
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    router = GoRouter(
      initialLocation: '/clubinho/$testSessionId',
      routes: [
        GoRoute(
          path: AppRoutes.home,
          builder: (_, _) => const Scaffold(body: Text('HOME')),
        ),
        GoRoute(
          path: AppRoutes.clubSession,
          builder: (_, state) => ClubSessionDetailPage(
            sessionId: state.pathParameters['sessionId'] ?? '',
            clock: () => now,
          ),
        ),
        GoRoute(
          path: AppRoutes.clubSessionPix,
          name: AppRouteNames.clubSessionPix,
          builder: (_, _) {
            pixOpened++;
            return const Scaffold(body: Text('TELA DO PIX'));
          },
        ),
      ],
    );
    addTearDown(() {
      router.dispose();
      unawaited(sessions.close());
      unawaited(participants.close());
      unawaited(mine.close());
    });

    Stream<T> from<T>(T first, StreamController<T> next) async* {
      yield first;
      yield* next.stream;
    }

    final user = loggedIn ? MockUser(uid: testMyId) : null;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => Stream<User?>.value(user)),
          clubSessionProvider(testSessionId)
              .overrideWith((ref) => from(session, sessions)),
          clubSessionParticipantsProvider(testSessionId).overrideWith(
            (ref) => from(list ?? const <ClubParticipant>[], participants),
          ),
          myClubParticipantProvider(testSessionId)
              .overrideWith((ref) => from(me, mine)),
          partnerArenasStreamProvider.overrideWith(
            (ref) => arenasLoading
                ? const Stream<List<ArenaListItem>>.empty()
                : Stream.value([
                    if (coverUrl != null)
                      ArenaListItem(
                        id: 'a1',
                        name: 'Areia Norte',
                        locationLabel: 'Porto Alegre',
                        pricePerHourReais: 80,
                        coverUrl: coverUrl,
                      ),
                  ]),
          ),
          arenaClubsRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme:
              brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: AppTextScale(child: child ?? const SizedBox.shrink()),
          ),
          routerConfig: router,
        ),
      ),
    );
    await settle();
  }

  /// Você fora da lista: 11 confirmados e um PIX pendente de outra pessoa.
  Future<void> openAvailable({
    Brightness brightness = Brightness.dark,
    bool loggedIn = true,
    bool reduceMotion = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) =>
      open(
        session: testSession(),
        list: [...testConfirmed, testPending],
        brightness: brightness,
        loggedIn: loggedIn,
        reduceMotion: reduceMotion,
        size: size,
        textScale: textScale,
      );

  /// Você confirmado por último.
  Future<void> openInList({
    String paymentMethod = 'pix',
    DateTime? at,
    Brightness brightness = Brightness.dark,
    bool reduceMotion = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) {
    now = at ?? now;
    final me = testMe(paymentMethod: paymentMethod);
    return open(
      session: testSession(confirmed: 12),
      list: [...testConfirmed, testPending, me],
      me: me,
      brightness: brightness,
      reduceMotion: reduceMotion,
      size: size,
      textScale: textScale,
    );
  }

  Future<void> openFull({Brightness brightness = Brightness.dark}) => open(
        session: testSession(confirmed: 16, pending: 0),
        list: [
          ...testConfirmed,
          for (final n in testLateNames) testParticipant(n),
        ],
        brightness: brightness,
      );

  /// O meu PIX está pendente e segura a vaga.
  Future<void> openMyPending({Brightness brightness = Brightness.dark}) {
    final me = testMe(status: 'pending_payment');
    return open(
      session: testSession(),
      list: [...testConfirmed, me],
      me: me,
      brightness: brightness,
    );
  }

  /// O webhook confirmou o meu pagamento: os três documentos chegam.
  void confirmMe() {
    final me = testMe();
    sessions.add(testSession(confirmed: 12));
    participants.add([...testConfirmed, testPending, me]);
    mine.add(me);
  }

  /// Quadros de 50 ms por [milliseconds], para ver no meio da animação.
  Future<void> settle([int milliseconds = 900]) async {
    for (var elapsed = 0; elapsed < milliseconds; elapsed += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Finder slot(int number) => find.byKey(ValueKey('club-slot-$number'));

  Future<void> tapSlot(int number) async {
    await tester.tap(
      find.descendant(
        of: slot(number),
        matching: find.byType(GestureDetector),
      ),
    );
    await settle(400);
  }

  Future<void> tapText(String text) async {
    await tester.tap(find.text(text).last);
    await settle(600);
  }

  ScrollPosition get scroll => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
}
