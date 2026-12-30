import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_uniform_selection.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_partner_invite_page.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show settleSpot;
import 'partner_invite_test_support.dart';

const inviteCoverUrl = 'https://fotos.test/torneio.webp';
const inviterPhotoUrl = 'https://fotos.test/atleta.webp';

const invitePhone = Size(390, 844);
const invitePhoneSafe = EdgeInsets.only(top: 59, bottom: 34);

const invitePrimary = Key('partner-invite-primary');
const inviteDisc = Key('partner-invite-disc');
const inviteTermCheck = Key('partner-invite-term-check');
const inviteTermBack = Key('partner-invite-term-back');
const inviteConfirm = Key('partner-invite-confirm');
const inviteAskRefuse = Key('partner-invite-ask-refuse');
const inviteKeep = Key('partner-invite-keep');
const inviteRefuse = Key('partner-invite-refuse');

/// O perfil de quem foi convidado, para o portão dos torneios.
enum InviteAccess {
  complete,
  missing,
  noOnboarding;

  TournamentAccessState get state => switch (this) {
    complete => const TournamentAccessState(
      canAccess: true,
      onboardingCompleted: true,
      isProfileComplete: true,
    ),
    missing => const TournamentAccessState(
      canAccess: false,
      onboardingCompleted: true,
      isProfileComplete: false,
      blockMessage: 'Complete seu perfil para competir.',
      missingStepTitles: ['WhatsApp', 'Cidade'],
    ),
    noOnboarding => TournamentAccessState.locked,
  };
}

/// O servidor do convite: guarda o que recebeu e responde quando mandado.
class FakeInviteServer implements TournamentPartnerInviteService {
  FakeInviteServer({this.acceptError, this.declineError, this.pending});

  Object? acceptError;
  Object? declineError;

  /// Com ele, a resposta fica no ar até completar.
  final Completer<void>? pending;

  final accepted =
      <({String id, TournamentUniformSelection? uniform, bool lgpd})>[];
  final declined = <String>[];

  @override
  Future<TournamentPartnerInviteAcceptResult> acceptInvite(
    String inviteId, {
    TournamentUniformSelection? inviteeUniform,
    bool lgpdAccepted = false,
  }) async {
    accepted.add((id: inviteId, uniform: inviteeUniform, lgpd: lgpdAccepted));
    await pending?.future;
    if (acceptError case final error?) throw error;
    return const TournamentPartnerInviteAcceptResult(
      tournamentId: 't1',
      registrationId: 'reg',
      teamId: 'eq',
      categoryId: 'c1',
    );
  }

  @override
  Future<void> cancelInvite(String inviteId, {bool asDecline = false}) async {
    if (asDecline) declined.add(inviteId);
    await pending?.future;
    if (declineError case final error?) throw error;
  }

  @override
  Future<void> markSubstitutionInviteViewed(String inviteId) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

AthleteProfile inviteAthlete({
  String id = 'mari',
  String name = 'Mari Costa',
  String? avatarUrl,
  bool isLevelLocked = true,
}) => AthleteProfile(
  id: id,
  name: name,
  avatarUrl: avatarUrl,
  sport: 'Vôlei de praia',
  level: 'Intermediário',
  city: 'Florianópolis',
);

/// Abre a tela; as rotas para onde ela leva viram um texto com o destino.
Future<GoRouter> pumpInvite(
  WidgetTester tester, {
  TournamentPartnerInvite? invite,
  Stream<TournamentPartnerInvite?>? invites,
  TournamentDetail? tournament,
  bool hasTournament = true,
  AthleteProfile? invitee,
  String? inviterPhoto,
  InviteAccess access = InviteAccess.complete,
  FakeInviteServer? server,
  Stream<TournamentRegistrationSnapshot?>? registration,
  DateTime Function()? clock,
  bool isFirstRoute = false,
  Size size = invitePhone,
  EdgeInsets safeArea = invitePhoneSafe,
  double textScale = 1,
  Brightness brightness = Brightness.dark,
  bool isStill = true,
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

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(
          (ref) => Stream.value(MockUser(uid: 'mari', displayName: 'Mari')),
        ),
        tournamentAccessStateProvider.overrideWithValue(access.state),
        athleteProfileProvider.overrideWith(
          (ref) => Stream.value(invitee ?? inviteAthlete()),
        ),
        athleteProfileByIdProvider.overrideWith(
          (ref, uid) => Stream.value(
            inviterPhoto == null
                ? null
                : inviteAthlete(
                    id: uid,
                    name: 'Bia Martins',
                    avatarUrl: inviterPhoto,
                  ),
          ),
        ),
        tournamentDetailProvider('t1').overrideWith(
          (ref) => Stream.value(
            hasTournament ? tournament ?? inviteTournament() : null,
          ),
        ),
        tournamentPartnerInviteProvider(
          'i1',
        ).overrideWith((ref) => invites ?? Stream.value(invite)),
        tournamentPartnerInviteServiceProvider.overrideWithValue(
          server ?? FakeInviteServer(),
        ),
        tournamentRegistrationSnapshotProvider(
          'reg',
        ).overrideWith((ref) => registration ?? const Stream.empty()),
        registrationSpotClockProvider.overrideWithValue(
          clock ?? () => inviteNow,
        ),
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
    router.go('/convite');
  } else {
    unawaited(router.push('/convite'));
  }
  await settleSpot(tester);
  return router;
}

Future<void> tapInvite(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await settleSpot(tester);
}

GoRouter _router() {
  GoRoute stub(String path, String name, String text) => GoRoute(
    path: path,
    name: name,
    builder: (_, state) =>
        Scaffold(body: Text('rota: $text ${state.uri.queryParameters}')),
  );
  return GoRouter(
    initialLocation: '/origem',
    routes: [
      GoRoute(
        path: '/origem',
        builder: (_, _) => const Scaffold(body: Text('rota: origem')),
      ),
      GoRoute(
        path: '/convite',
        builder: (_, _) => const TournamentPartnerInvitePage(inviteId: 'i1'),
      ),
      stub(
        '/t/:tournamentId/inscricao',
        AppRouteNames.tournamentRegistration,
        'inscrição',
      ),
      stub('/t/:tournamentId', AppRouteNames.tournamentDetail, 'torneio'),
      stub('/perfil', AppRouteNames.athleteProfile, 'perfil'),
      stub(
        '/completar',
        AppRouteNames.athleteCompleteProfile,
        'completar perfil',
      ),
      stub('/niveis', AppRouteNames.athleteSportsLevels, 'níveis'),
      GoRoute(
        path: AppRoutes.athleteOnboardingWelcome,
        builder: (_, _) => const Scaffold(body: Text('rota: cadastro')),
      ),
      GoRoute(
        path: AppRoutes.discover,
        builder: (_, _) => const Scaffold(body: Text('rota: competir')),
      ),
    ],
  );
}
