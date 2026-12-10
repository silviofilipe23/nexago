import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/organizer/domain/league_create/league_create_providers.dart';
import 'package:nexago_app/features/organizer/domain/league_stage_create/league_stage_create_providers.dart';
import 'package:nexago_app/features/organizer/domain/tournament_create/tournament_create_providers.dart';
import 'package:nexago_app/features/organizer/domain/tournament_staff/my_tournament_staff_providers.dart';
import 'package:nexago_app/features/organizer/domain/tournament_staff/tournament_staff_models.dart';
import 'package:nexago_app/features/organizer/presentation/home/organizer_event_tablet_card.dart';
import 'package:nexago_app/features/organizer/presentation/home/organizer_home_events.dart';
import 'package:nexago_app/features/organizer/presentation/home/organizer_home_tablet_layout.dart';
import 'package:nexago_app/features/organizer/presentation/organizer_home_page.dart';

// Tamanhos de janela (pt).
const _phone = Size(390, 844);
const _iPad13Landscape = Size(1366, 1024);
const _iPad13Portrait = Size(1024, 1366);

const _staffEntries = [
  MyTournamentStaffEntry(
    tournamentId: 'b-day',
    role: TournamentStaffRole.manager,
    status: 'active',
    tournamentName: 'B-day do Eliezzer',
  ),
  MyTournamentStaffEntry(
    tournamentId: 'goiania-open',
    role: TournamentStaffRole.scorer,
    status: 'active',
    tournamentName: 'Goiânia Open',
  ),
];

const _openTournament = <String, dynamic>{
  'id': 'goias',
  '_kind': 'tournament',
  'name': 'Copa Goiás',
  'locationName': 'Arena ErreJota',
  'listingStatus': 'open',
  'collectedCents': 612000,
};

const _draftTournament = <String, dynamic>{
  'id': 'rascunho',
  '_kind': 'tournament',
  'name': 'Torneio de Verão',
  'listingStatus': 'draft',
};

void _setWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

class _LayoutProbe {
  OrganizerEventFilter? filter;
  String? search;
  var publicProfileTaps = 0;
  var settingsTaps = 0;
}

