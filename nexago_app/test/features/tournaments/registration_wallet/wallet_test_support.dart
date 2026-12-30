import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/live_activity/pix_live_activity_models.dart';
import 'package:nexago_app/core/live_activity/pix_live_activity_service.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/data/payment_service.dart';
import 'package:nexago_app/features/arenas/domain/payment_providers.dart';
import 'package:nexago_app/features/athlete/data/athlete_profile_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/cashback/application/cashback_providers.dart';
import 'package:nexago_app/features/cashback/domain/cashback_models.dart';
import 'package:nexago_app/features/squad/application/squad_providers.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';
import 'package:nexago_app/features/squad/domain/squad_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/registration_payment_method.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_pix_args.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_success_args.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_service_fee.dart';
import 'package:nexago_app/features/tournaments/presentation/registration_wallet/registration_wallet_page.dart';

import '../registration_spot/registration_terms_test_support.dart';

/// Cenas da carteira, com os dados do desenho aprovado: a Mari paga, a Bia é
/// a dupla.

const walletMe = 'mari';
const walletCpf = '12345678909';
const walletPixCode =
    '00020126580014br.gov.bcb.pix0136a1b2c3d4-0000-4000-8000-000000000000'
    '520400005303986540590.005802BR5910NEXAGO6013FLORIANOPOLIS62070503***'
    '6304ABCD';
const walletInvoice = 'https://pagamento.test/i/pay_c1';
const walletPhotoUrl = 'https://fotos.test/atleta.webp';

const walletPair = TournamentCategoryOffer(
  id: 'c1',
  name: 'Feminino Intermediário',
  entryFee: 180,
  maxTeams: 16,
  spotsTotal: 16,
  spotsLeft: 5,
  teamSize: 2,
);
const walletTeam = TournamentCategoryOffer(
  id: 'c1',
  name: 'Quarteto Feminino',
  entryFee: 240,
  maxTeams: 8,
  spotsTotal: 8,
  spotsLeft: 2,
  teamSize: 4,
);
const walletSolo = TournamentCategoryOffer(
  id: 'c1',
  name: 'Simples Feminino',
  entryFee: 90,
  maxTeams: 12,
  spotsTotal: 12,
  spotsLeft: 3,
  teamSize: 1,
);

const walletCardFee = CardFeeTerms(
  anticipationPercent: 1.33,
  processingPercent: 2.99,
  fixedReais: 0.49,
);
const walletFeeRule = TournamentServiceFeeRule(
  percent: 0,
  floorReais: 0,
  payer: TournamentServiceFeePayer.organizer,
  cardFee: walletCardFee,
);
const walletAthleteFeeRule = TournamentServiceFeeRule(
  percent: 5,
  floorReais: 0,
  payer: TournamentServiceFeePayer.athlete,
  cardFee: walletCardFee,
);

const walletCashbackOn = CashbackConfig(
  enabled: true,
  ratePercent: 2,
  maxShareOfFee: 0.5,
  minCashCents: 500,
  expiryMonths: 6,
  expiryWarningDays: 15,
);

const walletCode = SquadCodeCheck(
  ambassadorName: 'Clara Nunes',
  code: 'PRAIA5',
  origin: 'code',
  discountPct: 5,
  feePercent: null,
);

const walletNames = {
  'mari': 'Mari Costa',
  'bia': 'Bia Martins',
  'julia': 'Júlia Souza',
  'ana': 'Ana Lima',
};

AthleteProfile walletAthlete({String? cpf = walletCpf}) => AthleteProfile(
  id: walletMe,
  name: 'Mari Costa',
  nickname: 'Mari',
  sport: 'Vôlei de praia',
  level: 'Intermediário',
  city: 'Florianópolis',
  cpfCnpj: cpf,
);

/// Guarda o que a tela pediu ao servidor e responde o que o teste mandar.
class FakeWalletPayments implements PaymentService {
  FakeWalletPayments({
    this.feeRule = walletFeeRule,
    this.pix,
    this.card,
    this.error,
    this.freeError,
    this.gate,
    this.cancelGate,
    this.life = const Duration(minutes: 30),
  });

  final TournamentServiceFeeRule feeRule;

