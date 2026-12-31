import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/my_tournament_registrations_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/partner_swap/partner_swap_roster.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_substitution_status_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/substitution_turn/substitution_turn_board.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/substitution_turn/substitution_turn_motion.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show settleSpot;
import 'substitution_turn_test_support.dart';

const turnPhone = Size(390, 844);
const turnPhoneSafe = EdgeInsets.only(top: 54, bottom: 34);

const turnPrimary = Key('turn-primary');
const turnSecondary = Key('turn-secondary');
const turnMessage = Key('turn-message');
const turnAskCancel = Key('turn-ask-cancel');
const turnKeep = Key('turn-keep');
const turnCancel = Key('turn-cancel');
const turnAxis = Key('turn-axis');
const turnIncoming = Key('turn-incoming');
const turnLeaving = Key('turn-leaving');

/// O servidor da troca: guarda o que recebeu e responde quando mandado.
class FakeTurnServer implements TournamentPartnerInviteService {
  FakeTurnServer({
    this.remindError,
    this.cancelError,
    this.sendError,
    this.pending,
  });

  Object? remindError;
  Object? cancelError;
  Object? sendError;

  /// Com ele, a resposta fica no ar até completar.
  Completer<void>? pending;

  final reminded = <String>[];
  final cancelled = <String>[];
  final sent = <Map<String, String?>>[];

  @override
  Future<void> resendSubstitutionInvite(String inviteId) async {
    reminded.add(inviteId);
    await pending?.future;
    if (remindError case final error?) throw error;
  }

  @override
  Future<void> cancelInvite(String inviteId, {bool asDecline = false}) async {
    cancelled.add(inviteId);
    await pending?.future;
    if (cancelError case final error?) throw error;
  }

  @override
  Future<String> sendSubstitutionInvite({
    required String registrationId,
    required String replacedUid,
    required String replacedName,
    required String inviteeUid,
    required String inviteeName,
    required String inviterName,
    String? reason,
    String? reasonNote,
  }) async {
    sent.add({
      'registrationId': registrationId,
      'replacedUid': replacedUid,
      'replacedName': replacedName,
      'inviteeUid': inviteeUid,
      'inviteeName': inviteeName,
      'inviterName': inviterName,
      'reason': reason,
      'reasonNote': reasonNote,
    });
    await pending?.future;
    if (sendError case final error?) throw error;
    return 'i2';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// A tela aberta e o que o teste mexe nela por fora.
class TurnHarness {
  TurnHarness({
    required this.router,
    required this.invites,
    required this.nextInvites,
    required this.registrations,
    required this.server,
    required this.now,
  });

  final GoRouter router;
  final StreamController<TournamentPartnerInvite?> invites;

  /// O convite mandado de novo.
  final StreamController<TournamentPartnerInvite?> nextInvites;
  final StreamController<List<MyTournamentRegistration>> registrations;
  final FakeTurnServer server;
  DateTime now;

  /// O que o aparelho vibrou.
  final haptics = <String>[];
}

/// Abre a tela; as rotas para onde ela leva viram um texto com o destino.
Future<TurnHarness> pumpTurn(
  WidgetTester tester, {
  TournamentPartnerInvite? invite,
  bool hasInvite = true,
  Object? inviteError,
  MyTournamentRegistration? registration,
  bool hasRegistration = true,
  TournamentRegistrationSnapshot? snapshot,
  TournamentDetail? tournament,
  Map<String, AppUserProfile> profiles = turnProfiles,
  String viewerUid = 'bia',
  FakeTurnServer? server,
  DateTime? now,
  bool isFirstRoute = false,
  Size size = turnPhone,
  EdgeInsets safeArea = turnPhoneSafe,
  double textScale = 1,
  Brightness brightness = Brightness.dark,
  bool isStill = false,

  /// O convite nunca chega.
  bool isPending = false,
}) async {
  final inset = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = inset
    ..viewPadding = inset;
  tester.platformDispatcher
    ..textScaleFactorTestValue = textScale
    ..platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final router = _router();
  addTearDown(router.dispose);
  final harness = TurnHarness(
    router: router,
    invites: StreamController.broadcast(),
    nextInvites: StreamController.broadcast(),
    registrations: StreamController.broadcast(),
    server: server ?? FakeTurnServer(),
    now: now ?? turnNow,
  );
  addTearDown(harness.invites.close);
  addTearDown(harness.nextInvites.close);
  addTearDown(harness.registrations.close);
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        harness.haptics.add('${call.arguments}');
      }
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  final first = hasInvite ? invite ?? turnInvite() : null;
  var loads = 0;

  Stream<TournamentPartnerInvite?> inviteStream() async* {
    loads++;
    if (isPending) await Completer<void>().future;
    if (inviteError != null && loads == 1) throw inviteError;
    yield first;
    yield* harness.invites.stream;
  }

  Stream<List<MyTournamentRegistration>> registrationStream() async* {
    yield [if (hasRegistration) registration ?? turnRegistration()];
    yield* harness.registrations.stream;
  }

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(
          (ref) => Stream.value(MockUser(uid: viewerUid, photoURL: '')),
        ),
        tournamentPartnerInviteProvider(
          'i1',
        ).overrideWith((ref) => inviteStream()),
        tournamentPartnerInviteProvider(
          'i2',
        ).overrideWith((ref) => harness.nextInvites.stream),
        myTournamentRegistrationsProvider.overrideWith(
          (ref) => registrationStream(),
        ),
        tournamentRegistrationSnapshotProvider.overrideWith(
          (ref, id) => Stream.value(
            snapshot ??
                turnSnapshot(
                  isPaid: registration?.isPaid ?? true,
                  roster: registration?.participantUids ?? const ['bia', 'ana'],
                ),
          ),
        ),
        tournamentDetailProvider(
          't1',
        ).overrideWith((ref) => Stream.value(tournament ?? turnTournament())),
        registrationRosterProfilesProvider.overrideWith(
          (ref, key) async => {
            for (final uid in key.split(',')) uid: ?profiles[uid],
          },
        ),
        tournamentPartnerInviteServiceProvider.overrideWithValue(
          harness.server,
        ),
        registrationSpotClockProvider.overrideWithValue(() => harness.now),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('pt', 'BR')],
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: isStill),
          child: AppTextScale(child: child!),
        ),
      ),
    ),
  );
  if (isFirstRoute) {
    router.go('/troca');
  } else {
    unawaited(router.push('/troca'));
  }
  await settleSpot(tester);
  return harness;
}

