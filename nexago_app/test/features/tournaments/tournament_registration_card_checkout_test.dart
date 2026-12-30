import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/formatting/app_currency_format.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/data/payment_service.dart';
import 'package:nexago_app/features/arenas/domain/payment_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/cashback/application/cashback_providers.dart';
import 'package:nexago_app/features/cashback/domain/cashback_models.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/registration_payment_method.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_pix_args.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_service_fee.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_registration_pix_page.dart';

const _invoiceUrl = 'https://www.asaas.com/i/pay_c1';

void main() {
  testWidgets('oferece PIX e cartão; PIX vem marcado e o fluxo de sempre segue',
      (tester) async {
    final service = _FakeCardPaymentService();
    await _abrir(tester, service: service);

    expect(find.byKey(_atrasCartao), findsOneWidget);
    _botao('Gerar Pix de ${formatBRL(100)}');
  });

  testWidgets(
      'cartão: abre a cobrança com o mesmo payload e o checkout do Asaas',
      (tester) async {
    final service = _FakeCardPaymentService(charged: 90);
    await _abrir(tester, service: service);

    await _pagarNoCartao(tester);

    expect(service.cardCalls.single, (
      registrationId: 'reg-1',
      cpfCnpj: '52998224725',
      amountType: 'full',
    ));
    expect(service.openedUrls, [_invoiceUrl]);
    expect(find.text('Página segura do Asaas'), findsOneWidget);
    _botao('Abrir pagamento seguro');
    // O verso mostra o que o cartão cobra, não o preço.
    expect(find.bySemanticsLabel(formatBRL(90)), findsOneWidget);
  });

  testWidgets('fechou o navegador sem pagar: reabre o mesmo checkout',
      (tester) async {
    final service = _FakeCardPaymentService();
    await _abrir(tester, service: service);
    await _pagarNoCartao(tester);

    await _tocar(tester, 'wallet-action');

    expect(service.openedUrls, [_invoiceUrl, _invoiceUrl]);
    expect(service.cardCalls, hasLength(1));
  });

  testWidgets('cancelar e trocar o meio: cancela a cobrança e volta ao seletor',
      (tester) async {
    final service = _FakeCardPaymentService();
    await _abrir(tester, service: service);
    await _pagarNoCartao(tester);

    await _tocar(tester, 'wallet-change');

    expect(service.cancelCalls, 1);
    expect(find.text('Página segura do Asaas'), findsNothing);
    expect(find.byKey(_atrasCartao), findsOneWidget);
    _botao('Gerar Pix de ${formatBRL(100)}');
  });

  testWidgets('cartão aprovado com o checkout aberto: fecha o navegador',
      (tester) async {
    final service = _FakeCardPaymentService();
    final registration = StreamController<TournamentRegistrationSnapshot>();
    addTearDown(registration.close);
    await _abrir(tester, service: service, registration: registration);
    await _pagarNoCartao(tester);

    registration.add(
      _snapshot(sharePaidUids: const ['atleta-1']),
    );
    await _assentar(tester);

    // A tela agora fica: a parte está paga e falta a da dupla.
    expect(service.closeCalls, 1);
    expect(find.text('Sua vaga está paga'), findsOneWidget);
    expect(find.byType(TournamentRegistrationPixPage), findsOneWidget);
  });

  testWidgets('cobrança do cartão venceu: fecha o checkout e avisa',
      (tester) async {
    final service = _FakeCardPaymentService(
      expiresIn: const Duration(seconds: 2),
    );
    await _abrir(tester, service: service);
    await _pagarNoCartao(tester);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(service.cancelCalls, 1);
    expect(service.closeCalls, 1);
    expect(
      find.text('O pagamento com cartão venceu. Abra outro para pagar.'),
      findsOneWidget,
    );
  });

  group('formas aceitas e taxas do cartão', () {
    const taxaDoCartao = TournamentServiceFeeRule(
      percent: 0,
      floorReais: 0,
      payer: TournamentServiceFeePayer.organizer,
      cardFee: CardFeeTerms(
        anticipationPercent: 1.33,
        processingPercent: 2.99,
        fixedReais: 0.49,
      ),
    );

    testWidgets('só cartão: sem escolha, o botão já é o do cartão',
        (tester) async {
      final service = _FakeCardPaymentService();
      await _abrir(
        tester,
        service: service,
        methods: const [RegistrationPaymentMethod.card],
      );

      expect(find.byKey(_atrasPix), findsNothing);
      expect(find.text('Cartão de crédito'), findsOneWidget);
      _botao('Pagar ${formatBRL(100)} no cartão');

      await _confirmar(tester);

      expect(service.cardCalls, hasLength(1));
    });

    testWidgets('só Pix: sem o cartão e o fluxo do PIX', (tester) async {
      await _abrir(
        tester,
        service: _FakeCardPaymentService(feeRule: taxaDoCartao),
        methods: const [RegistrationPaymentMethod.pix],
      );

      expect(find.byKey(_atrasCartao), findsNothing);
      expect(find.text('Este torneio recebe só por Pix'), findsOneWidget);
      expect(find.textContaining('taxas'), findsNothing);
      _botao('Gerar Pix de ${formatBRL(100)}');
    });

    testWidgets(
        'os dois com taxa: Pix marcado e mais barato; no cartão o resumo e '
        'o botão levam as taxas', (tester) async {
      final service = _FakeCardPaymentService(
        feeRule: taxaDoCartao,
        charged: 104.96,
        cardFee: 4.96,
      );
      await _abrir(tester, service: service);
      await tester.pump();

      _botao('Gerar Pix de ${formatBRL(100)}');
      expect(find.text('Sem taxas do cartão'), findsOneWidget);
      // Pix na frente: a taxa só aparece no cartão de trás.
      expect(find.text('${formatBRL(4.96)} de taxas'), findsOneWidget);
      final conta =
          '${formatBRL(100)} + ${formatBRL(4.96)} de taxas do cartão';
      expect(find.text(conta), findsNothing);

      await _escolherCartao(tester);

      expect(find.text(conta), findsOneWidget);
      expect(find.text('${formatBRL(4.96)} a menos'), findsOneWidget);
      _botao('Pagar ${formatBRL(104.96)} no cartão');

      await _confirmar(tester);

      // Depois da cobrança vale o que o servidor devolveu.
      expect(find.bySemanticsLabel(formatBRL(104.96)), findsOneWidget);
      expect(find.text(conta), findsOneWidget);
    });
  });
}

