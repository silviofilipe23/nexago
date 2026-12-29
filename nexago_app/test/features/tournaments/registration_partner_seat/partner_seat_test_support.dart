import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/tournaments/data/partner_search_service.dart';
import 'package:nexago_app/features/tournaments/data/recent_partners_quick_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/registration_wizard/registration_partner_page.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show settleSpot, spotAthlete, spotPhone, spotPhoneSafe, spotTournament;

/// Cenas do passo Parceiro, com o exemplo do desenho aprovado.

const seatPair = TournamentCategoryOffer(
  id: 'c1',
  name: 'Dupla Feminina Intermediário',
  entryFee: 180,
  maxTeams: 16,
  spotsTotal: 16,
  spotsLeft: 5,
  level: 'intermediate',
  genderType: 'female',
);

const seatTeam = TournamentCategoryOffer(
  id: 'c1',
  name: 'Quarteto Feminino Intermediário',
  entryFee: 320,
  maxTeams: 8,
  spotsTotal: 8,
  spotsLeft: 2,
  level: 'intermediate',
  genderType: 'female',
  teamSize: 4,
);

AppUserProfile seatProfile(
  String uid,
  String nickname,
  String fullName, {
  String? city,
  String? level,
  String? gender = 'Feminino',
}) => AppUserProfile(
  uid: uid,
  nickname: nickname,
  fullName: fullName,
  email: '$uid@exemplo.test',
  city: city,
  state: city == null ? null : 'SC',
  level: level,
  gender: gender,
);

final seatMari = seatProfile(
  'mari',
  'Mari Costa',
  'Marina Costa Ribeiro',
  city: 'Florianópolis',
  level: 'Intermediário 1',
);
final seatCarol = seatProfile('carol', 'Carol Duarte', 'Carolina Duarte');
final seatJu = seatProfile('ju', 'Ju Tavares', 'Júlia Tavares');
final seatLuana = seatProfile('lua', 'Luana Pires', 'Luana Pires');

/// O que a busca por "mar" devolve.
final seatFound = [
  seatMari,
  seatProfile(
    'malu',
    'Maria Luísa',
    'Maria Luísa Andrade',
    city: 'São José',
    level: 'Intermediário 1',
  ),
  seatProfile(
    'marc',
    'Marcela Prado',
    'Marcela Prado',
    city: 'Palhoça',
    level: 'Iniciante 2',
  ),
  seatProfile('mcla', 'Maria Clara', 'Maria Clara Nunes', gender: null),
  seatProfile(
    'mart',
    'Marta Vieira',
    'Marta Vieira Lopes',
    city: 'Florianópolis',
    level: 'Intermediário 2',
  ),
  seatProfile(
    'marcia',
    'Márcia Bittencourt de Albuquerque',
    'Márcia Bittencourt de Albuquerque Cavalcanti',
    city: 'Santo Amaro da Imperatriz',
    level: 'Intermediário 2',
  ),
];

final seatRecents = [seatCarol, seatJu, seatLuana];

const seatHeldId = 'reg-guardada';
const seatTeamId = 'reg-equipe';

const seatHeld = TournamentRegistrationSnapshot(
  registrationId: seatHeldId,
  isPaid: false,
  paidAmount: 0,
  partnerPending: true,
  player1Id: 'bia',
  participantUids: ['bia'],
);

const seatRoster = TournamentRegistrationSnapshot(
  registrationId: seatTeamId,
  isPaid: false,
  paidAmount: 0,
  teamName: 'Areia Braba',
  teamSize: 4,
  captainUid: 'bia',
  participantUids: ['bia', 'carol'],
);

TournamentPartnerInvite seatInvite(AppUserProfile invitee) =>
    TournamentPartnerInvite(
      id: 'convite-${invitee.uid}',
      tournamentId: 't1',
      categoryId: 'c1',
      inviterUid: 'bia',
      inviterName: 'Bia Martins',
      inviteeUid: invitee.uid,
      inviteeName: invitee.nickname ?? '',
      status: 'pending',
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(const Duration(days: 2)),
    );

/// Responde aos convites quando o teste mandar.
class FakeSeatServer implements TournamentPartnerInviteService {
  final invited = <String>[];

  /// Com ele, o convite fica no ar até completar.
  Completer<TournamentPartnerInviteSendResult>? pending;
  Object? failure;
  List<String> missingSteps = const [];

  TournamentPartnerInviteSendResult get result =>
      TournamentPartnerInviteSendResult(
        inviteId: 'convite-novo',
        inviteeProfileReady: missingSteps.isEmpty,
        inviteeMissingSteps: missingSteps,
      );