  /// O que o servidor devolve; sem isto, o preço da inscrição de R$ 180.
  final ArenaBookingPixPaymentResult Function(DateTime now, String type)? pix;
  final CardCheckoutPaymentResult Function(DateTime now, String type)? card;
  Object? error;
  final Object? freeError;

  /// Segura a resposta da cobrança.
  Completer<void>? gate;

  /// Segura a resposta do cancelamento.
  Completer<void>? cancelGate;
  final Duration life;

  late DateTime Function() now;

  /// Os preços da categoria da cena.
  late double fullReais;
  late double shareReais;

  final charges =
      <
        ({
          String method,
          String registrationId,
          String amountType,
          bool useCashback,
          String squadCode,
          String cpf,
        })
      >[];
  final opened = <String>[];
  final freeCalls = <String>[];
  final cancels = <String>[];
  int closes = 0;

  /// A ordem das conversas com o servidor.
  final log = <String>[];

  Future<void> _charge(
    String method,
    String registrationId,
    String type,
    bool useCashback,
    String? code,
    String? cpf,
  ) async {
    log.add('cobrar $method');
    charges.add((
      method: method,
      registrationId: registrationId,
      amountType: type,
      useCashback: useCashback,
      squadCode: code ?? '',
      cpf: cpf ?? '',
    ));
    await gate?.future;
    final error = this.error;
    if (error != null) throw error;
  }

  @override
  Future<TournamentServiceFeeRule> getTournamentServiceFee({
    required String tournamentId,
  }) async => feeRule;

  @override
  Future<ArenaBookingPixPaymentResult> createTournamentRegistrationPixPayment({
    required String registrationId,
    String? cpfCnpj,
    String amountType = 'share',
    bool useCashback = false,
    String? squadCode,
  }) async {
    await _charge(
      'pix',
      registrationId,
      amountType,
      useCashback,
      squadCode,
      cpfCnpj,
    );
    return pix?.call(now(), amountType) ??
        ArenaBookingPixPaymentResult(
          paymentId: 'pay_p${charges.length}',
          qrCode: walletPixCode,
          qrCodeBase64: '',
          expiresAt: now().add(life),
          amountToPayNowReais: amountType == 'full' ? fullReais : shareReais,
        );
  }

  @override
  Future<CardCheckoutPaymentResult> createTournamentRegistrationCardPayment({
    required String registrationId,
    String? cpfCnpj,
    String amountType = 'share',
    bool useCashback = false,
    String? squadCode,
  }) async {
    await _charge(
      'card',
      registrationId,
      amountType,
      useCashback,
      squadCode,
      cpfCnpj,
    );
    final isFull = amountType == 'full';
    return card?.call(now(), amountType) ??
        CardCheckoutPaymentResult(
          paymentId: 'pay_c${charges.length}',
          invoiceUrl: walletInvoice,
          expiresAt: now().add(life),
          amountReais: isFull ? fullReais : shareReais,
          chargedReais: isFull ? 188.52 : 94.52,
          cardFeeReais: isFull ? 8.52 : 4.52,
        );
  }

  @override
  Future<({String registrationId, bool isPaid, double squadFreeReais})>
  confirmSquadFreeTournamentRegistration({
    required String registrationId,
  }) async {
    freeCalls.add(registrationId);
    final error = freeError;
    if (error != null) throw error;
    return (
      registrationId: registrationId,
      isPaid: false,
      squadFreeReais: 90.0,
    );
  }

  @override
  Future<void> cancelPendingTournamentRegistrationPix({
    required String registrationId,
  }) async {
    log.add('cancelar');
    cancels.add(registrationId);
    await cancelGate?.future;
  }

  @override
  Future<void> openHostedCheckout(String url) async => opened.add(url);