Future<_LayoutProbe> _pumpLayout(
  WidgetTester tester, {
  required Size window,
  required bool sideColumn,
  List<MyTournamentStaffEntry> staff = _staffEntries,
  List<Widget>? cards,
  int closedCount = 1,
}) async {
  _setWindow(tester, window);
  final probe = _LayoutProbe();
  final controller = TextEditingController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        myTournamentStaffEntriesProvider
            .overrideWith((ref) => Stream.value(staff)),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: OrganizerHomeTabletLayout(
            sideColumn: sideColumn,
            banners: const [],
            activeCount: 1,
            closedCount: closedCount,
            totalEnrolled: 142,
            revenueLabel: r'R$ 6,52 mil',
            filter: OrganizerEventFilter.all,
            onFilterChanged: (value) => probe.filter = value,
            searchController: controller,
            onSearchChanged: (value) => probe.search = value,
            cards: cards ??
                [
                  OrganizerEventTabletCard(
                    key: const Key('card-open'),
                    dense: !sideColumn,
                    data: _openTournament,
                    revenueLabel: r'R$ 6,12 mil',
                    onOpen: () {},
                    onOpenMenu: () {},
                  ),
                  OrganizerEventTabletCard(
                    key: const Key('card-draft'),
                    dense: !sideColumn,
                    data: _draftTournament,
                    revenueLabel: r'R$ 0',
                    onOpen: () {},
                    onOpenMenu: () {},
                    onDiscardDraft: () {},
                  ),
                ],
            emptyMessage: 'Nenhum evento ainda.',
            onOpenPublicProfile: () => probe.publicProfileTaps++,
            onOpenSettings: () => probe.settingsTaps++,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return probe;
}

class _NoRestoreTournamentWizard extends TournamentCreateWizardNotifier {
  @override
  Future<void> tryRestoreFromLocal() async {}
}

class _NoRestoreLeagueWizard extends LeagueCreateWizardNotifier {
  @override
  Future<void> tryRestoreFromLocal() async {}
}

class _NoRestoreStageWizard extends LeagueStageCreateWizardNotifier {
  @override
  Future<void> tryRestoreAnyFromLocal() async {}
}

Future<void> _pumpHomePage(WidgetTester tester, Size window) async {
  _setWindow(tester, window);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        managedOrganizerTournamentsProvider.overrideWith(
          (ref) => Stream.value(const [_openTournament]),
        ),
        managedOrganizerLeaguesProvider
            .overrideWith((ref) => Stream.value(const [])),
        myTournamentStaffEntriesProvider
            .overrideWith((ref) => Stream.value(_staffEntries)),
        tournamentCreateWizardProvider
            .overrideWith(_NoRestoreTournamentWizard.new),
        leagueCreateWizardProvider.overrideWith(_NoRestoreLeagueWizard.new),
        leagueStageCreateWizardProvider.overrideWith(_NoRestoreStageWizard.new),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: const OrganizerHomePage()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
}

void main() {
  group('OrganizerHomePage escolhe o layout pelo espaço', () {
    testWidgets('celular: coluna única, sem busca', (tester) async {
      await _pumpHomePage(tester, _phone);

      expect(find.text('Seus eventos'), findsOneWidget);
      expect(find.byType(OrganizerHomeTabletLayout), findsNothing);
      expect(find.text('Buscar evento'), findsNothing);
      expect(find.text('Inscritos no total'), findsOneWidget);
    });

    testWidgets('iPad deitado: layout com coluna lateral', (tester) async {
      await _pumpHomePage(tester, _iPad13Landscape);

      final layout = tester.widget<OrganizerHomeTabletLayout>(
        find.byType(OrganizerHomeTabletLayout),
      );
      expect(layout.sideColumn, isTrue);
      expect(find.text('EVENTOS ATIVOS'), findsOneWidget);
      expect(find.text('Buscar evento'), findsOneWidget);
      expect(find.byType(OrganizerEventTabletCard), findsOneWidget);
    });

    testWidgets('iPad em pé: layout de retrato', (tester) async {
      await _pumpHomePage(tester, _iPad13Portrait);

      final layout = tester.widget<OrganizerHomeTabletLayout>(
        find.byType(OrganizerHomeTabletLayout),
      );
      expect(layout.sideColumn, isFalse);
      expect(find.text('ATIVOS'), findsOneWidget);
      final card = tester.widget<OrganizerEventTabletCard>(
        find.byType(OrganizerEventTabletCard),
      );
      expect(card.dense, isTrue);
    });

    testWidgets('busca do tablet filtra os cards', (tester) async {
      await _pumpHomePage(tester, _iPad13Landscape);

      await tester.enterText(find.byType(TextField), 'verao');
      await tester.pump();

      expect(find.byType(OrganizerEventTabletCard), findsNothing);
      expect(
        find.text('Nenhum evento encontrado para essa busca.'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Limpar busca'));
      await tester.pump();
      expect(find.byType(OrganizerEventTabletCard), findsOneWidget);
    });
  });

  group('OrganizerHomeTabletLayout deitado', () {
    testWidgets('"Torneios que eu opero" fica numa coluna à direita',
        (tester) async {
      await _pumpLayout(tester, window: _iPad13Landscape, sideColumn: true);

      final staffTitle = tester.getTopLeft(find.text('TORNEIOS QUE EU OPERO'));
      final kpiTitle = tester.getTopLeft(find.text('EVENTOS ATIVOS'));
      expect(staffTitle.dx, greaterThan(kpiTitle.dx + 600));
      // Começa na altura dos indicadores, não embaixo dos cards.
      expect(
        staffTitle.dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('card-open'))).dy),
      );
      expect(find.text('2'), findsOneWidget); // total de torneios operados
      expect(find.text('B-day do Eliezzer'), findsOneWidget);
      expect(find.text('Mesário'), findsOneWidget);
    });

    testWidgets('sem torneios como staff, os eventos ocupam a largura toda',
        (tester) async {
      await _pumpLayout(
        tester,
        window: _iPad13Landscape,
        sideColumn: true,
        staff: const [],
      );

      expect(find.text('TORNEIOS QUE EU OPERO'), findsNothing);
      final card = tester.getSize(find.byKey(const Key('card-open')));
      // Duas colunas na largura toda (1366 − 48 de margem − 16 entre elas).
      expect(card.width, closeTo((1366 - 48 - 16) / 2, 1));
    });

    testWidgets('cards de uma linha lado a lado e da mesma altura',
        (tester) async {
      await _pumpLayout(tester, window: _iPad13Landscape, sideColumn: true);

      final open = tester.getRect(find.byKey(const Key('card-open')));
      final draft = tester.getRect(find.byKey(const Key('card-draft')));
      expect(open.top, draft.top);
      expect(open.height, draft.height); // o rascunho tem um botão a mais
      expect(draft.left, greaterThan(open.right));
    });

    testWidgets('indicadores com rótulo longo e encerrados', (tester) async {
      await _pumpLayout(tester, window: _iPad13Landscape, sideColumn: true);

      expect(find.text('EVENTOS ATIVOS'), findsOneWidget);
      expect(find.text('1 encerrado'), findsOneWidget);
      expect(find.text('142'), findsOneWidget);
      expect(find.text(r'R$ 6,52 mil'), findsOneWidget);
    });

    testWidgets('sem eventos encerrados não mostra a legenda', (tester) async {
      await _pumpLayout(
        tester,
        window: _iPad13Landscape,
        sideColumn: true,
        closedCount: 0,
      );

      expect(find.textContaining('encerrado'), findsNothing);
    });
  });

  group('OrganizerHomeTabletLayout em pé', () {
    testWidgets('"Torneios que eu opero" vem depois dos cards', (tester) async {
      await _pumpLayout(tester, window: _iPad13Portrait, sideColumn: false);

      final staffTitle = tester.getTopLeft(find.text('TORNEIOS QUE EU OPERO'));
      final cardBottom =
          tester.getBottomLeft(find.byKey(const Key('card-open'))).dy;
      expect(staffTitle.dy, greaterThan(cardBottom));
      expect(staffTitle.dx, lessThan(100));
    });

    testWidgets('rótulo curto nos indicadores e capa menor', (tester) async {
      await _pumpLayout(tester, window: _iPad13Portrait, sideColumn: false);

      expect(find.text('ATIVOS'), findsOneWidget);
      expect(find.text('EVENTOS ATIVOS'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SizedBox &&
              w.height == OrganizerEventTabletCard.denseCoverHeight,
        ),
        findsNWidgets(2),
      );
    });
  });

  group('OrganizerHomeTabletLayout ações', () {
    testWidgets('filtro, busca, perfil público e ajustes avisam a página',
        (tester) async {
      final probe =
          await _pumpLayout(tester, window: _iPad13Landscape, sideColumn: true);

      await tester.tap(find.text('Ligas'));
      expect(probe.filter, OrganizerEventFilter.leagues);

      await tester.enterText(find.byType(TextField), 'copa');
      expect(probe.search, 'copa');

      await tester.tap(find.text('Perfil público'));
      expect(probe.publicProfileTaps, 1);

      await tester.tap(find.byTooltip('Configurações da conta'));
      expect(probe.settingsTaps, 1);
    });

    testWidgets('lista vazia mostra a mensagem', (tester) async {
      await _pumpLayout(
        tester,
        window: _iPad13Landscape,
        sideColumn: true,
        cards: const [],
      );

      expect(find.text('Nenhum evento ainda.'), findsOneWidget);
    });
  });

  group('OrganizerEventTabletCard', () {
    Future<void> pumpCard(WidgetTester tester, Widget card) async {
      _setWindow(tester, const Size(500, 600));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(width: 400, child: IntrinsicHeight(child: card)),
            ),
          ),
        ),
      );
    }

    testWidgets('torneio publicado: gerenciar, selo e arrecadado',
        (tester) async {
      var opened = 0;
      var menu = 0;
      await pumpCard(
        tester,
        OrganizerEventTabletCard(
          data: _openTournament,
          revenueLabel: r'R$ 6,12 mil',
          onOpen: () => opened++,
          onOpenMenu: () => menu++,
        ),
      );

      expect(find.text('Copa Goiás'), findsOneWidget);
      // O tipo fica no selo: o subtítulo começa pelas etapas.
      expect(find.text('1 etapa · Arena ErreJota'), findsOneWidget);
      expect(find.text('TORNEIO'), findsOneWidget);
      expect(find.text('Publicado'), findsOneWidget);
      expect(find.text(r'R$ 6,12 mil'), findsOneWidget);

      await tester.tap(find.text('Gerenciar inscrições'));
      await tester.tap(find.byTooltip('Mais opções para Copa Goiás'));
      expect(opened, 1);
      expect(menu, 1);
    });

    testWidgets('rascunho: continuar e descartar', (tester) async {
      var discarded = 0;
      await pumpCard(
        tester,
        OrganizerEventTabletCard(
          data: _draftTournament,
          revenueLabel: r'R$ 0',
          onOpen: () {},
          onOpenMenu: () {},
          onDiscardDraft: () => discarded++,
        ),
      );

      expect(find.text('Continuar rascunho'), findsOneWidget);
      expect(find.text('Rascunho'), findsOneWidget);
      await tester.tap(find.text('Descartar rascunho'));
      expect(discarded, 1);
    });

    testWidgets('liga publicada: ver circuito e adicionar etapa',
        (tester) async {
      var addStage = 0;
      await pumpCard(
        tester,
        OrganizerEventTabletCard(
          data: const {
            'id': 'liga',
            '_kind': 'league',
            'name': 'Liga Cerrado',
            'city': 'Goiânia',
            'listingStatus': 'open',
            'plannedStagesCount': 4,
          },
          revenueLabel: r'R$ 0',
          onOpen: () {},
          onOpenMenu: () {},
          onAddStage: () => addStage++,
        ),
      );

      expect(find.text('LIGA'), findsOneWidget);
      expect(find.text('Ver circuito'), findsOneWidget);
      expect(find.text('4 etapas · Goiânia'), findsOneWidget);
      await tester.tap(find.text('Adicionar etapa'));
      expect(addStage, 1);
    });

    testWidgets('torneio cancelado mostra o selo', (tester) async {
      await pumpCard(
        tester,
        OrganizerEventTabletCard(
          data: const {
            'id': 'vh',
            '_kind': 'tournament',
            'name': 'Copa VH',
            'listingStatus': 'cancelled',
          },
          revenueLabel: r'R$ 400,00',
          onOpen: () {},
          onOpenMenu: () {},
        ),
      );

      expect(find.text('Cancelada'), findsOneWidget);
      expect(find.text('Gerenciar inscrições'), findsOneWidget);
    });
  });
}
