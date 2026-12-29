import 'dart:async';
import 'dart:ui' show CheckedState, Tristate;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/data/athlete_profile_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/registration_wizard/registration_consent_page.dart';

/// Repositório de mentira: a tela só lê o perfil e grava o opt-in de
/// marketing, então `_firestore` nunca é usado de verdade.
class _FakeRepository extends AthleteProfileRepository {
  _FakeRepository(this.profile, {this.onSave})
    : super(_UnusedFirestore(), functions: _UnusedFunctions());

  final Stream<AthleteProfile?> profile;
  final Future<void> Function()? onSave;
  final List<bool> saved = [];

  @override
  Stream<AthleteProfile?> watchProfile(String uid) => profile;

  @override
  Future<void> saveMarketingOptIn({
    required String uid,
    required bool optIn,
  }) async {
    saved.add(optIn);
    await onSave?.call();
  }
}

class _UnusedFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedFunctions implements FirebaseFunctions {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _meuUid = 'atleta-1';
const _tituloDados = 'Autorizo o uso dos meus dados para esta inscrição';
const _tituloImagem = 'Autorizo o uso da minha imagem nos jogos';

final _dados = find.byKey(const Key('consent-data'));
final _imagem = find.byKey(const Key('consent-image'));
final _avisos = find.byKey(const Key('consent-marketing'));
final _doca = find.byKey(const Key('consent-dock'));

AthleteProfile _perfil({
  String name = 'Beatriz Martins',
  String? nickname = 'Bia',
  String? phone = '+5548999990142',
  Map<String, String> levels = const {'BEACH_TENNIS': 'intermediario_1'},
  bool marketingOptIn = false,
}) => AthleteProfile(
  id: _meuUid,
  name: name,
  nickname: nickname,
  phoneNumber: phone,
  sport: '',
  level: '',
  city: '',
  levelsBySportFirestore: levels,
  marketingOptIn: marketingOptIn,
);

TournamentDetail _torneio({
  String name = 'Copa de Teste',
  String? regulationsText,
}) => TournamentDetail(
  id: 't1',
  name: name,
  location: 'Arena Teste',
  city: 'Goiânia',
  dateLabel: '20–22 Ago',
  startDate: DateTime(2026, 8, 20, 12),
  endDate: DateTime(2026, 8, 22, 12),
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
  categoryOffers: const [
    TournamentCategoryOffer(
      id: 'masc',
      name: 'Dupla Masculina',
      genderType: 'male',
      entryFee: 100,
      maxTeams: 8,
      spotsTotal: 8,
      spotsLeft: 8,
    ),
  ],
  sport: 'beachTennis',
  regulationsText: regulationsText,
);

/// Testes da tela 2 do wizard de inscrição: o consentimento LGPD.
void main() {
  late List<String> rotasAbertas;

  /// Query params com que a rota de condições foi aberta — é onde `lgpd=1`
  /// aparece (ou não).
  late Map<String, String>? condicoesQueryParams;
  late _FakeRepository repo;

  Future<void> abrirTela(
    WidgetTester tester, {
    TournamentDetail? tournament,
    Stream<TournamentDetail?>? tournamentStream,
    Stream<AthleteProfile?>? profile,
    Future<void> Function()? onSave,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool disableAnimations = false,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    rotasAbertas = <String>[];
    condicoesQueryParams = null;
    repo = _FakeRepository(profile ?? Stream.value(_perfil()), onSave: onSave);

    final router = GoRouter(
      initialLocation: '/inscricao',
      routes: [
        GoRoute(
          path: '/inscricao',
          builder: (_, _) => const RegistrationConsentPage(
            tournamentId: 't1',
            categoryId: 'masc',
          ),
        ),
        GoRoute(
          path: '/torneios/:tournamentId/inscricao/condicoes',
          name: AppRouteNames.tournamentRegistrationTerms,
          builder: (_, state) => _Condicoes(
            onOpen: () {
              rotasAbertas.add('condicoes');
              condicoesQueryParams = Map.of(state.uri.queryParameters);
            },
          ),
        ),
        GoRoute(
          path: '/torneios/:tournamentId',
          name: AppRouteNames.tournamentDetail,
          builder: (_, _) => const Scaffold(body: Text('detalhe')),
        ),
      ],
    );
    addTearDown(router.dispose);

    final auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: _meuUid, displayName: 'João Teste'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(auth),
          athleteProfileRepositoryProvider.overrideWithValue(repo),
          tournamentDetailProvider('t1').overrideWith(
            (ref) => tournamentStream ?? Stream.value(tournament ?? _torneio()),
          ),
        ],
        child: MaterialApp.router(
          theme: theme ?? AppTheme.dark,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
              padding: const EdgeInsets.only(top: 47, bottom: 34),
              viewPadding: const EdgeInsets.only(top: 47, bottom: 34),
            ),
            child: child!,
          ),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  /// Traz a peça para a área livre (entre a barra e a doca) e toca nela.
  Future<void> tocar(WidgetTester tester, Finder peca) async {
    await Scrollable.ensureVisible(tester.element(peca), alignment: 0.5);
    await tester.pump();
    await tester.tap(peca);
    await tester.pumpAndSettle();
  }

  /// Dá o ato afirmativo nas duas obrigatórias — é o que destrava a doca.
  Future<void> autorizar(WidgetTester tester) async {
    await tocar(tester, _dados);
    await tocar(tester, _imagem);
  }

  Future<void> abrirLeituras(WidgetTester tester) =>
      tocar(tester, find.text('Direitos, guarda e documentos'));

  SemanticsData semantica(WidgetTester tester, Finder peca) =>
      tester.getSemantics(peca).getSemanticsData();

  group('aceites obrigatórios', () {
    testWidgets('nascem DESMARCADOS e a doca diz o que falta', (tester) async {
      // Consentimento pré-marcado é o exemplo clássico de consentimento
      // inválido sob a LGPD (art. 8): o aceite tem de ser ato afirmativo.
      final handle = tester.ensureSemantics();
      await abrirTela(tester);

      expect(find.text(_tituloDados), findsOneWidget);
      expect(find.text(_tituloImagem), findsOneWidget);
      expect(find.text('OBRIGATÓRIO'), findsNWidgets(2));
      expect(find.text('AUTORIZADO'), findsNothing);
      expect(find.text('Faltam 2 autorizações'), findsOneWidget);
      expect(find.text('Uso dos meus dados e da minha imagem'), findsOneWidget);
      expect(find.text('Concordar e continuar'), findsNothing);

      for (final aceite in [_dados, _imagem]) {
        expect(
          semantica(tester, aceite).flagsCollection.isChecked,
          CheckedState.isFalse,
        );
      }
      expect(
        semantica(tester, _doca).label,
        'Faltam 2 autorizações. Uso dos meus dados e da minha imagem. '
        'Mostrar o que falta',
      );
      handle.dispose();
    });

    testWidgets('um só não basta; com os dois a doca vira o botão', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await abrirTela(tester);

      await tocar(tester, _dados);
      expect(find.text('Falta 1 autorização'), findsOneWidget);
      expect(find.text('Uso da minha imagem'), findsOneWidget);
      expect(find.text('AUTORIZADO'), findsOneWidget);
      expect(
        semantica(tester, _dados).flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      await tocar(tester, _doca);
      expect(rotasAbertas, isEmpty);

      await tocar(tester, _imagem);
      expect(find.text('Concordar e continuar'), findsOneWidget);
      expect(semantica(tester, _doca).label, 'Concordar e continuar');
      handle.dispose();
    });

    testWidgets('desmarcar trava de novo', (tester) async {
      await abrirTela(tester);
      await autorizar(tester);

      await tocar(tester, _dados);
      expect(find.text('Falta 1 autorização'), findsOneWidget);
      expect(find.text('Uso dos meus dados'), findsOneWidget);

      await tocar(tester, _doca);
      expect(rotasAbertas, isEmpty);
    });

    testWidgets('tocar na doca com algo faltando leva até lá', (tester) async {
      await abrirTela(tester, size: const Size(320, 568), textScale: 1.3);
      await tocar(tester, _dados);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
      await tester.pumpAndSettle();

      final docaTopo = tester.getTopLeft(_doca).dy;
      expect(tester.getTopLeft(_imagem).dy, greaterThan(docaTopo - 60));

      await tester.tap(_doca);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Necessária para seguir'), findsOneWidget);
      expect(tester.getTopLeft(_imagem).dy, greaterThanOrEqualTo(47 + 44));
      expect(
        tester.getTopLeft(find.text(_tituloImagem)).dy,
        lessThan(docaTopo - 60),
      );

      // O destaque passa sozinho.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Necessária para seguir'), findsNothing);
      expect(find.text('Uso da minha imagem'), findsOneWidget);
    });
  });

  group('continuar', () {
    testWidgets('leva às condições carregando o aceite', (tester) async {
      await abrirTela(tester);
      await autorizar(tester);
      await tocar(tester, _doca);

      expect(rotasAbertas, ['condicoes']);
      // "carregando o aceite" é a METADE que importa: sem `lgpd=1` na URL o
      // aceite não atravessa até a callable, e ela não grava
      // `lgpdAcceptedUids` — em silêncio, sem erro.
      expect(condicoesQueryParams?['lgpd'], '1');
      expect(condicoesQueryParams?['categoryId'], 'masc');
    });

    testWidgets('toque duplo não empilha duas telas', (tester) async {
      await abrirTela(tester);
      await autorizar(tester);
      await tester.tap(_doca);
      await tester.tap(_doca);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tap(_doca, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(rotasAbertas, ['condicoes']);

      // Voltou: dá para seguir de novo.
      Navigator.of(tester.element(find.text('condições'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(_doca);
      await tester.pumpAndSettle();
      expect(rotasAbertas, ['condicoes', 'condicoes']);
    });

    testWidgets('enquanto grava, mostra o indicador e trava tudo', (
      tester,
    ) async {
      final gravacao = Completer<void>();
      await abrirTela(tester, onSave: () => gravacao.future);
      await autorizar(tester);
      await tocar(tester, _avisos);

      await tester.tap(_doca);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.descendant(
          of: _doca,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      await tester.tap(_doca);
      await tester.tap(_imagem);
      await tester.tap(find.text('Cancelar inscrição'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('detalhe'), findsNothing);
      expect(find.text('AUTORIZADO'), findsNWidgets(2));

      gravacao.complete();
      await tester.pumpAndSettle();
      expect(repo.saved, [true]);
      expect(rotasAbertas, ['condicoes']);
    });

    testWidgets('cancelar e voltar saem da inscrição', (tester) async {
      for (final saida in [
        find.text('Cancelar inscrição'),
        find.byKey(const Key('consent-back')),
      ]) {
        await abrirTela(tester);
        await tester.tap(saida);
        await tester.pumpAndSettle();
        expect(find.text('detalhe'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('avisos de marketing', () {
    testWidgets('sem valor salvo abre desligado', (tester) async {
      final handle = tester.ensureSemantics();
      await abrirTela(tester);
      expect(find.text('DESLIGADO'), findsOneWidget);
      expect(
        semantica(tester, _avisos).flagsCollection.isToggled,
        Tristate.isFalse,
      );
      handle.dispose();
    });

    testWidgets('salvo ligado abre ligado e não tocar não grava', (
      tester,
    ) async {
      await abrirTela(
        tester,
        profile: Stream.value(_perfil(marketingOptIn: true)),
      );
      expect(find.text('LIGADO'), findsOneWidget);
      await autorizar(tester);
      await tocar(tester, _doca);
      expect(rotasAbertas, ['condicoes']);
      expect(repo.saved, isEmpty);
    });

    testWidgets('tocar grava o novo valor', (tester) async {
      await abrirTela(
        tester,
        profile: Stream.value(_perfil(marketingOptIn: true)),
      );
      await tocar(tester, _avisos);
      expect(find.text('DESLIGADO'), findsOneWidget);
      await autorizar(tester);
      await tocar(tester, _doca);
      expect(repo.saved, [false]);
    });

    testWidgets('tocar e voltar ao salvo não grava', (tester) async {
      await abrirTela(tester);
      await tocar(tester, _avisos);
      await tocar(tester, _avisos);
      await autorizar(tester);
      await tocar(tester, _doca);
      expect(repo.saved, isEmpty);
    });

    testWidgets('falha ao gravar não trava a inscrição', (tester) async {
      await abrirTela(tester, onSave: () => Future.error(Exception('rede')));
      await tocar(tester, _avisos);
      await autorizar(tester);
      await tocar(tester, _doca);
      expect(repo.saved, [true]);
      expect(rotasAbertas, ['condicoes']);
    });

    testWidgets('gravação que não responde (offline) também não trava', (
      tester,
    ) async {
      // Sem rede, o Firestore enfileira a escrita e o Future não termina.
      await abrirTela(tester, onSave: () => Completer<void>().future);
      await tocar(tester, _avisos);
      await autorizar(tester);
      await tester.tap(_doca);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(rotasAbertas, ['condicoes']);
    });

    testWidgets('leitura tardia não desfaz o toque', (tester) async {
      final perfil = StreamController<AthleteProfile?>();
      addTearDown(perfil.close);
      await abrirTela(tester, profile: perfil.stream);
      await tocar(tester, _avisos);
      expect(find.text('LIGADO'), findsOneWidget);

      perfil.add(_perfil());
      await tester.pumpAndSettle();
      expect(find.text('LIGADO'), findsOneWidget);
      await autorizar(tester);
      await tocar(tester, _doca);
      expect(repo.saved, [true]);
    });

    testWidgets('leitura tardia sem toque vale', (tester) async {
      final perfil = StreamController<AthleteProfile?>();
      addTearDown(perfil.close);
      await abrirTela(tester, profile: perfil.stream);
      expect(find.text('DESLIGADO'), findsOneWidget);
      perfil.add(_perfil(marketingOptIn: true));
      await tester.pumpAndSettle();
      expect(find.text('LIGADO'), findsOneWidget);
    });

    testWidgets('leitura com erro: desligado e só grava se tocar', (
      tester,
    ) async {
      await abrirTela(tester, profile: Stream.error(Exception('sem acesso')));
      expect(find.text('DESLIGADO'), findsOneWidget);
      await autorizar(tester);
      await tocar(tester, _doca);
      expect(repo.saved, isEmpty);
      expect(rotasAbertas, ['condicoes']);
    });
  });

  group('o que o organizador recebe', () {
    const rotulos = [
      'Nome completo e apelido',
      'Telefone para avisos do torneio',
      'Nível, categoria e histórico de resultados',
    ];

    testWidgets('o dado real em cima, o rótulo embaixo', (tester) async {
      await abrirTela(tester);
      expect(find.text('Bia'), findsOneWidget);
      expect(find.text('(48) •••••-0142'), findsOneWidget);
      expect(find.text('Intermediário 1'), findsOneWidget);
      for (final rotulo in rotulos) {
        expect(find.text(rotulo), findsOneWidget);
      }
      expect(find.textContaining('99999'), findsNothing);
    });

    testWidgets('tocar abre o detalhe na íntegra', (tester) async {
      await abrirTela(tester);
      await tocar(tester, find.byKey(const Key('consent-receives')));
      expect(find.text('O organizador recebe'), findsOneWidget);
      expect(
        find.text(
          'Para te inscrever, a nexaGO compartilha alguns dados com o '
          'organizador do Copa de Teste. Você decide o que é opcional.',
        ),
        findsOneWidget,
      );
      expect(find.text('Bia · Beatriz Martins'), findsOneWidget);
      expect(find.text('(48) 99999-0142'), findsOneWidget);
      expect(find.text('Intermediário 1 · Dupla Masculina'), findsOneWidget);
      // O protótipo dizia CPF e cartão; nenhum dos dois chega ao organizador.
      expect(find.textContaining('CPF'), findsNothing);
      expect(find.textContaining('ascimento'), findsNothing);
      expect(find.textContaining('cartão'), findsNothing);
      expect(
        find.text(
          'Dados de pagamento ficam com a nexaGO — o organizador nunca vê '
          'seus dados de pagamento.',
        ),
        findsOneWidget,
      );
    });

    for (final (nome, perfil) in [
      (
        'incompleto',
        Stream.value(
          _perfil(name: '', nickname: null, phone: null, levels: const {}),
        ),
      ),
      ('ausente', Stream<AthleteProfile?>.value(null)),
      ('carregando', const Stream<AthleteProfile?>.empty()),
    ]) {
      testWidgets('perfil $nome mostra só os rótulos', (tester) async {
        await abrirTela(tester, profile: perfil);
        for (final rotulo in rotulos) {
          expect(find.text(rotulo), findsOneWidget);
        }
        expect(find.text('Atleta'), findsNothing);
        expect(find.textContaining('Iniciante'), findsNothing);
        await tocar(tester, find.byKey(const Key('consent-receives')));
        expect(find.text('Dupla Masculina'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('direitos, guarda e documentos', () {
    testWidgets('nasce recolhido, abre e fecha', (tester) async {
      await abrirTela(tester);
      expect(find.text('Seus direitos'), findsNothing);

      await abrirLeituras(tester);
      expect(find.text('Seus direitos'), findsOneWidget);
      // Os caminhos de verdade: `AthleteSettingsPage`.
      expect(
        find.text(
          'Veja e corrija seus dados em Configurações > Editar perfil. '
          'Para excluir, use Configurações > Excluir conta.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Perfil > Privacidade'), findsNothing);
      expect(find.text('Guarda dos dados'), findsOneWidget);
      expect(
        find.text(
          'Mantidos por 5 anos após o torneio, por exigência fiscal e '
          'esportiva',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Dados de pagamento ficam com a nexaGO — o organizador nunca vê '
          'seus dados de pagamento.',
        ),
        findsOneWidget,
      );
      expect(find.text('Ler política de privacidade completa'), findsOneWidget);
      expect(find.text('Ler regulamento do torneio'), findsOneWidget);

      await abrirLeituras(tester);
      expect(find.text('Seus direitos'), findsNothing);
    });

    testWidgets('abre o regulamento publicado', (tester) async {
      await abrirTela(
        tester,
        tournament: _torneio(regulationsText: 'Regras gerais do torneio.'),
      );
      await abrirLeituras(tester);
      await tocar(tester, find.text('Ler regulamento do torneio'));
      expect(find.text('Regulamento'), findsOneWidget);
      expect(find.text('Regras gerais do torneio.'), findsOneWidget);
    });

    testWidgets('sem regulamento, avisa', (tester) async {
      await abrirTela(tester, tournament: _torneio(regulationsText: '  '));
      await abrirLeituras(tester);
      await tocar(tester, find.text('Ler regulamento do torneio'));
      expect(
        find.text(
          'O organizador ainda não publicou o regulamento deste torneio.',
        ),
        findsOneWidget,
      );
    });
  });

  group('guardas', () {
    testWidgets('erro ao carregar o torneio', (tester) async {
      await abrirTela(
        tester,
        tournamentStream: Stream.error(Exception('rede')),
      );
      expect(find.text('Não foi possível carregar o torneio.'), findsOneWidget);
      expect(_doca, findsNothing);
    });

    testWidgets('torneio que não existe', (tester) async {
      await abrirTela(tester, tournamentStream: Stream.value(null));
      expect(find.text('Torneio não encontrado'), findsOneWidget);
      expect(_doca, findsNothing);
    });

    testWidgets('carregando não mostra os aceites', (tester) async {
      await abrirTela(
        tester,
        tournamentStream: const Stream.empty(),
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(_dados, findsNothing);
    });
  });

  group('cabe', () {
    const nomeLongo =
        'Circuito Catarinense de Vôlei de Praia 2027 · 3ª Etapa Grande '
        'Florianópolis';

    for (final (tema, theme) in [
      ('escuro', AppTheme.dark),
      ('claro', AppTheme.light),
    ]) {
      for (final (size, scale) in const [
        (Size(320, 568), 1.0),
        (Size(320, 568), 1.3),
        (Size(320, 568), 2.0),
        (Size(390, 844), 1.0),
        (Size(390, 844), 1.3),
        (Size(390, 844), 2.0),
        (Size(834, 1194), 1.0),
        (Size(834, 1194), 2.0),
        (Size(844, 390), 1.0),
      ]) {
        testWidgets(
          '$tema ${size.width.toInt()}×${size.height.toInt()} fonte $scale',
          (tester) async {
            await abrirTela(
              tester,
              tournament: _torneio(name: nomeLongo),
              profile: Stream.value(
                _perfil(nickname: null, name: 'Maximiliana Albuquerque Prado'),
              ),
              theme: theme,
              size: size,
              textScale: scale,
            );
            expect(tester.takeException(), isNull);
            for (final alvo in [
              _dados,
              _imagem,
              _avisos,
              _doca,
              find.byKey(const Key('consent-back')),
              find.byKey(const Key('consent-cancel')),
            ]) {
              final tamanho = tester.getSize(alvo);
              expect(tamanho.width, greaterThanOrEqualTo(44));
              expect(tamanho.height, greaterThanOrEqualTo(44));
            }
            await tester.tap(_doca);
            await tester.pumpAndSettle(const Duration(milliseconds: 100));
            await autorizar(tester);
            await tocar(tester, find.byKey(const Key('consent-receives')));
            expect(tester.takeException(), isNull);
            await tester.tap(find.byTooltip('Fechar'));
            await tester.pumpAndSettle();
            await abrirLeituras(tester);
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -4000),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            // O fim da leitura não fica atrás da doca.
            expect(
              tester.getBottomLeft(find.text('Ler regulamento do torneio')).dy,
              lessThan(tester.getTopLeft(_doca).dy),
            );
          },
        );
      }
    }

    testWidgets('movimento reduzido: tudo muda na hora', (tester) async {
      await abrirTela(
        tester,
        disableAnimations: true,
        size: const Size(390, 1600),
      );
      await tester.tap(_dados);
      await tester.tap(_imagem);
      await tester.pump();
      expect(find.text('Concordar e continuar'), findsOneWidget);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}

class _Condicoes extends StatefulWidget {
  const _Condicoes({required this.onOpen});

  final VoidCallback onOpen;

  @override
  State<_Condicoes> createState() => _CondicoesState();
}

/// Conta uma vez por tela empilhada, não por rebuild.
class _CondicoesState extends State<_Condicoes> {
  @override
  void initState() {
    super.initState();
    widget.onOpen();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('condições'));
}