  @override
  Future<void> closeHostedCheckout() async => closes++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeWalletSquad implements SquadRepository {
  FakeWalletSquad({
    this.check = SquadCodeCheck.none,
    this.link = SquadCodeCheck.none,
    this.error,
  });

  final SquadCodeCheck check;
  final SquadCodeCheck link;
  final Object? error;
  final calls = <String>[];

  @override
  Future<SquadCodeCheck> checkCode({
    required String code,
    required List<String> athleteUids,
    required String registrationId,
    String purpose = 'registration',
    String? arenaId,
  }) async {
    calls.add(code);
    if (code.isEmpty) return link;
    final error = this.error;
    if (error != null) throw error;
    return check;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeWalletInvites implements TournamentPartnerInviteService {
  final cancelled = <String>[];
  final requested = <String>[];
  final contacted = <String>[];
  final left = <String>[];

  @override
  Future<void> cancelRegistration(String registrationId) async =>
      cancelled.add(registrationId);

  @override
  Future<void> requestRegistrationCancellation({
    required String registrationId,
    required String reason,
  }) async => requested.add(reason);

  @override
  Future<void> leaveTeamRegistration(String registrationId) async =>
      left.add(registrationId);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #organizerContact) {
      contacted.add('${invocation.positionalArguments.first}');
      throw TournamentPartnerInviteException('Contato indisponível.');
    }
    return super.noSuchMethod(invocation);
  }
}

class FakeWalletProfiles implements AthleteProfileRepository {
  final saved = <AthleteProfile>[];

  @override
  Future<void> saveProfile(AthleteProfile profile) async => saved.add(profile);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeWalletActivity implements PixLiveActivityService {
  final started = <PixLiveActivityRequest>[];
  final ended = <(String, PixLiveActivityOutcome)>[];

  @override
  Future<void> start(PixLiveActivityRequest request) async =>
      started.add(request);

  @override
  Future<void> end(String paymentId, PixLiveActivityOutcome outcome) async =>
      ended.add((paymentId, outcome));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Uma cena da carteira: tudo o que a cerca, e o que ela pediu.
class WalletScene {
  WalletScene({
    TournamentCategoryOffer? category = walletPair,
    this.tournamentName = 'Open de Verão Areia Viva',
    this.dateLabel = '16–17 Jan',
    this.venue = 'Arena Areia Viva',
    this.coverUrl,
    this.photoUrl,
    this.names = walletNames,
    this.uids = const [walletMe, 'bia'],
    this.paidUids = const [],
    this.paidAmount = 0,
    this.isPaid = false,
    this.isPartnerPending = false,
    this.teamName,
    this.captain = walletMe,
    this.request,
    this.left = const Duration(seconds: 1664),
    this.holdMinutes = 30,
    this.cpf = walletCpf,
    this.cashbackCents = 1200,
    this.cashback = walletCashbackOn,
    this.methods = allRegistrationPaymentMethods,
    this.amountType = 'share',
    this.isAmountOpen = true,
    this.canAccess = true,
    this.hasInvite = false,
    FakeWalletPayments? payments,
    FakeWalletSquad? squad,
  }) : categoryOffer = category,
       payments = payments ?? FakeWalletPayments(),
       squad = squad ?? FakeWalletSquad(check: walletCode);

  /// `null` quando o torneio não carregou.
  final TournamentCategoryOffer? categoryOffer;
  TournamentCategoryOffer get category => categoryOffer ?? walletPair;
  final String tournamentName;
  final String dateLabel;
  final String venue;
  final String? coverUrl;
  final String? photoUrl;
  final Map<String, String> names;
  final List<String> uids;
  final List<String> paidUids;
  final double paidAmount;
  final bool isPaid;
  final bool isPartnerPending;
  final String? teamName;
  final String captain;
  final RegistrationCancellationRequest? request;

  /// Quanto falta para a vaga vencer; `null` com o prazo desligado.
  final Duration? left;
  final int holdMinutes;
  final String? cpf;
  final int cashbackCents;
  final CashbackConfig cashback;
  final List<RegistrationPaymentMethod> methods;
  final String amountType;
  final bool isAmountOpen;
  final bool canAccess;
  final bool hasInvite;
  final FakeWalletPayments payments;
  final FakeWalletSquad squad;

  final invites = FakeWalletInvites();
  final profiles = FakeWalletProfiles();
  final activity = FakeWalletActivity();
  final routes = <String>[];
  final copied = <String>[];
  final shared = <String>[];
  TournamentRegistrationSuccessArgs? success;

  final feed = StreamController<TournamentRegistrationSnapshot?>.broadcast();
  final athletes = StreamController<AthleteProfile?>.broadcast();
  late TournamentRegistrationSnapshot snapshot;
  late DateTime Function() now;
  late final ProviderContainer container;

  TournamentRegistrationSnapshot snap({
    List<String>? uids,
    List<String>? paidUids,
    double? paidAmount,
    bool? isPaid,
    bool? isPartnerPending,
    DateTime? holdExpiresAt,
    RegistrationCancellationRequest? request,
  }) => TournamentRegistrationSnapshot(
    registrationId: 'reg-1',
    isPaid: isPaid ?? this.isPaid,
    paidAmount: paidAmount ?? this.paidAmount,
    sharePaidUids: paidUids ?? this.paidUids,
    partnerPending: isPartnerPending ?? this.isPartnerPending,
    cancellationRequest: request ?? this.request,
    teamSize: category.rosterSize >= 3 ? category.rosterSize : null,
    teamName: teamName,
    captainUid: captain,
    player1Id: captain,
    participantUids: uids ?? this.uids,
    holdExpiresAt: holdExpiresAt ?? _hold,
  );

  DateTime? _hold;

  /// A inscrição mudou no servidor.
  Future<void> update(
    WidgetTester tester,
    TournamentRegistrationSnapshot next,
  ) async {
    snapshot = next;
    feed.add(next);
    await settleSpot(tester);
  }

  /// A parte da Mari caiu.
  Future<void> payMine(WidgetTester tester) =>
      update(tester, snap(paidUids: [walletMe], paidAmount: 90));

  /// Todo mundo pagou.
  Future<void> payAll(WidgetTester tester) =>
      update(tester, snap(paidUids: uids, paidAmount: 180, isPaid: true));

  TournamentRegistrationPixArgs get args {
    final total = category.entryFee;
    final share = total / category.rosterSize;
    return TournamentRegistrationPixArgs(
      registrationId: 'reg-1',
      tournamentId: 't1',
      tournamentName: tournamentName,
      categoryName: category.name,
      shareAmountReais: amountType == 'full' ? total : share,
      amountType: amountType,
      ownShareReais: share,
      holdExpiresAt: _hold,
      holdMinutes: holdMinutes,
      onlinePaymentMethods: methods,
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    Size size = spotPhone,
    EdgeInsets safeArea = spotPhoneSafe,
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
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    _listenToPlatform(tester);

    // O relógio da tela anda junto com o `pump`.
    final start = tester.binding.clock.now();
    now = () => spotNow.add(tester.binding.clock.now().difference(start));
    payments
      ..now = now
      ..fullReais = category.entryFee
      ..shareReais = category.entryFee / category.rosterSize;
    final left = this.left;
    _hold = left == null ? null : spotNow.add(left);
    snapshot = snap();

    final router = _router();
    addTearDown(router.dispose);
    container = ProviderContainer(overrides: _overrides());
    addTearDown(container.dispose);
    addTearDown(feed.close);
    addTearDown(athletes.close);
    container.listen(
      tournamentRegistrationSuccessHandledIdsProvider,
      (_, _) {},
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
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
    await settleSpot(tester);
  }

  void _listenToPlatform(WidgetTester tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      if (call.method == 'HapticFeedback.vibrate') copied.add('vibrou');
      return null;
    });
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    messenger.setMockMethodCallHandler(share, (call) async {
      shared.add((call.arguments as Map)['text'] as String);
      return 'ok';
    });
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(SystemChannels.platform, null)
        ..setMockMethodCallHandler(share, null);
    });
  }