/// Dublê do serviço só com o caminho do cartão.
class _FakeCardPaymentService implements PaymentService {
  _FakeCardPaymentService({
    this.charged,
    this.cardFee = 0,
    this.feeRule = TournamentServiceFeeRule.none,
    this.expiresIn = const Duration(minutes: 15),
  });

  final double? charged;
  final double cardFee;
  final TournamentServiceFeeRule feeRule;
  final Duration expiresIn;
  final cardCalls =
      <({String registrationId, String? cpfCnpj, String amountType})>[];
  final openedUrls = <String>[];
  var closeCalls = 0;
  var cancelCalls = 0;

  @override
  Future<CardCheckoutPaymentResult>
  createTournamentRegistrationCardPayment({
    required String registrationId,
    String? cpfCnpj,
    String amountType = 'share',
    bool useCashback = false,
    String? squadCode,
  }) async {
    cardCalls.add((
      registrationId: registrationId,
      cpfCnpj: cpfCnpj,
      amountType: amountType,
    ));
    return CardCheckoutPaymentResult(
      paymentId: 'pay_c1',
      invoiceUrl: _invoiceUrl,
      expiresAt: DateTime.now().add(expiresIn),
      amountReais: 100,
      chargedReais: charged,
      cardFeeReais: cardFee,
      cardFeePercent: cardFee > 0 ? 1.33 : 0,
    );
  }

