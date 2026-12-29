import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/router/routes.dart';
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
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/registration_wizard/registration_partner_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_partner_seat/partner_seat_search_field.dart';

/// Testes da tela 4 do wizard de inscrição: parceiro (dupla) ou elenco
/// (equipe trio+).
///
/// O harness segue `registration_terms_page_test.dart` (torneio de uma
/// categoria só, rotas-alvo que capturam o `state` da navegação — não só o
/// nome). Some 4 dublês a mais que lá: `PartnerSearchService` (a busca),
/// `recentPartnersQuickProvider` ("Jogou com você"), `authProvider` (a busca
/// lê o uid direto dele, não de `athleteProfileProvider`) e
/// `TournamentRegistrationSnapshot`/`registrationRosterProfilesProvider`
/// (variante "equipe com inscrição").
void main() {
  const meuUid = 'atleta-1';

  TournamentCategoryOffer dupla({
    String id = 'masc',
    String name = 'Dupla Masculina',
    String genderType = 'male',
    double entryFee = 100,
    int maxTeams = 8,
    String? uniformType,
  }) => TournamentCategoryOffer(
    id: id,
    name: name,
    genderType: genderType,
    entryFee: entryFee,
    maxTeams: maxTeams,
    spotsTotal: maxTeams,
    spotsLeft: maxTeams,
    uniformType: uniformType,
  );

  TournamentCategoryOffer equipe({
    String id = 'quarteto',
    String name = 'Quarteto Livre',
    int teamSize = 4,
    double entryFee = 400,
    int maxTeams = 8,
    String? uniformType,
  }) => TournamentCategoryOffer(
    id: id,
    name: name,
    genderType: '',
    entryFee: entryFee,
    maxTeams: maxTeams,
    spotsTotal: maxTeams,
    spotsLeft: maxTeams,
    teamSize: teamSize,
    uniformType: uniformType,
  );

  TournamentDetail torneio(
    List<TournamentCategoryOffer> categorias, {
    String name = 'Copa de Teste',
    bool requireFormedPair = false,
  }) => TournamentDetail(
    id: 't1',
    name: name,
    location: 'Arena Teste',
    city: 'Goiânia',
    dateLabel: '20–22 Ago',
    startDate: DateTime(2026, 8, 20),
    endDate: DateTime(2026, 8, 22),
    categories: const [],
    format: TournamentFormat.dupla,
    priceLabel: 'R\$ 100',
    priceValue: 100,
    spotsLeft: 8,
    spotsTotal: 8,
    status: TournamentListingStatus.open,
    featured: false,
    enrolledCount: 0,
    liveMatchesNow: 0,
    categoryOffers: categorias,
    sport: 'beachTennis',
    requireFormedPair: requireFormedPair,
  );

  AthleteProfile perfil({String gender = 'Masculino'}) => AthleteProfile(
    id: meuUid,
    name: 'Eu Mesmo',
    sport: 'Beach Tennis',
    level: 'Open',
    city: 'Goiânia',
    gender: gender,
    phoneVerified: true,
    onboardingCompleted: true,
    isProfileComplete: true,
    levelsBySportFirestore: const {'BEACH_TENNIS': 'open'},
    levelLocked: const {'BEACH_TENNIS': true},
  );

  late List<String> rotasAbertas;
  late Map<String, String>? destinoQueryParams;
  late _FakeInviteService servico;
  late _FakePartnerSearchService busca;

  Future<void> abrirTela(
    WidgetTester tester, {
    required TournamentDetail tournament,
    String categoryId = 'masc',
    String? registrationId,
    bool lgpdAccepted = true,
    List<AppUserProfile> resultadosBusca = const [],
    Map<String, AppUserProfile> perfisElenco = const {},
    List<TournamentPartnerInvite> convitesEnviados = const [],
    TournamentRegistrationSnapshot? snapshot,
    AthleteProfile? profile,
    List<AppUserProfile> recentes = const [],
  }) async {
    // Tela alta o bastante pra montar o passo de busca inteiro (o viewport
    // padrão do teste corta antes disso, como nas telas irmãs).
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    rotasAbertas = <String>[];
    destinoQueryParams = null;
    servico = _FakeInviteService();
    busca = _FakePartnerSearchService(resultadosBusca);

    final router = GoRouter(
      initialLocation: '/inscricao',
      routes: [
        GoRoute(
          path: '/inscricao',
          builder: (_, _) => RegistrationPartnerPage(
            tournamentId: 't1',
            categoryId: categoryId,
            registrationId: registrationId,
            lgpdAccepted: lgpdAccepted,
          ),
        ),
        GoRoute(
          path: '/torneios/:tournamentId/inscricao',
          name: AppRouteNames.tournamentRegistration,
          builder: (_, state) {
            rotasAbertas.add('inscrição');
            destinoQueryParams = Map.of(state.uri.queryParameters);
            return const Scaffold(body: Text('inscrição'));
          },
        ),
        GoRoute(
          path: '/torneios/:tournamentId/inscricao/uniforme',
          name: AppRouteNames.tournamentRegistrationUniform,
          builder: (_, state) {
            rotasAbertas.add('uniforme');
            destinoQueryParams = Map.of(state.uri.queryParameters);
            return const Scaffold(body: Text('uniforme'));
          },
        ),
        GoRoute(
          path: '/torneios/:tournamentId/inscricao/pagamento',
          name: AppRouteNames.tournamentRegistrationPayment,
          builder: (_, state) {
            rotasAbertas.add('pagamento');
            destinoQueryParams = Map.of(state.uri.queryParameters);
            return const Scaffold(body: Text('pagamento'));
          },
        ),
        GoRoute(
          path: '/torneios/:tournamentId/inscricao/consentimento',
          name: AppRouteNames.tournamentRegistrationConsent,
          builder: (_, state) {
            rotasAbertas.add('consentimento');
            destinoQueryParams = Map.of(state.uri.queryParameters);
            return const Scaffold(body: Text('consentimento'));
          },
        ),
        GoRoute(
          path: '/torneios/:tournamentId',
          name: AppRouteNames.tournamentDetail,
          builder: (_, _) {
            rotasAbertas.add('detalhe');
            return const Scaffold(body: Text('detalhe'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    final regId = registrationId;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(
            (ref) =>
                Stream.value(MockUser(uid: meuUid, displayName: 'Eu Mesmo')),
          ),
          athleteProfileProvider.overrideWith(
            (ref) => Stream.value(profile ?? perfil()),
          ),
          tournamentDetailProvider(
            't1',
          ).overrideWith((ref) => Stream.value(tournament)),
          tournamentPartnerInviteServiceProvider.overrideWithValue(servico),
          partnerSearchServiceProvider.overrideWithValue(busca),
          recentPartnersQuickProvider.overrideWith((ref) => recentes),
          inviterTournamentPartnerInvitesProvider.overrideWith(
            (ref) => Stream.value(convitesEnviados),
          ),
          registrationRosterProfilesProvider.overrideWith(
            (ref, uids) async => perfisElenco,
          ),
          if (regId != null)
            tournamentRegistrationSnapshotProvider(
              regId,
            ).overrideWith((ref) => Stream.value(snapshot)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Digita a busca e espera o debounce (350ms) + a resposta do dublê.
  Future<void> buscar(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField).first, query);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  /// Senta [nome] no lugar aberto e espera o disco pousar.
  Future<void> sentar(WidgetTester tester, String nome) async {
    await tester.tap(find.text(nome).last);
    await tester.pumpAndSettle();
  }

  /// O "convite a caminho" fica um instante na tela antes de seguir.
  Future<void> esperarDespedida(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    // A tela de baixo volta a ficar pronta para outro convite.
    await tester.pump(const Duration(seconds: 1));
  }

  const pedeTresLetras = 'Digite ao menos 3 letras do nome para buscar.';
  const guardar = 'Guardar minha vaga';

  // ── ao abrir ─────────────────────────────────────────────────────────────

  testWidgets('abre sem buscar ninguém e, no campo, pede 3 letras', (
    tester,
  ) async {
    await abrirTela(tester, tournament: torneio([dupla()]));

    expect(busca.chamadas, isEmpty);
    expect(find.text(pedeTresLetras), findsNothing);

    await buscar(tester, 'br');

    expect(find.text(pedeTresLetras), findsOneWidget);
    expect(find.text('falta 1 letra'), findsOneWidget);
    expect(busca.chamadas, isEmpty);
  });

  testWidgets('sem ninguém no lugar não existe botão de convidar', (
    tester,
  ) async {
    await abrirTela(tester, tournament: torneio([dupla()]));

    expect(find.text('Lugar aberto'), findsOneWidget);
    expect(find.byKey(const Key('partner-seat-invite')), findsNothing);
  });

  testWidgets('equipe trio+ mostra o elenco em vez do convite único', (
    tester,
  ) async {
    await abrirTela(
      tester,
      tournament: torneio([equipe(teamSize: 4)]),
      categoryId: 'quarteto',
    );

    expect(find.textContaining('Elenco'), findsOneWidget);
    expect(find.text('Nome da equipe'), findsOneWidget);
  });

  // ── variante dupla ───────────────────────────────────────────────────────

  group('dupla', () {
    testWidgets('sentar alguém faz nascer o botão com o primeiro nome', (
      tester,
    ) async {
      await abrirTela(
        tester,
        tournament: torneio([dupla()]),
        resultadosBusca: [
          const AppUserProfile(
            uid: 'parceiro-1',
            fullName: 'Bruno Alves',
            gender: 'Masculino',
          ),
        ],
      );

      await buscar(tester, 'bru');
      await sentar(tester, 'Bruno Alves');

      expect(find.text('Convidar Bruno'), findsOneWidget);
      expect(find.text('No lugar'), findsOneWidget);
    });

    testWidgets(
      'confirmar dispara sendInvite com o aceite LGPD e sem registrationId '
      'volta para a tela guarda-chuva (convite nasce sem inscrição própria)',
      (tester) async {
        await abrirTela(
          tester,
          tournament: torneio([dupla()]),
          lgpdAccepted: true,
          resultadosBusca: [
            const AppUserProfile(
              uid: 'parceiro-1',
              fullName: 'Bruno Alves',
              gender: 'Masculino',
            ),
          ],
        );

        await buscar(tester, 'bru');
        await sentar(tester, 'Bruno Alves');
        await tester.tap(find.text('Convidar Bruno'));
        await tester.pumpAndSettle();
        await esperarDespedida(tester);

        expect(servico.sendInviteCalls, hasLength(1));
        final chamada = servico.sendInviteCalls.single;
        expect(chamada.tournamentId, 't1');
        expect(chamada.categoryId, 'masc');
        expect(chamada.inviteeUid, 'parceiro-1');
        expect(chamada.inviteeName, 'Bruno Alves');
        expect(chamada.lgpdAccepted, isTrue);

        expect(rotasAbertas, contains('inscrição'));
        // A promessa do nome do teste é NÃO viajar um registrationId
        // inventado — o teste falharia se o código chutasse um id qualquer.
        expect(destinoQueryParams?.containsKey('registrationId'), isFalse);
        expect(destinoQueryParams?['categoryId'], 'masc');
        // O aceite tem de ATRAVESSAR o retorno ao porteiro: sem inscrição
        // criada ele só existe como parâmetro de rota, e o porteiro devolve o
        // atleta para o wizard (agora na etapa de espera). Perdê-lo aqui era o
        // bug Critical desta branch — a callable seguinte gravaria a inscrição
        // sem `lgpdAcceptedUids`, em silêncio.
        expect(destinoQueryParams?['lgpd'], '1');
      },
    );

    testWidgets(
      'sem aceite LGPD e sem inscrição, convidar NÃO chama a callable — '
      'volta ao consentimento',
      (tester) async {
        // O aceite se perdia no retorno parceiro → porteiro → parceiro, e a
        // callable era chamada com `lgpdAccepted: false`. A CF só GRAVA o
        // aceite quando o flag é `true`: sem erro, sem log, e sem segunda
        // chance (dali em diante o porteiro trata inscrição existente como
        // consentida). O resultado era inscrição sem `lgpdAcceptedUids` e o
        // painel do organizador mostrando o atleta sem aceite.
        await abrirTela(
          tester,
          tournament: torneio([dupla()]),
          lgpdAccepted: false,
          resultadosBusca: [
            const AppUserProfile(
              uid: 'parceiro-1',
              fullName: 'Bruno Alves',
              gender: 'Masculino',
            ),
          ],
        );

        await buscar(tester, 'bru');
        await sentar(tester, 'Bruno Alves');
        await tester.tap(find.text('Convidar Bruno'));
        await tester.pumpAndSettle();
        await esperarDespedida(tester);

        expect(servico.sendInviteCalls, isEmpty);
        expect(rotasAbertas, contains('consentimento'));
        expect(destinoQueryParams?['categoryId'], 'masc');
      },
    );

    testWidgets(
      'sem aceite LGPD e sem inscrição, a reserva solo também recolhe o '
      'aceite antes de criar',
      (tester) async {
        await abrirTela(
          tester,
          tournament: torneio([dupla()], requireFormedPair: false),
          lgpdAccepted: false,
        );

        await tester.tap(find.text(guardar));
        await tester.pumpAndSettle();

        expect(servico.soloCalls, isEmpty);
        expect(rotasAbertas, contains('consentimento'));
      },
    );

    testWidgets(
      'convite sem registrationId leva o aceite ADIANTE na URL da volta',
      (tester) async {
        // A callable de convite de dupla não devolve `registrationId` (a
        // inscrição só nasce no aceite do convidado), então a volta é para a
        // tela guarda-chuva. Sem `lgpd=1` ali, o porteiro devolvia o atleta
        // para cá com `lgpdAccepted: false` e as ações que CRIAM inscrição
        // continuariam disponíveis, agora sem aceite.
        await abrirTela(
          tester,
          tournament: torneio([dupla()]),
          lgpdAccepted: true,
          resultadosBusca: [
            const AppUserProfile(
              uid: 'parceiro-1',
              fullName: 'Bruno Alves',
              gender: 'Masculino',
            ),
          ],
        );

        await buscar(tester, 'bru');
        await sentar(tester, 'Bruno Alves');
        await tester.tap(find.text('Convidar Bruno'));
        await tester.pumpAndSettle();
        await esperarDespedida(tester);

        expect(rotasAbertas, contains('inscrição'));
        expect(destinoQueryParams?['lgpd'], '1');
      },
    );

    testWidgets(
      'convidado com cadastro incompleto: a tela avisa e espera a leitura '
      'antes de seguir',
      (tester) async {
        await abrirTela(
          tester,
          tournament: torneio([dupla()]),
          resultadosBusca: [
            const AppUserProfile(
              uid: 'parceiro-1',
              fullName: 'Bruno Alves',
              gender: 'Masculino',
            ),
          ],
        );
        servico.sendInviteResult = const TournamentPartnerInviteSendResult(
          inviteId: 'convite-novo',
          inviteeProfileReady: false,
          inviteeMissingSteps: ['WhatsApp'],
        );

        await buscar(tester, 'bru');
        await sentar(tester, 'Bruno Alves');
        await tester.tap(find.text('Convidar Bruno'));
        await tester.pumpAndSettle();
        await esperarDespedida(tester);

        expect(find.text('Convite enviado!'), findsOneWidget);
        expect(
          find.text(
            'Avise Bruno: falta completar WhatsApp no perfil para poder '
            'aceitar.',
          ),
          findsOneWidget,
        );
        expect(find.text('Convite enviado para Bruno.'), findsNothing);
        expect(rotasAbertas, isEmpty);

        // O convite foi enviado de verdade (não é caminho de erro): lido o
        // recado, segue a mesma regra de sucesso das outras variantes.
        await tester.tap(find.text('Entendi'));
        await esperarDespedida(tester);
        expect(rotasAbertas, contains('inscrição'));
      },
    );

    testWidgets(
      'torneio SEM dupla obrigatória mostra a reserva solo, e ela navega '
      'para o uniforme quando a categoria exige',
      (tester) async {
        await abrirTela(
          tester,
          tournament: torneio([
            dupla(uniformType: 'full'),
          ], requireFormedPair: false),
          lgpdAccepted: true,
        );

        expect(find.text(guardar), findsOneWidget);

        await tester.tap(find.text(guardar));
        await tester.pumpAndSettle();

        expect(servico.soloCalls, hasLength(1));
        expect(servico.soloCalls.single.lgpdAccepted, isTrue);
        expect(rotasAbertas, contains('uniforme'));
        expect(destinoQueryParams?['registrationId'], 'reg-solo');
        expect(destinoQueryParams?['categoryId'], 'masc');
      },
    );

    testWidgets(
      'reserva solo sem uniforme exigido navega direto para o pagamento',
      (tester) async {
        await abrirTela(
          tester,
          tournament: torneio([dupla()], requireFormedPair: false),
        );

        await tester.tap(find.text(guardar));
        await tester.pumpAndSettle();

        expect(rotasAbertas, contains('pagamento'));
        expect(rotasAbertas, isNot(contains('uniforme')));
      },
    );

    testWidgets('torneio com dupla obrigatória NÃO mostra a reserva solo', (
      tester,
    ) async {
      await abrirTela(
        tester,
        tournament: torneio([dupla()], requireFormedPair: true),
      );

      expect(find.text(guardar), findsNothing);
    });

    testWidgets('erro da callable mostra o feedback e NÃO navega', (
      tester,
    ) async {
      await abrirTela(
        tester,
        tournament: torneio([dupla()], requireFormedPair: false),
      );
      // Mensagem que casa com `isRegistrationConflict`
      // (`TournamentPartnerInviteException`) — o erro vira página de
      // ALERTA (`pushAlertFeedback`), não snackbar. As duas metades do
      // nome do teste precisam de asserção: "mostra o feedback" é o
      // título+descrição da página; "NÃO navega" é `rotasAbertas` vazio.
      servico.erroSolo = TournamentPartnerInviteException(
        'Você já possui inscrição nesta categoria.',
      );

      await tester.tap(find.text(guardar));
      await tester.pumpAndSettle();

      expect(find.text('Inscrição indisponível'), findsOneWidget);
      expect(
        find.text('Você já possui inscrição nesta categoria.'),
        findsOneWidget,
      );
      expect(rotasAbertas, isEmpty);
    });
  });

  // ── variante dupla COM reserva solo já criada ───────────────────────────

  group('dupla com inscrição existente', () {
    TournamentRegistrationSnapshot reservaSolo({bool isPaid = false}) =>
        TournamentRegistrationSnapshot(
          registrationId: 'reg-solo-aberta',
          isPaid: isPaid,
          paidAmount: 0,
          partnerPending: true,
          player1Id: meuUid,
          participantUids: const [meuUid],
        );

    testWidgets('esconde a reserva solo — o servidor recusa por definição', (
      tester,
    ) async {
      // "Você já possui inscrição nesta categoria."
      // (`tournament-partner-invite.ts`). Oferecer a ação era convidar o
      // atleta a bater no erro.
      await abrirTela(
        tester,
        tournament: torneio([dupla()], requireFormedPair: false),
        registrationId: 'reg-solo-aberta',
        snapshot: reservaSolo(),
      );

      expect(find.text(guardar), findsNothing);
    });

    testWidgets(
      'oferece garantir a vaga pagando o integral, e leva ao pagamento com '
      'o registrationId',
      (tester) async {
        // Regressão de feature documentada (solo paga o integral e garante a
        // vaga): o passo 4 não oferecia, e o porteiro nunca honra
        // `step=payment` com parceiro pendente — pagamento (5) é posterior a
        // parceiro (3). Não havia caminho nenhum.
        await abrirTela(
          tester,
          tournament: torneio([dupla()], requireFormedPair: false),
          registrationId: 'reg-solo-aberta',
          snapshot: reservaSolo(),
        );

        expect(
          find.text('Garantir vaga pagando o valor integral'),
          findsOneWidget,
        );

        await tester.tap(find.text('Garantir vaga pagando o valor integral'));
        await tester.pumpAndSettle();

        expect(rotasAbertas, contains('pagamento'));
        expect(destinoQueryParams?['registrationId'], 'reg-solo-aberta');
        expect(destinoQueryParams?['categoryId'], 'masc');
      },
    );

    testWidgets('inscrição JÁ paga não repete a oferta do integral', (
      tester,
    ) async {
      await abrirTela(
        tester,
        tournament: torneio([dupla()], requireFormedPair: false),
        registrationId: 'reg-solo-aberta',
        snapshot: reservaSolo(isPaid: true),
      );

      expect(find.text('Garantir vaga pagando o valor integral'), findsNothing);
    });
  });

  // ── variante equipe SEM inscrição ───────────────────────────────────────

  group('equipe sem inscrição', () {
    testWidgets('mostra o campo de nome da equipe, não o passo de busca', (
      tester,
    ) async {
      await abrirTela(
        tester,
        tournament: torneio([equipe()]),
        categoryId: 'quarteto',
      );

      expect(find.text('Nome da equipe'), findsOneWidget);
      expect(find.text(PartnerSeatSearchField.hint), findsNothing);
      expect(find.text('Criar equipe'), findsOneWidget);
    });

    testWidgets(
      'nome curto demais barra o envio com aviso, sem chamar a callable',
      (tester) async {
        await abrirTela(
          tester,
          tournament: torneio([equipe()]),
          categoryId: 'quarteto',
        );

        await tester.enterText(find.byType(TextField), 'AB');
        await tester.tap(find.text('Criar equipe'));
        await tester.pumpAndSettle();

        expect(
          find.text('Dê um nome de 3 a 30 caracteres para criar a equipe.'),
          findsOneWidget,
        );
        expect(servico.createTeamCalls, isEmpty);
        expect(rotasAbertas, isEmpty);
      },
    );

    testWidgets('nome válido cria a equipe com o aceite LGPD e navega com o '
        'registrationId devolvido pela callable', (tester) async {
      await abrirTela(
        tester,
        tournament: torneio([equipe(uniformType: 'full')]),
        categoryId: 'quarteto',
        lgpdAccepted: true,
      );

      await tester.enterText(find.byType(TextField), 'Areia Fera');
      await tester.tap(find.text('Criar equipe'));
      await tester.pumpAndSettle();

      expect(servico.createTeamCalls, hasLength(1));
      final chamada = servico.createTeamCalls.single;
      expect(chamada.tournamentId, 't1');
      expect(chamada.categoryId, 'quarteto');
      expect(chamada.teamName, 'Areia Fera');
      expect(chamada.lgpdAccepted, isTrue);

      expect(rotasAbertas, contains('uniforme'));
      expect(destinoQueryParams?['registrationId'], 'reg-equipe-nova');
    });
  });

  // ── variante equipe COM inscrição ───────────────────────────────────────

  group('equipe com inscrição', () {
    TournamentRegistrationSnapshot snap({int pendingSlotsFilled = 0}) =>
        TournamentRegistrationSnapshot(
          registrationId: 'reg-equipe',
          isPaid: false,
          paidAmount: 0,
          teamName: 'Areia Fera',
          teamSize: 4,
          captainUid: meuUid,
          participantUids: [
            meuUid,
            'atleta-2',
            if (pendingSlotsFilled >= 1) 'atleta-3',
            if (pendingSlotsFilled >= 2) 'atleta-4',
          ],
        );

    testWidgets('mostra o elenco atual acima do passo de convite', (
      tester,
    ) async {
      await abrirTela(
        tester,
        tournament: torneio([equipe()]),
        categoryId: 'quarteto',
        registrationId: 'reg-equipe',
        snapshot: snap(),
        perfisElenco: {
          meuUid: const AppUserProfile(uid: meuUid, fullName: 'Eu Mesmo'),
          'atleta-2': const AppUserProfile(
            uid: 'atleta-2',
            fullName: 'Carlos Dias',
            gender: 'Masculino',
          ),
        },
      );

      expect(find.text('Areia Fera'), findsOneWidget);
      expect(find.text('Carlos'), findsOneWidget);
      expect(find.text('Aberto'), findsNWidgets(2));
      expect(
        find.text('Elenco 2/4. Convide os atletas que faltam.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('partner-seat-invite')), findsNothing);
    });

    testWidgets('elenco completo não tem busca nem convite', (tester) async {
      await abrirTela(
        tester,
        tournament: torneio([equipe()]),
        categoryId: 'quarteto',
        registrationId: 'reg-equipe',
        snapshot: snap(pendingSlotsFilled: 2),
      );

      expect(find.textContaining('Elenco 4/4'), findsOneWidget);
      expect(
        find.text('Elenco completo — não há mais vagas para convidar.'),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Aberto'), findsNothing);
      expect(find.byKey(const Key('partner-seat-invite')), findsNothing);
    });

    testWidgets('convidar mais um integrante anexa à inscrição do capitão (o '
        'registrationId já conhecido, não um novo)', (tester) async {
      await abrirTela(
        tester,
        tournament: torneio([equipe()]),
        categoryId: 'quarteto',
        registrationId: 'reg-equipe',
        snapshot: snap(),
        resultadosBusca: [
          const AppUserProfile(
            uid: 'parceiro-3',
            fullName: 'Dani Souza',
            gender: 'Feminino',
          ),
        ],
      );

      await buscar(tester, 'dan');
      await sentar(tester, 'Dani Souza');
      await tester.tap(find.text('Convidar para a equipe'));
      await tester.pumpAndSettle();
      await esperarDespedida(tester);

      expect(servico.sendInviteCalls, hasLength(1));
      final chamada = servico.sendInviteCalls.single;
      expect(chamada.categoryId, 'quarteto');
      expect(chamada.inviteeUid, 'parceiro-3');

      // Ao contrário da dupla "no vácuo", aqui JÁ existe inscrição — o
      // sucesso usa o id que a tela já tinha, não um vindo da callable
      // (que nem devolve `registrationId`).
      expect(rotasAbertas, contains('pagamento'));
      expect(destinoQueryParams?['registrationId'], 'reg-equipe');
    });

    testWidgets(
      'integrante que NÃO é capitão não vê a busca nem o convite — vê a nota '
      'e um caminho adiante',
      (tester) async {
        // "Apenas o capitão convida atletas para a equipe."
        // (`tournament-partner-invite.ts`). A tela única distinguia com
        // `registrationRosterNote(isCaptain: …)`; o wizard mostrava a busca
        // inteira para qualquer integrante, só para levar um erro no fim.
        await abrirTela(
          tester,
          tournament: torneio([equipe()]),
          categoryId: 'quarteto',
          registrationId: 'reg-equipe',
          snapshot: TournamentRegistrationSnapshot(
            registrationId: 'reg-equipe',
            isPaid: false,
            paidAmount: 0,
            teamName: 'Areia Fera',
            teamSize: 4,
            captainUid: 'atleta-2',
            participantUids: [meuUid, 'atleta-2'],
          ),
        );

        expect(
          find.text('Elenco 2/4. O capitão está montando o elenco.'),
          findsOneWidget,
        );
        expect(find.byType(TextField), findsNothing);
        expect(find.text('Convidar por link'), findsNothing);
        expect(find.text('Convidar para a equipe'), findsNothing);

        // Sem saída, o integrante ficaria preso: o passo dele é uniforme /
        // pagamento, e o CTA leva para lá com o id já conhecido.
        expect(find.text('Continuar'), findsOneWidget);
        await tester.tap(find.text('Continuar'));
        await tester.pumpAndSettle();

        expect(rotasAbertas, contains('pagamento'));
        expect(destinoQueryParams?['registrationId'], 'reg-equipe');
      },
    );

    testWidgets(
      'capitão identificado por player1Id (doc antigo, sem captainUid) '
      'continua convidando',
      (tester) async {
        await abrirTela(
          tester,
          tournament: torneio([equipe()]),
          categoryId: 'quarteto',
          registrationId: 'reg-equipe',
          snapshot: TournamentRegistrationSnapshot(
            registrationId: 'reg-equipe',
            isPaid: false,
            paidAmount: 0,
            teamName: 'Areia Fera',
            teamSize: 4,
            player1Id: meuUid,
            participantUids: [meuUid, 'atleta-2'],
          ),
        );

        expect(find.text(PartnerSeatSearchField.hint), findsOneWidget);
        expect(find.text('Convidar por link'), findsOneWidget);
      },
    );
  });
}

/// Dublê de `TournamentPartnerInviteService`: registra as chamadas em vez de
/// tocar no Firebase. Mesmo padrão de `registration_terms_page_test.dart`.
class _FakeInviteService implements TournamentPartnerInviteService {
  final sendInviteCalls =
      <
        ({
          String tournamentId,
          String categoryId,
          String inviteeUid,
          String inviteeName,
          bool lgpdAccepted,
        })
      >[];
  final soloCalls =
      <({String tournamentId, String categoryId, bool lgpdAccepted})>[];
  final createTeamCalls =
      <
        ({
          String tournamentId,
          String categoryId,
          String teamName,
          bool lgpdAccepted,
        })
      >[];

  TournamentPartnerInviteException? erroSolo;

  /// Resultado que `sendInvite` devolve — sobrescrevível para exercitar o
  /// convidado com cadastro incompleto (`inviteeProfileReady: false`).
  TournamentPartnerInviteSendResult sendInviteResult =
      const TournamentPartnerInviteSendResult(
        inviteId: 'convite-novo',
        inviteeProfileReady: true,
        inviteeMissingSteps: [],
      );

  @override
  Future<TournamentPartnerInviteSendResult> sendInvite({
    required String tournamentId,
    required String categoryId,
    required String inviteeUid,
    required String inviteeName,
    required String inviterName,
    dynamic inviterUniform,
    bool lgpdAccepted = false,
  }) async {
    sendInviteCalls.add((
      tournamentId: tournamentId,
      categoryId: categoryId,
      inviteeUid: inviteeUid,
      inviteeName: inviteeName,
      lgpdAccepted: lgpdAccepted,
    ));
    return sendInviteResult;
  }

  @override
  Future<String> registerSolo({
    required String tournamentId,
    required String categoryId,
    dynamic uniform,
    bool lgpdAccepted = false,
  }) async {
    final erro = erroSolo;
    if (erro != null) throw erro;
    soloCalls.add((
      tournamentId: tournamentId,
      categoryId: categoryId,
      lgpdAccepted: lgpdAccepted,
    ));
    return 'reg-solo';
  }

  @override
  Future<({String registrationId, String teamId})> createTeamRegistration({
    required String tournamentId,
    required String categoryId,
    required String teamName,
    dynamic uniform,
    bool lgpdAccepted = false,
  }) async {
    createTeamCalls.add((
      tournamentId: tournamentId,
      categoryId: categoryId,
      teamName: teamName,
      lgpdAccepted: lgpdAccepted,
    ));
    return (registrationId: 'reg-equipe-nova', teamId: 'time-novo');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnimplementedError(
      'O dublê não implementa ${invocation.memberName}. '
      'Se a tela passou a usar este método, cubra-o aqui.',
    );
  }
}

/// Dublê de `PartnerSearchService`: devolve a lista fixa passada no teste.
class _FakePartnerSearchService implements PartnerSearchService {
  _FakePartnerSearchService(this._results);
  final List<AppUserProfile> _results;
  final chamadas = <String>[];

  @override
  Future<List<AppUserProfile>> searchPartners({
    required String currentUserId,
    required String? categoryGenderType,
    required String query,
    int max = PartnerSearchService.kFetchLimit,
  }) async {
    chamadas.add(query);
    return _results;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnimplementedError(
      'O dublê não implementa ${invocation.memberName}. '
      'Se a tela passou a usar este método, cubra-o aqui.',
    );
  }
}
