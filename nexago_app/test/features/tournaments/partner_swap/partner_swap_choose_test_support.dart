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
import 'package:nexago_app/features/tournaments/data/partner_search_service.dart';
import 'package:nexago_app/features/tournaments/data/recent_partners_quick_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/partner_swap/partner_swap_roster.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_substitution_wizard_page.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show settleSpot;
import 'partner_swap_follow_test_support.dart';

const _otherNames = {
  'dani': 'Dani Rocha',
  'lia': 'Lia Prado',
  'nina': 'Nina Alves',
  'beto': 'Beto Lima',
};

AppUserProfile swapProfile(String uid, {String? photo}) => AppUserProfile(
  uid: uid,
  fullName: swapNames[uid] ?? _otherNames[uid] ?? uid,
  gender: uid == 'beto' ? 'Masculino' : 'Feminino',
  city: 'Goiânia',
  profilePhotoUrl: photo,
);

/// A dupla com as chaves já publicadas.
MyTournamentRegistration swapPublished() => MyTournamentRegistration(
  registrationId: 'reg',
  tournamentId: 't1',
  tournamentName: 'Open de Verão Areia Viva',
  dateLabel: '16 jan',
  statusLabel: 'Confirmada',
  isPaid: true,
  categoryId: 'c1',
  participantUids: const ['bia', 'mari'],
  category: const TournamentCategoryOffer(
    id: 'c1',
    name: 'Feminino Intermediário',
    entryFee: 180,
    bracketPublished: true,
  ),
);

/// A busca: devolve o que foi mandado e guarda o que foi pedido.
class FakeSwapSearch implements PartnerSearchService {
  FakeSwapSearch([this.found = const []]);

  List<AppUserProfile> found;
  Object? error;
  final queries = <String>[];

  @override
  Future<List<AppUserProfile>> searchPartners({
    required String currentUserId,
    required String? categoryGenderType,
    required String query,
    int max = PartnerSearchService.kFetchLimit,
  }) async {
    queries.add(query);
    if (error case final error?) throw error;
    return found;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Abre a tela de troca; as rotas para onde ela leva viram um texto.
Future<void> pumpSwapChoose(
  WidgetTester tester, {
  Stream<List<MyTournamentRegistration>>? registrations,
  MyTournamentRegistration? registration,
  Set<String> known = const {'bia', 'mari', 'ju', 'lu', 'carol'},
  List<String> recents = const ['carol', 'dani', 'lia'],
  FakeSwapSearch? search,
  FakeSwapServer? server,
  TournamentDetail? tournament,
  Map<String, String> photos = const {},
  PartnerSwapStart start = const PartnerSwapStart(),
  String myUid = 'bia',
  ProviderObserver? observer,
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
  final router = GoRouter(
    initialLocation: '/origem',
    routes: [
      GoRoute(
        path: '/origem',
        builder: (_, _) => const Scaffold(body: Text('rota: origem')),
      ),
      GoRoute(
        path: '/troca',
        builder: (_, _) => TournamentSubstitutionWizardPage(
          tournamentId: 't1',
          registrationId: 'reg',
          start: start,
        ),
      ),
      GoRoute(
        path: '/t/:tournamentId/convite/:inviteId',
        name: AppRouteNames.tournamentSubstitutionStatus,
        builder: (_, state) => Scaffold(
          body: Text(
            'rota: convite ${state.pathParameters['tournamentId']} '
            '${state.pathParameters['inviteId']}',
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      observers: [?observer],
      overrides: [
        authProvider.overrideWith((ref) => Stream.value(MockUser(uid: myUid))),
        myTournamentRegistrationsProvider.overrideWith(
          (ref) =>
              registrations ??
              Stream.value([registration ?? swapRegistration()]),
        ),
        tournamentDetailProvider(
          't1',
        ).overrideWith((ref) => Stream.value(tournament)),
        registrationRosterProfilesProvider.overrideWith(
          (ref, key) async => {
            for (final uid in key.split(','))
              if (known.contains(uid))
                uid: swapProfile(uid, photo: photos[uid]),
          },
        ),
        recentPartnersQuickProvider.overrideWith(
          (ref) async => [
            for (final uid in recents) swapProfile(uid, photo: photos[uid]),
          ],
        ),
        partnerSearchServiceProvider.overrideWithValue(
          search ?? FakeSwapSearch(),
        ),
        tournamentPartnerInviteServiceProvider.overrideWithValue(
          server ?? FakeSwapServer(),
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
  unawaited(router.push('/troca'));
  await settleSpot(tester);
}

Future<void> tapSwapKey(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await settleSpot(tester);
}

Future<void> searchSwap(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('partner-seat-search')), text);
  await tester.pump(const Duration(milliseconds: 400));
  await settleSpot(tester);
}