  @override
  Future<TournamentServiceFeeRule> getTournamentServiceFee({
    required String tournamentId,
  }) async =>
      feeRule;

  @override
  Future<void> openHostedCheckout(String url) async => openedUrls.add(url);

  @override
  Future<void> closeHostedCheckout() async => closeCalls++;

  @override
  Future<void> cancelPendingTournamentRegistrationPix({
    required String registrationId,
  }) async =>
      cancelCalls++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TournamentRegistrationSnapshot _snapshot({
  List<String> sharePaidUids = const [],
}) {
  return TournamentRegistrationSnapshot(
    registrationId: 'reg-1',
    isPaid: false,
    paidAmount: 0,
    sharePaidUids: sharePaidUids,
    holdExpiresAt: DateTime.now().add(const Duration(minutes: 20)),
  );
}

/// Abre a tela de cobrança por cima de uma rota inicial, para o `pop` do
/// pagamento confirmado ter para onde voltar.
Future<void> _abrir(
  WidgetTester tester, {
  required _FakeCardPaymentService service,
  StreamController<TournamentRegistrationSnapshot>? registration,
  List<RegistrationPaymentMethod> methods = allRegistrationPaymentMethods,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final args = TournamentRegistrationPixArgs(
    registrationId: 'reg-1',
    tournamentId: 't1',
    tournamentName: 'Copa Teste',
    categoryName: 'Dupla Masculina',
    shareAmountReais: 100,
    amountType: 'full',
    holdExpiresAt: DateTime.now().add(const Duration(minutes: 20)),
    holdMinutes: 30,
    onlinePaymentMethods: methods,
  );
  final router = GoRouter(
    initialLocation: '/pagar',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('inscrição')),
        routes: [
          GoRoute(
            path: 'pagar',
            builder: (_, _) => TournamentRegistrationPixPage(args: args),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firebaseAuthProvider.overrideWithValue(
          MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: 'atleta-1'),
          ),
        ),
        tournamentAccessStateProvider.overrideWith(
          (ref) => const TournamentAccessState(
            canAccess: true,
            onboardingCompleted: true,
            isProfileComplete: true,
            blockMessage: null,
            missingStepTitles: [],
          ),
        ),
        athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
        tournamentRegistrationSnapshotProvider('reg-1').overrideWith(
          (ref) => registration?.stream ?? Stream.value(_snapshot()),
        ),
        paymentServiceProvider.overrideWithValue(service),
        cashbackConfigProvider.overrideWith(
          (ref) => Stream.value(CashbackConfig.fallback),
        ),
        cashbackWalletProvider.overrideWith(
          (ref) => Stream.value(CashbackWallet(availableCents: 0)),
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.dark,
        routerConfig: router,
        builder: (_, child) => AppTextScale(child: child!),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _pagarNoCartao(WidgetTester tester) async {
  await _escolherCartao(tester);
  _botao('Pagar ${formatBRL(100)} no cartão');
  await _confirmar(tester);
}

const _atrasCartao = Key('wallet-behind-card');
const _atrasPix = Key('wallet-behind-pix');

/// Toca o cartão de trás no pedaço à vista.
Future<void> _escolherCartao(WidgetTester tester) async {
  final atras = tester.getRect(find.byKey(_atrasCartao));
  await tester.tapAt(atras.topCenter + const Offset(0, 24));
  await _assentar(tester);
}

/// Sem CPF no perfil: o botão pede o CPF e, com ele, cobra.
Future<void> _confirmar(WidgetTester tester) async {
  await _tocar(tester, 'wallet-action');
  await tester.enterText(
    find.byKey(const Key('wallet-document-field')),
    '52998224725',
  );
  await tester.pump();
  await _tocar(tester, 'wallet-action');
}

Future<void> _tocar(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await _assentar(tester);
}

Future<void> _assentar(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void _botao(String texto) => expect(
  find.descendant(
    of: find.byKey(const Key('wallet-action')),
    matching: find.text(texto),
  ),
  findsOneWidget,
);