Future<void> tapTurn(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await settleSpot(tester);
}

/// O giro da tela aberta.
SubstitutionTurnMotion turnMotion(WidgetTester tester) => tester
    .widget<SubstitutionTurnBoard>(find.byType(SubstitutionTurnBoard))
    .motion;

/// Segura o disco de quem entra e leva a peça uns 70 graus.
Future<TestGesture> dragTurn(WidgetTester tester) async {
  final finger = await tester.startGesture(
    tester.getCenter(find.byKey(turnIncoming)),
  );
  await finger.moveBy(const Offset(-30, 0));
  await tester.pump();
  await finger.moveBy(const Offset(-60, -60));
  await tester.pump();
  return finger;
}

GoRouter _router() {
  GoRoute stub(String path, String name, String text) => GoRoute(
    path: path,
    name: name,
    builder: (_, state) => Scaffold(
      body: Text(
        'rota: $text ${{...state.pathParameters, ...state.uri.queryParameters}}',
      ),
    ),
  );
  return GoRouter(
    initialLocation: '/origem',
    routes: [
      GoRoute(
        path: '/origem',
        builder: (_, _) => const Scaffold(body: Text('rota: origem')),
      ),
      GoRoute(
        path: '/troca',
        builder: (_, _) => const TournamentSubstitutionStatusPage(
          tournamentId: 't1',
          inviteId: 'i1',
        ),
      ),
      GoRoute(
        path: '/t/:tournamentId/troca/:registrationId',
        name: AppRouteNames.tournamentSubstitutionWizard,
        builder: (_, state) => Scaffold(
          body: Text(
            'rota: escolha ${state.pathParameters} '
            'sai ${(state.extra as PartnerSwapStart?)?.leavingUid}',
          ),
        ),
      ),
      stub(
        '/t/:tournamentId/inscricao/:registrationId',
        AppRouteNames.tournamentRegistrationDetail,
        'inscrição',
      ),
      stub(
        '/t/:tournamentId/pagamento',
        AppRouteNames.tournamentRegistrationPayment,
        'pagamento',
      ),
      stub('/t/:tournamentId', AppRouteNames.tournamentDetail, 'torneio'),
      stub('/perfil', AppRouteNames.athleteProfile, 'perfil'),
      stub(
        '/convite/:inviteId',
        AppRouteNames.tournamentPartnerInvite,
        'convite',
      ),
      GoRoute(
        path: AppRoutes.discover,
        builder: (_, _) => const Scaffold(body: Text('rota: competir')),
      ),
    ],
  );
}
