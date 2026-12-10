import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/layout/nexa_shell_scaffold.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arena/domain/arena_access_providers.dart';
import 'package:nexago_app/features/arena/domain/arena_club_admin_providers.dart';
import 'package:nexago_app/features/arena/domain/arena_plan.dart';
import 'package:nexago_app/features/arena/domain/arena_plan_providers.dart';
import 'package:nexago_app/features/arena/domain/arena_recurring_providers.dart';
import 'package:nexago_app/features/arena/domain/arena_schedule_providers.dart';
import 'package:nexago_app/features/arena/domain/arena_now.dart';
import 'package:nexago_app/features/arena/domain/arena_now_providers.dart';
import 'package:nexago_app/features/arena/domain/arena_selection_providers.dart';
import 'package:nexago_app/features/arena/domain/arena_staff_role.dart';
import 'package:nexago_app/features/arena/presentation/arena_clubs_page.dart';
import 'package:nexago_app/features/arena/presentation/arena_dashboard_page.dart';
import 'package:nexago_app/features/arena/presentation/arena_recurring_list_page.dart';
import 'package:nexago_app/features/arena/presentation/widgets/arena_bookings_header.dart';
import 'package:nexago_app/features/arena/presentation/widgets/arena_bookings_skeleton.dart';
import 'package:nexago_app/features/arena/presentation/widgets/arena_selection_gate.dart';

/// iPad Air 11" em paisagem, já sem a barra lateral (1180 − 88).
const _tabletBody = Size(1092, 820);

/// Home indicator do iPad.
const _homeIndicator = 20.0;

const _membership = ArenaMembership(
  arenaId: 'a1',
  name: 'Arena Um',
  isOwner: false,
  role: ArenaStaffRole.gestor,
);

Future<void> _pumpTablet(
  WidgetTester tester, {
  required Widget child,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = _tabletBody;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.dark.copyWith(platform: TargetPlatform.iOS),
        home: MediaQuery(
          data: const MediaQueryData(
            size: _tabletBody,
            padding: EdgeInsets.only(top: 24, bottom: _homeIndicator),
            viewPadding: EdgeInsets.only(top: 24, bottom: _homeIndicator),
          ),
          child: NexaNavRailScope(
            hasRail: true,
            isRailSlot: false,
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('Painel no tablet: o + fica na borda da coluna, embaixo', (
    tester,
  ) async {
    await _pumpTablet(
      tester,
      overrides: [
        ownedArenaMembershipsProvider.overrideWith(
          (ref) => Stream.value(const <ArenaMembership>[]),
        ),
        staffArenaMembershipsProvider.overrideWith(
          (ref) => Stream.value([_membership]),
        ),
        arenaNowSnapshotProvider.overrideWith(
          (ref) => const AsyncValue<ArenaNowSnapshot>.loading(),
        ),
      ],
      child: const ArenaDashboardPage(),
    );

    final fab = tester.getRect(find.byType(FloatingActionButton));
    // Coluna de 640 centralizada: a borda direita fica em (1092 + 640) / 2.
    expect(fab.right, closeTo((_tabletBody.width + 640) / 2, 0.5));
    // Sem a cápsula da tab bar embaixo: só a margem e a home indicator.
    expect(
      _tabletBody.height - fab.bottom,
      closeTo(kFloatingActionButtonMargin + _homeIndicator, 0.5),
    );
  });

  testWidgets('Reservas no tablet: o header fica na coluna da lista', (
    tester,
  ) async {
    await _pumpTablet(tester, child: const ArenaBookingsPageSkeleton());

    // Coluna de 720 com o recuo de 20 de cada lado.
    const columnLeft = (1092 - 720) / 2;
    final title = tester.getRect(find.byType(ArenaBookingsTitle));
    expect(title.left, closeTo(columnLeft + 20, 0.5));
    final header = tester.getRect(
      find
          .ancestor(
            of: find.byType(ArenaBookingsTitle),
            matching: find.byType(Row),
          )
          .first,
    );
    expect(header.right, closeTo(_tabletBody.width - columnLeft - 20, 0.5));
  });

  testWidgets('Escolha de arena no tablet: os cards ficam na coluna', (
    tester,
  ) async {
    await _pumpTablet(
      tester,
      overrides: [
        needsArenaSelectionProvider.overrideWithValue(true),
        arenaMembershipsProvider.overrideWithValue(
          const AsyncValue.data([
            _membership,
            ArenaMembership(
              arenaId: 'a2',
              name: 'Arena Dois',
              isOwner: true,
              role: ArenaStaffRole.gestor,
            ),
          ]),
        ),
      ],
      child: const ArenaSelectionGate(),
    );

    final card = tester.getRect(
      find.ancestor(
        of: find.text('Arena Um'),
        matching: find.byType(InkWell),
      ),
    );
    // 720 da coluna menos o recuo de 24 de cada lado.
    expect(card.width, closeTo(720 - 48, 0.5));
    expect(card.center.dx, closeTo(_tabletBody.width / 2, 0.5));
  });

  /// Coluna de 720 centralizada no corpo do tablet.
  const columnLeft = (1092 - 720) / 2;
  const columnRight = 1092 - columnLeft;

  void expectHeaderInColumn(WidgetTester tester, String title) {
    final back = tester.getRect(find.byIcon(Icons.arrow_back_rounded));
    expect(back.left, greaterThanOrEqualTo(columnLeft));
    expect(
      tester.getRect(find.text(title)).left,
      greaterThan(columnLeft),
    );
    final add = tester.getRect(
      find.ancestor(of: find.text('Novo'), matching: find.byType(InkWell)),
    );
    expect(add.right, lessThanOrEqualTo(columnRight));
  }

  testWidgets('Horários fixos no tablet: o header fica na coluna da lista', (
    tester,
  ) async {
    await _pumpTablet(
      tester,
      overrides: [
        arenaActiveRecurringSeriesProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
        managedArenaMaxRecurringBookingsProvider.overrideWithValue(null),
        managedArenaDetailProvider.overrideWith((ref) => Stream.value(null)),
        arenaCanWriteProvider(ArenaArea.agenda).overrideWithValue(true),
      ],
      child: const ArenaRecurringListPage(),
    );

    expectHeaderInColumn(tester, 'Horários fixos');
  });

  testWidgets('Clubinho no tablet: o header fica na coluna da lista', (
    tester,
  ) async {
    await _pumpTablet(
      tester,
      overrides: [
        managedArenaClubsProvider.overrideWith((ref) => Stream.value(const [])),
        managedArenaCapabilitiesProvider.overrideWithValue(
          const {ArenaCapability.clubinho},
        ),
        managedArenaDetailProvider.overrideWith((ref) => Stream.value(null)),
        arenaCanWriteProvider(ArenaArea.agenda).overrideWithValue(true),
      ],
      child: const ArenaClubsPage(),
    );

    expectHeaderInColumn(tester, 'Clubinho');
  });
}