  List<Override> _overrides() => [
    firebaseAuthProvider.overrideWithValue(
      MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: walletMe)),
    ),
    // Sem uid, "já vistas" fica em memória.
    authProvider.overrideWith((ref) => Stream.value(null)),
    registrationSpotClockProvider.overrideWithValue(() => now()),
    tournamentAccessStateProvider.overrideWith(
      (ref) => TournamentAccessState(
        canAccess: canAccess,
        onboardingCompleted: canAccess,
        isProfileComplete: canAccess,
        blockMessage: canAccess ? null : 'Complete seu perfil para pagar.',
        missingStepTitles: const [],
      ),
    ),
    athleteProfileProvider.overrideWith((ref) async* {
      yield walletAthlete(cpf: cpf);
      yield* athletes.stream;
    }),
    athleteProfileRepositoryProvider.overrideWithValue(profiles),
    tournamentDetailProvider('t1').overrideWith(
      (ref) => Stream.value(
        categoryOffer == null
            ? null
            : spotTournament(
                category: category,
                name: tournamentName,
                dateLabel: dateLabel,
                location: venue,
                coverUrl: coverUrl,
              ),
      ),
    ),
    tournamentRegistrationSnapshotProvider('reg-1').overrideWith((ref) async* {
      yield snapshot;
      yield* feed.stream;
    }),
    inviterTournamentPartnerInvitesProvider.overrideWith(
      (ref) => Stream.value([
        if (hasInvite)
          TournamentPartnerInvite(
            id: 'i1',
            tournamentId: 't1',
            categoryId: 'c1',
            inviterUid: walletMe,
            inviterName: 'Mari Costa',
            inviteeUid: 'bia',
            inviteeName: 'Bia Martins',
            status: 'pending',
            createdAt: DateTime.now(),
            expiresAt: DateTime.now().add(const Duration(days: 2)),
          ),
      ]),
    ),
    registrationRosterProfilesProvider.overrideWith(
      (ref, key) async => {
        for (final uid in key.split(','))
          if (names[uid] != null)
            uid: AppUserProfile(
              uid: uid,
              fullName: names[uid],
              profilePhotoUrl: uid == 'bia' ? photoUrl : null,
            ),
      },
    ),
    paymentServiceProvider.overrideWithValue(payments),
    squadRepositoryProvider.overrideWithValue(squad),
    tournamentPartnerInviteServiceProvider.overrideWithValue(invites),
    pixLiveActivityServiceProvider.overrideWithValue(activity),
    cashbackConfigProvider.overrideWith((ref) => Stream.value(cashback)),
    cashbackWalletProvider.overrideWith(
      (ref) => Stream.value(CashbackWallet(availableCents: cashbackCents)),
    ),
  ];

  GoRouter _router() {
    GoRoute stub(String path, String name) => GoRoute(
      path: path,
      name: name,
      builder: (_, state) {
        final extra = state.extra;
        if (extra is TournamentRegistrationSuccessArgs) success = extra;
        return _Stub('rota: $name', onOpen: () => routes.add(name));
      },
    );
    return GoRouter(
      initialLocation: '/inicio/pagar',
      routes: [
        GoRoute(
          path: '/inicio',
          builder: (_, _) => const Scaffold(body: Text('rota: antes')),
          routes: [
            GoRoute(
              path: 'pagar',
              builder: (_, _) => RegistrationWalletPage(
                args: args,
                categoryId: 'c1',
                isAmountOpen: isAmountOpen,
              ),
            ),
          ],
        ),
        stub(
          '/t/:tournamentId/parceiro',
          AppRouteNames.tournamentRegistrationPartner,
        ),
        stub(
          '/t/:tournamentId/sucesso',
          AppRouteNames.tournamentRegistrationSuccess,
        ),
        stub(
          '/t/:tournamentId/r/:registrationId',
          AppRouteNames.tournamentRegistrationDetail,
        ),
        stub('/t/:tournamentId', AppRouteNames.tournamentDetail),
        stub('/meus', AppRouteNames.myTournaments),
      ],
    );
  }
}