  @override
  Future<TournamentPartnerInviteSendResult> sendInvite({
    required String tournamentId,
    required String categoryId,
    required String inviteeUid,
    required String inviteeName,
    required String inviterName,
    TournamentUniformSelection? inviterUniform,
    bool lgpdAccepted = false,
  }) async {
    invited.add(inviteeUid);
    final error = failure;
    if (error != null) throw error;
    return pending?.future ?? result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class FakeSeatSearch implements PartnerSearchService {
  FakeSeatSearch(this.results);

  List<AppUserProfile> results;
  Completer<void>? pending;
  Object? failure;
  final asked = <String>[];

  @override
  Future<List<AppUserProfile>> searchPartners({
    required String currentUserId,
    required String? categoryGenderType,
    required String query,
    int max = PartnerSearchService.kFetchLimit,
  }) async {
    asked.add(query);
    await pending?.future;
    final error = failure;
    if (error != null) throw error;
    return results;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Abre a tela; as rotas para onde ela leva viram um texto com o destino.
Future<void> pumpSeats(
  WidgetTester tester, {
  TournamentDetail? tournament,
  String? registrationId,
  TournamentRegistrationSnapshot? snapshot,
  List<TournamentPartnerInvite> invites = const [],
  Stream<List<TournamentPartnerInvite>>? inviteStream,
  List<AppUserProfile>? recents,
  Completer<List<AppUserProfile>>? pendingRecents,
  FakeSeatServer? server,
  FakeSeatSearch? search,
  AthleteProfile? athlete,
  Size size = spotPhone,
  EdgeInsets safeArea = spotPhoneSafe,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool isStill = true,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = _router(registrationId);
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith((ref) => Stream.value(MockUser(uid: 'bia'))),
        athleteProfileProvider.overrideWith(
          (ref) => Stream.value(
            athlete ?? spotAthlete().copyWith(gender: 'Feminino'),
          ),
        ),
        tournamentDetailProvider('t1').overrideWith(
          (ref) =>
              Stream.value(tournament ?? spotTournament(category: seatPair)),
        ),
        inviterTournamentPartnerInvitesProvider.overrideWith(
          (ref) => inviteStream ?? Stream.value(invites),
        ),
        registrationRosterProfilesProvider.overrideWith(
          (ref, _) async => {'carol': seatCarol, 'ju': seatJu},
        ),
        recentPartnersQuickProvider.overrideWith(
          (ref) => pendingRecents?.future ?? recents ?? seatRecents,
        ),
        tournamentPartnerInviteServiceProvider.overrideWithValue(
          server ?? FakeSeatServer(),
        ),
        partnerSearchServiceProvider.overrideWithValue(
          search ?? FakeSeatSearch(seatFound),
        ),
        if (registrationId != null)
          tournamentRegistrationSnapshotProvider(
            registrationId,
          ).overrideWith((ref) => Stream.value(snapshot)),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: isStill),
          child: AppTextScale(child: child!),
        ),
      ),
    ),
  );
  await settleSpot(tester);
}

Finder get seatSearchField => find.byKey(const Key('partner-seat-search'));

/// Escreve na busca e espera a resposta. Fica com o teclado aberto.
Future<void> typeSeat(WidgetTester tester, String text) async {
  await tester.enterText(seatSearchField, text);
  await settleSpot(tester);
}

/// O teclado do iPhone cobrindo o pé da tela.
void openKeyboard(WidgetTester tester) {
  tester.view
    ..viewInsets = const FakeViewPadding(bottom: 336)
    ..padding = FakeViewPadding(top: tester.view.padding.top);
}

Future<void> closeKeyboard(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await settleSpot(tester);
}

Future<void> tapPerson(WidgetTester tester, String uid) async {
  await tester.tap(find.byKey(ValueKey('person-$uid')));
  await settleSpot(tester);
}

Future<void> tapRecent(WidgetTester tester, String uid) async {
  await tester.tap(find.byKey(ValueKey('recent-$uid')));
  await settleSpot(tester);
}

/// Toca no convite sem esperar a despedida passar.
Future<void> tapInvite(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('partner-seat-invite')));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

GoRouter _router(String? registrationId) {
  GoRoute stub(String path, String name, String text) => GoRoute(
    path: path,
    name: name,
    builder: (_, _) => Scaffold(body: Text(text)),
  );
  return GoRouter(
    initialLocation: '/parceiro',
    routes: [
      GoRoute(
        path: '/parceiro',
        builder: (_, _) => RegistrationPartnerPage(
          tournamentId: 't1',
          categoryId: 'c1',
          registrationId: registrationId,
          lgpdAccepted: true,
        ),
      ),
      stub(
        '/t/:tournamentId/inscricao',
        AppRouteNames.tournamentRegistration,
        'rota: inscrição',
      ),
      stub(
        '/t/:tournamentId/pagamento',
        AppRouteNames.tournamentRegistrationPayment,
        'rota: pagamento',
      ),
      stub('/t/:tournamentId', AppRouteNames.tournamentDetail, 'rota: torneio'),
    ],
  );
}
