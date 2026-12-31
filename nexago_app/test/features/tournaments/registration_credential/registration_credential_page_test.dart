import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_registration_progress_providers.dart';
import 'package:nexago_app/features/tournaments/data/my_tournament_registrations_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_uniform_selection.dart';
import 'package:nexago_app/features/tournaments/presentation/registration_credential/registration_credential_page.dart';
import 'package:nexago_app/features/tournaments/presentation/registration_credential/registration_credential_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_credential/credential_atoms.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts;
import 'credential_samples.dart';

MyTournamentRegistration _listed(RegistrationCredential c) =>
    MyTournamentRegistration(
      registrationId: c.registrationId,
      tournamentId: c.tournamentId,
      tournamentName: c.tournamentName,
      dateLabel: c.dateLabel,
      statusLabel: '',
      isPaid: c.isPaid,
      categoryId: c.categoryId,
    );

class _FakeInvites implements TournamentPartnerInviteService {
  final cancelled = <String>[];
  final requests = <String>[];
  final uniforms = <TournamentUniformSelection>[];
  Exception? failure;

  /// Segura a resposta, como a rede faz.
  Completer<void>? gate;

  @override
  Future<void> cancelRegistration(String id) async {
    if (failure != null) throw failure!;
    cancelled.add(id);
    await gate?.future;
  }

  @override
  Future<void> requestRegistrationCancellation({
    required String registrationId,
    required String reason,
  }) async {
    if (failure != null) throw failure!;
    requests.add(reason);
  }

  @override
  Future<void> setRegistrationUniform({
    required String registrationId,
    required TournamentUniformSelection uniform,
  }) async => uniforms.add(uniform);

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

/// A rota aberta por último, com o que foi junto.
class _Trail {
  String? name;
  Map<String, String> path = const {};
  Map<String, String> query = const {};
}

const _destinations = {
  AppRouteNames.tournamentRegistration: '/i/:tournamentId',
  AppRouteNames.tournamentRegistrationPartner: '/p/:tournamentId',
  AppRouteNames.tournamentFocus: '/f/:tournamentId',
  AppRouteNames.tournamentBracket: '/b/:tournamentId',
  AppRouteNames.tournamentDetail: '/t/:tournamentId',
  AppRouteNames.tournamentRegistrationSuccess: '/s/:tournamentId',
  AppRouteNames.tournamentSubstitutionWizard:
      '/w/:tournamentId/:registrationId',
  AppRouteNames.tournamentSubstitutionStatus: '/a/:tournamentId/:inviteId',
  AppRouteNames.athleteProfile: '/u',
};

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is CredentialPressable && w.label == label);

Finder _starting(String label) => find.byWidgetPredicate(
  (w) => w is CredentialPressable && w.label.startsWith(label),
);

