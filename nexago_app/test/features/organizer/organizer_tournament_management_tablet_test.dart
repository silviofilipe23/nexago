import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/schedule_grid_logic.dart';
import 'package:nexago_app/features/organizer/domain/tournament_ops/tournament_ops_models.dart';
import 'package:nexago_app/features/organizer/presentation/category_ops/widgets/organizer_tournament_header.dart';

const _summary = OrganizerTournamentSummary(
  tournamentId: 't1',
  name: 'Copa',
  enrolledCount: 34,
  categoryCount: 2,
);

Future<void> _pumpKpiRow(
  WidgetTester tester, {
  required double width,
  bool showFinancial = true,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      // A fonte de teste (Ahem) é mais larga que a do app: sem reduzir, os
      // rótulos de 8 pt quebram linha no card de 100 e estouram a altura.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(0.8),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: OrganizerTournamentKpiRow(
              summary: _summary,
              showFinancial: showFinancial,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('ScheduleGridLogic.fittedCourtColumnWidth', () {
    test(
        'no celular mantém a coluna de 184 do portal (grade rola na horizontal)',
        () {
      expect(
        ScheduleGridLogic.fittedCourtColumnWidth(
          availableWidth: 390,
          courtCount: 5,
        ),
        ScheduleGridLogic.courtColumnWidth,
      );
    });

    test('no iPad deitado as quadras dividem a largura toda', () {
      // 1092 = 1180 menos a barra lateral de 88.
      final width = ScheduleGridLogic.fittedCourtColumnWidth(
        availableWidth: 1092,
        courtCount: 5,
      );
      expect(width, closeTo((1092 - 52) / 5, 0.001));
    });

    test('com poucas quadras a coluna para no teto', () {
      expect(
        ScheduleGridLogic.fittedCourtColumnWidth(
          availableWidth: 1092,
          courtCount: 2,
        ),
        ScheduleGridLogic.maxCourtColumnWidth,
      );
    });

    test('sem quadras ou largura infinita volta ao padrão', () {
      expect(
        ScheduleGridLogic.fittedCourtColumnWidth(
          availableWidth: double.infinity,
          courtCount: 4,
        ),
        ScheduleGridLogic.courtColumnWidth,
      );
      expect(
        ScheduleGridLogic.fittedCourtColumnWidth(
          availableWidth: 800,
          courtCount: 0,
        ),
        ScheduleGridLogic.courtColumnWidth,
      );
    });
  });

  group('OrganizerTournamentKpiRow', () {
    testWidgets('no celular os 4 cards rolam com largura fixa', (tester) async {
      await _pumpKpiRow(tester, width: 350);

      expect(find.byType(ListView), findsOneWidget);
      final first = tester.getTopLeft(find.text('INSCRITOS'));
      final second = tester.getTopLeft(find.text('PENDENTES'));
      // Card de 100 mais 10 de espaço: igual ao que era antes do tablet.
      expect(second.dx - first.dx, 110);
    });

    testWidgets('no tablet os 4 cards dividem a coluna toda', (tester) async {
      await _pumpKpiRow(tester, width: 680);

      expect(find.byType(ListView), findsNothing);
      final first = tester.getTopLeft(find.text('INSCRITOS'));
      final last = tester.getTopLeft(find.text('ARRECADADO'));
      // Quatro cards de (680 - 30) / 4 = 162,5 com 10 entre eles.
      expect(last.dx - first.dx, closeTo(3 * (162.5 + 10), 0.5));
    });
  });
}