class _Stub extends StatefulWidget {
  const _Stub(this.text, {required this.onOpen});

  final String text;
  final VoidCallback onOpen;

  @override
  State<_Stub> createState() => _StubState();
}

class _StubState extends State<_Stub> {
  @override
  void initState() {
    super.initState();
    widget.onOpen();
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: Text(widget.text));
}

Finder walletKey(String key) => find.byKey(Key(key));

Future<void> tapWallet(WidgetTester tester, String key) async {
  await tester.tap(walletKey(key));
  await settleSpot(tester);
}

/// Toca o cartão de trás na parte que fica à vista.
Future<void> swapTo(WidgetTester tester, String card) async {
  final box = tester.getRect(walletKey('wallet-behind-$card'));
  await tester.tapAt(box.topCenter + const Offset(0, 24));
  await settleSpot(tester);
}

Future<void> settleWallet(WidgetTester tester) => settleSpot(tester);

const walletPendingRequest = RegistrationCancellationRequest(
  status: RegistrationCancellationStatus.pending,
  reason: 'Lesão no ombro',
  responseNote: '',
);

/// O benefício do próprio embaixador.
FakeWalletSquad walletAmbassador(SquadOwnPerk perk) => FakeWalletSquad(
  link: SquadCodeCheck(
    ambassadorName: null,
    code: null,
    origin: null,
    discountPct: 0,
    feePercent: null,
    ownPerk: perk,
  ),
);