void main() {
  setUpAll(loadSpotFonts);

  late _FakeInvites invites;
  late _Trail trail;

  Future<void> open(
    WidgetTester tester,
    List<RegistrationCredential> all, {
    String? id,
    Object? error,
    DateTime? now,
    DateTime Function()? clock,
    Stream<List<MyTournamentRegistration>>? listed,
  }) async {
    invites = _FakeInvites();
    trail = _Trail();
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => RegistrationCredentialPage(
            tournamentId: 't1',
            registrationId: id,
          ),
        ),
        for (final entry in _destinations.entries)
          GoRoute(
            path: entry.value,
            name: entry.key,
            builder: (_, state) {
              trail
                ..name = entry.key
                ..path = state.pathParameters
                ..query = state.uri.queryParameters;
              return const Scaffold(body: Text('destino'));
            },
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(
            (ref) => Stream.value(MockUser(uid: 'mari')),
          ),
          credentialClockProvider.overrideWithValue(
            clock ?? () => now ?? credentialNow,
          ),
          myTournamentRegistrationsProvider.overrideWith(
            (ref) => error != null
                ? Stream.error(error)
                : listed ?? Stream.value([for (final c in all) _listed(c)]),
          ),
          athleteHomeInProgressRegistrationsProvider.overrideWith(
            (ref) async => const [],
          ),
          tournamentDetailProvider.overrideWith(
            (ref, id) => Stream.value(null),
          ),
          registrationCredentialProvider.overrideWith(
            (ref, id) =>
                AsyncData(all.where((c) => c.registrationId == id).firstOrNull),
          ),
          tournamentPartnerInviteServiceProvider.overrideWithValue(invites),
        ],
        child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> flip(WidgetTester tester) async {
    await tester.dragFrom(const Offset(230, 400), const Offset(-190, 0));
    await tester.pumpAndSettle();
  }

  final unpaid = sampleCredential(
    isPaid: false,
    people: [mari(paid: false), bia(paid: false)],
  );

  testWidgets('sem escolha, abre na inscrição que pede algo', (tester) async {
    await open(tester, [
      sampleCredential(id: 'ok', categoryName: 'Misto Livre'),
      sampleCredential(
        id: 'devendo',
        isPaid: false,
        people: [mari(paid: false), bia(paid: false)],
      ),
    ]);
    expect(_button('Ir para o pagamento'), findsOneWidget);

    // A outra fica no canto; o toque troca as duas de lugar.
    await tap(tester, _starting('Ver Misto Livre'));
    expect(find.text('Misto Livre'), findsOneWidget);
    expect(_button('Ir para o pagamento'), findsNothing);
    expect(_starting('Ver Feminino Intermediário'), findsOneWidget);
  });

  testWidgets('com id na rota, abre nela', (tester) async {
    await open(tester, [
      unpaid,
      sampleCredential(id: 'ok', categoryName: 'Misto Livre'),
    ], id: 'ok');
    expect(find.text('Misto Livre'), findsOneWidget);
  });

  testWidgets('pagar retoma a inscrição certa', (tester) async {
    await open(tester, [unpaid]);
    await tap(tester, _button('Ir para o pagamento'));
    expect(trail.name, AppRouteNames.tournamentRegistration);
    expect(trail.query['registrationId'], 'r1');
    expect(trail.query['categoryId'], 'c1');
  });

  testWidgets('lugar aberto convida pela doca e pela credencial de trás', (
    tester,
  ) async {
    final alone = sampleCredential(
      isPaid: false,
      isPartnerPending: true,
      people: [mari()],
    );
    await open(tester, [alone]);
    await tap(tester, _button('Convidar alguém para a dupla'));
    expect(trail.name, AppRouteNames.tournamentRegistrationPartner);
    expect(trail.query['registrationId'], 'r1');
  });

  testWidgets('a credencial de trás abre o perfil da dupla', (tester) async {
    await open(tester, [sampleCredential()]);
    await tap(tester, _starting('Abrir o perfil de Bia Martins'));
    expect(trail.name, AppRouteNames.athleteProfile);
    expect(trail.query, {'userId': 'bia'});
  });

  testWidgets('dia do jogo leva ao Modo Focus e à chave', (tester) async {
    final c = sampleCredential(isBracketPublished: true, match: sampleMatch());
    await open(tester, [c], now: DateTime(2027, 1, 16, 7, 50));
    expect(_button('Ver a chave'), findsOneWidget);
    await tap(tester, _button('Abrir o Modo Focus'));
    expect(trail.name, AppRouteNames.tournamentFocus);
  });

  testWidgets('arrastar vira, e voltar desfaz um passo por vez', (
    tester,
  ) async {
    await open(tester, [sampleCredential()]);
    await flip(tester);
    expect(find.text('Tudo pago'), findsOneWidget);

    await tap(tester, _button('Cancelar a inscrição'));
    expect(find.text('Pedir cancelamento'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Tudo pago'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Confirmada'), findsOneWidget);
  });

  testWidgets('trocar atleta abre o fluxo; com troca no ar, acompanha', (
    tester,
  ) async {
    await open(tester, [sampleCredential()]);
    await flip(tester);
    await tap(tester, _button('Trocar atleta da dupla'));
    expect(trail.name, AppRouteNames.tournamentSubstitutionWizard);
    expect(trail.path['registrationId'], 'r1');
  });

  testWidgets('sem pagamento, cancela na hora e a credencial fica sem vaga', (
    tester,
  ) async {
    await open(tester, [unpaid]);
    await flip(tester);
    await tap(tester, _button('Cancelar a inscrição'));
    expect(invites.cancelled, isEmpty);
    await tap(tester, _button('Cancelar inscrição'));
    expect(invites.cancelled, ['r1']);
    expect(invites.requests, isEmpty);
    expect(_button('Ir para o pagamento'), findsNothing);
    expect(find.text('Você saiu'), findsOneWidget);
  });

  testWidgets('a inscrição some do servidor antes da resposta', (tester) async {
    final server = StreamController<List<MyTournamentRegistration>>();
    addTearDown(server.close);
    server.add([_listed(unpaid)]);
    await open(tester, [unpaid], listed: server.stream);
    final gate = invites.gate = Completer<void>();
    await flip(tester);
    await tap(tester, _button('Cancelar a inscrição'));
    await tester.tap(_button('Cancelar inscrição'));
    server.add(const []);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Saindo'), findsOneWidget);

    // Ninguém sai, nem envia de novo, no meio do caminho.
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Saindo'), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(invites.cancelled, ['r1']);
    expect(find.text('Você saiu'), findsOneWidget);
  });

  testWidgets('se a inscrição aberta some, fica a outra', (tester) async {
    final ok = sampleCredential(id: 'ok', categoryName: 'Misto Livre');
    final server = StreamController<List<MyTournamentRegistration>>();
    addTearDown(server.close);
    server.add([_listed(ok), _listed(unpaid)]);
    await open(tester, [ok, unpaid], listed: server.stream);
    expect(_button('Ir para o pagamento'), findsOneWidget);
    server.add([_listed(ok)]);
    await tester.pumpAndSettle();
    expect(find.text('Misto Livre'), findsOneWidget);
  });

  testWidgets('erro ao cancelar mantém a inscrição e explica', (tester) async {
    await open(tester, [unpaid]);
    invites.failure = TournamentPartnerInviteException('Prazo encerrado.');
    await flip(tester);
    await tap(tester, _button('Cancelar a inscrição'));
    await tap(tester, _button('Cancelar inscrição'));
    expect(find.text('Prazo encerrado.'), findsOneWidget);
    expect(_button('Cancelar inscrição'), findsOneWidget);
  });

  testWidgets('com pagamento, só pede ao organizador', (tester) async {
    await open(tester, [sampleCredential()]);
    await flip(tester);
    await tap(tester, _button('Cancelar a inscrição'));
    await tester.enterText(find.byType(TextField), 'Machuquei o joelho');
    await tester.pumpAndSettle();
    await tap(tester, _button('Enviar pedido'));
    expect(invites.requests, ['Machuquei o joelho']);
    expect(invites.cancelled, isEmpty);
    expect(
      find.text('Pedido enviado. O organizador foi avisado.'),
      findsOneWidget,
    );
  });

  testWidgets('sem inscrição, com erro e com link velho', (tester) async {
    await open(tester, const []);
    expect(
      find.text('Você ainda não tem inscrição neste torneio.'),
      findsOneWidget,
    );
    await tap(tester, _button('Ver o torneio'));
    expect(trail.name, AppRouteNames.tournamentDetail);

    await tester.pumpWidget(const SizedBox());
    await open(tester, const [], id: 'sumiu');
    expect(find.text('Inscrição não encontrada'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(tester, const [], error: Exception('rede'));
    expect(_button('Tentar de novo'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
  });

  testWidgets('o relógio do prazo anda', (tester) async {
    var now = credentialNow;
    final c = sampleCredential(
      isPaid: false,
      people: [mari(paid: false), bia(paid: false)],
      holdExpiresAt: credentialNow.add(const Duration(minutes: 5)),
    );
    await open(tester, [c], clock: () => now);
    expect(find.text('05:00'), findsOneWidget);
    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('04:59'), findsOneWidget);
  });
}
