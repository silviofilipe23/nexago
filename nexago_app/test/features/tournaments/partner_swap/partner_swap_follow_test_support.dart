import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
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
import 'package:nexago_app/features/tournaments/domain/partner_swap/partner_swap_roster.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_substitution_status_page.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show settleSpot;

final swapNow = DateTime(2026, 12, 30, 12);

const swapNames = {
  'bia': 'Bia Martins',
  'mari': 'Mari Costa',
  'carol': 'Carol Duarte',
  'ju': 'Ju Teles',
  'lu': 'Luana Prado',
};

/// Bia convidou Carol para o lugar de Mari; restam [left] das 48 horas.
TournamentPartnerInvite swapInvite({
  String id = 'i1',
  String status = 'pending',
  Duration left = const Duration(hours: 42),
  String replacedUid = 'mari',
  DateTime? viewedAt,
  DateTime? lastReminderAt,
  String? reason,
  String? reasonNote,
  bool isTeam = false,
}) => TournamentPartnerInvite(
  id: id,
  tournamentId: 't1',
  categoryId: 'c1',
  inviterUid: 'bia',
  inviterName: 'Bia Martins',
  inviteeUid: 'carol',
  inviteeName: 'Carol Duarte',
  status: status,
  attachRegistrationId: 'reg',
  createdAt: swapNow.add(left - const Duration(hours: 48)),
  expiresAt: swapNow.add(left),
  isSubstitutionInvite: true,
  isTeamInvite: isTeam,
  replacedUid: replacedUid,
  replacedName: swapNames[replacedUid],
  reason: reason,
  reasonNote: reasonNote,
  viewedAt: viewedAt,
  lastReminderAt: lastReminderAt,
);

MyTournamentRegistration swapRegistration({
  List<String> uids = const ['bia', 'mari'],
  bool isPaid = true,
  bool hasPartialPayment = false,
  double entryFee = 180,
  int? teamSize,
  String? teamName,
}) => MyTournamentRegistration(
  registrationId: 'reg',
  tournamentId: 't1',
  tournamentName: 'Open de Verão Areia Viva',
  dateLabel: '16 jan',
  statusLabel: 'Confirmada',
  isPaid: isPaid,
  hasPartialPayment: hasPartialPayment,
  categoryId: 'c1',
  participantUids: uids,
  captainUid: 'bia',
  teamSize: teamSize,
  teamName: teamName,
  category: TournamentCategoryOffer(
    id: 'c1',
    name: 'Feminino Intermediário',
    entryFee: entryFee,
  ),
);

MyTournamentRegistration swapTeam(List<String> uids) =>
    swapRegistration(uids: uids, teamSize: 4, teamName: 'Areia Braba');

/// O servidor da troca: guarda o que recebeu e responde quando mandado.
class FakeSwapServer implements TournamentPartnerInviteService {
  FakeSwapServer({this.error, this.pending, this.onCancel});

  Object? error;
  final Completer<void>? pending;
  final VoidCallback? onCancel;

  final reminded = <String>[];
  final cancelled = <String>[];
  final sent = <Map<String, String?>>[];

  Future<void> _answer() async {
    await pending?.future;
    if (error case final error?) throw error;
  }

  @override
  Future<void> resendSubstitutionInvite(String inviteId) {
    reminded.add(inviteId);
    return _answer();
  }

  @override
  Future<void> cancelInvite(String inviteId, {bool asDecline = false}) {
    cancelled.add(inviteId);
    onCancel?.call();
    return _answer();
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
    await _answer();
    return 'i2';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Conta quantas vezes a busca de perfis nasceu: mais de uma por elenco é o
/// laço de reconstrução voltando.
class RosterProviderCount extends ProviderObserver {
  int created = 0;

  @override
  void didAddProvider(
    ProviderBase<Object?> provider,
    Object? value,
    ProviderContainer container,
  ) {
    if (identical(provider.from, registrationRosterProfilesProvider)) created++;
  }
}

/// Abre a tela; as rotas para onde ela leva viram um texto com o destino.
Future<GoRouter> pumpSwapFollow(
  WidgetTester tester, {
  Stream<TournamentPartnerInvite?>? invites,
  Stream<TournamentPartnerInvite?>? nextInvites,
  Stream<List<MyTournamentRegistration>>? registrations,
  TournamentDetail? tournament,
  Map<String, String> photos = const {},
  FakeSwapServer? server,
  String myUid = 'bia',
  DateTime Function()? clock,
  ProviderObserver? observer,
  bool isFirstRoute = false,
  Size size = const Size(390, 844),
  EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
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
      observers: [?observer],
      overrides: [
        authProvider.overrideWith((ref) => Stream.value(MockUser(uid: myUid))),
        tournamentPartnerInviteProvider(
          'i1',
        ).overrideWith((ref) => invites ?? Stream.value(swapInvite())),
        tournamentPartnerInviteProvider(
          'i2',
        ).overrideWith((ref) => nextInvites ?? const Stream.empty()),
        myTournamentRegistrationsProvider.overrideWith(
          (ref) => registrations ?? Stream.value([swapRegistration()]),
        ),
        tournamentDetailProvider(
          't1',
        ).overrideWith((ref) => Stream.value(tournament)),
        registrationRosterProfilesProvider.overrideWith(
          (ref, key) async => {
            for (final uid in key.split(','))
              if (swapNames[uid] case final name?)
                uid: AppUserProfile(
                  uid: uid,
                  fullName: name,
                  profilePhotoUrl: photos[uid],
                ),
          },
        ),
        tournamentPartnerInviteServiceProvider.overrideWithValue(
          server ?? FakeSwapServer(),
        ),
        registrationSpotClockProvider.overrideWithValue(clock ?? () => swapNow),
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
  return router;
}

Future<void> tapSwap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await settleSpot(tester);
}

GoRouter _router() {
  GoRoute stub(String path, String name, String Function(GoRouterState) text) =>
      GoRoute(
        path: path,
        name: name,
        builder: (_, state) => Scaffold(body: Text('rota: ${text(state)}')),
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
      stub('/competir', AppRouteNames.discover, (_) => 'competir'),
      stub(
        '/t/:tournamentId',
        AppRouteNames.tournamentDetail,
        (state) => 'torneio ${state.pathParameters['tournamentId']}',
      ),
      stub(
        '/t/:tournamentId/inscricao/:registrationId',
        AppRouteNames.tournamentRegistrationDetail,
        (state) => 'inscrição ${state.pathParameters['registrationId']}',
      ),
      stub(
        '/t/:tournamentId/troca/:registrationId',
        AppRouteNames.tournamentSubstitutionWizard,
        (state) {
          final start = state.extra as PartnerSwapStart?;
          return 'escolher ${state.pathParameters['registrationId']} '
              '${start?.leavingUid}';
        },
      ),
    ],
  );
}
