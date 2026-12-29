import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/registration_wizard/registration_terms_page.dart';

/// Cenas da tela de condições, com o exemplo do desenho aprovado.

/// Terça, 29 de dezembro, 11h40.
final spotNow = DateTime(2026, 12, 29, 11, 40);
final spotClosesAt = DateTime(2027, 1, 13, 23, 59);

const spotCoverUrl = 'https://fotos.test/torneio.webp';
const spotAvatarUrl = 'https://fotos.test/atleta.webp';

const pairCategory = TournamentCategoryOffer(
  id: 'c1',
  name: 'Dupla Feminina Intermediário',
  entryFee: 180,
  maxTeams: 16,
  spotsTotal: 16,
  spotsLeft: 5,
  teamSize: 2,
);

const soloCategory = TournamentCategoryOffer(
  id: 'c1',
  name: 'Rainha da Praia Intermediário',
  entryFee: 90,
  maxTeams: 12,
  spotsTotal: 12,
  spotsLeft: 3,
  teamSize: 1,
);

const teamCategory = TournamentCategoryOffer(
  id: 'c1',
  name: 'Quarteto Feminino Intermediário',
  entryFee: 320,
  maxTeams: 8,
  spotsTotal: 8,
  spotsLeft: 2,
  teamSize: 4,
);

TournamentDetail spotTournament({
  TournamentCategoryOffer category = pairCategory,
  bool requireFormedPair = false,
  String name = 'Open de Verão Areia Viva',
  String dateLabel = '16–17 Jan',
  String location = 'Arena Areia Viva',
  String? coverUrl,
  String sport = 'beachVolleyball',
  bool hasDeadline = true,
}) => TournamentDetail(
  id: 't1',
  name: name,
  location: location,
  city: 'Florianópolis',
  dateLabel: dateLabel,
  startDate: DateTime(2027, 1, 16),
  endDate: DateTime(2027, 1, 17),
  categories: const [],
  format: TournamentFormat.dupla,
  priceLabel: r'R$ 180',
  priceValue: 180,
  spotsLeft: 5,
  spotsTotal: 16,
  status: TournamentListingStatus.open,
  featured: false,
  enrolledCount: 0,
  liveMatchesNow: 0,
  categoryOffers: [category],
  sport: sport,
  imageUrl: coverUrl,
  requireFormedPair: requireFormedPair,
  registrationClosesAt: hasDeadline ? spotClosesAt : null,
);

/// O torneio comprido, sem capa e sem prazo.
final longSpotTournament = spotTournament(
  name:
      'Circuito Catarinense de Vôlei de Praia 2027 · '
      '3ª Etapa Grande Florianópolis',
  dateLabel: '6–7 Fev',
  location: 'Centro de Treinamento Praia Brava',
  requireFormedPair: true,
  hasDeadline: false,
);

AthleteProfile spotAthlete({String? avatarUrl}) => AthleteProfile(
  id: 'bia',
  name: 'Bia Martins',
  nickname: 'Bia',
  avatarUrl: avatarUrl,
  sport: 'Vôlei de praia',
  level: 'Intermediário',
  city: 'Florianópolis',
);

/// O convite do exemplo, com datas fixas: a validade real é a do relógio do
/// aparelho.
class SpotInvite extends TournamentPartnerInvite {
  SpotInvite({super.isTeamInvite})
    : super(
        id: 'convite-1',
        tournamentId: 't1',
        categoryId: 'c1',
        inviterUid: 'carol',
        inviterName: 'Carol Duarte',
        inviteeUid: 'bia',
        inviteeName: 'Bia Martins',
        status: 'pending',
        createdAt: DateTime(2026, 12, 29, 9),
        expiresAt: DateTime(2026, 12, 31, 9),
        hasCreatedAt: true,
      );

  @override
  bool get isExpired => false;
}

/// Responde ao "guardar a vaga" quando o teste mandar.
class FakeSpotServer implements TournamentPartnerInviteService {
  int calls = 0;

  /// Com ele, a inscrição fica no ar até completar.
  Completer<String>? pending;

  /// Com ele, a inscrição falha.
  Object? failure;

  @override
  Future<String> registerSolo({
    required String tournamentId,
    required String categoryId,
    TournamentUniformSelection? uniform,
    bool lgpdAccepted = false,
  }) async {
    calls++;
    final error = failure;
    if (error != null) throw error;
    return pending?.future ?? 'reg-novo';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

const spotPhone = Size(390, 844);
const spotPhoneSafe = EdgeInsets.only(top: 59, bottom: 34);

/// Fontes reais: a de teste é mais larga e acusa estouro que não existe no
/// aparelho.
Future<void> loadSpotFonts() async {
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

/// Abre a tela; as rotas para onde ela leva viram um texto com o destino.
Future<void> pumpSpot(
  WidgetTester tester, {
  required TournamentDetail tournament,
  AthleteProfile? athlete,
  TournamentPartnerInvite? invite,
  FakeSpotServer? server,
  Size size = spotPhone,
  EdgeInsets safeArea = spotPhoneSafe,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = _router();
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tournamentDetailProvider(
          't1',
        ).overrideWith((ref) => Stream.value(tournament)),
        pendingTournamentPartnerInvitesProvider.overrideWith(
          (ref) => Stream.value([?invite]),
        ),
        tournamentPartnerInviteServiceProvider.overrideWithValue(
          server ?? FakeSpotServer(),
        ),
        athleteProfileProvider.overrideWith((ref) => Stream.value(athlete)),
        registrationSpotClockProvider.overrideWithValue(() => spotNow),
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
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: AppTextScale(child: child!),
        ),
      ),
    ),
  );
  await settleSpot(tester);
}

/// Deixa os dados e as animações curtas assentarem, sem esperar o arco parar.
Future<void> settleSpot(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

GoRouter _router() {
  GoRoute stub(String path, String name, String text) => GoRoute(
    path: path,
    name: name,
    builder: (_, _) => Scaffold(body: Text(text)),
  );
  return GoRouter(
    initialLocation: '/condicoes',
    routes: [
      GoRoute(
        path: '/condicoes',
        builder: (_, _) => const RegistrationTermsPage(
          tournamentId: 't1',
          categoryId: 'c1',
          lgpdAccepted: true,
        ),
      ),
      stub(
        '/t/:tournamentId/parceiro',
        AppRouteNames.tournamentRegistrationPartner,
        'rota: parceiro',
      ),
      stub(
        '/t/:tournamentId/inscricao',
        AppRouteNames.tournamentRegistration,
        'rota: inscrição',
      ),
      stub(
        '/convite/:inviteId',
        AppRouteNames.tournamentPartnerInvite,
        'rota: convite',
      ),
      stub('/t/:tournamentId', AppRouteNames.tournamentDetail, 'rota: torneio'),
    ],
  );
}
