import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda/agenda_month_grid.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_header.dart';

// Botão só com ícone precisa de nome: a dica do toque longo e o que o leitor
// de tela anuncia. Sem ela o atleta ouve só "botão".
Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: child),
    );

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('setas do calendário da Agenda dizem para que mês vão',
      (tester) async {
    DateTime? shown;
    await tester.pumpWidget(
      _wrap(
        AgendaMonthGrid(
          visibleMonth: DateTime(2026, 10),
          days: const [],
          onMonthChanged: (m) => shown = m,
          onDaySelected: (_) {},
        ),
      ),
    );

    await tester.tap(find.byTooltip('Mês anterior'));
    expect(shown, DateTime(2026, 9));
    await tester.tap(find.byTooltip('Próximo mês'));
    expect(shown, DateTime(2026, 11));
  });

  testWidgets('busca do Hub tem nome, e o painel da arena também',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final offset = ValueNotifier<double>(0);
    addTearDown(offset.dispose);
    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            HubMosaicHeaderBar(
              offset: offset,
              sideInset: 0,
              onOpenArenaPanel: () {},
            ),
            HubMosaicDock(
              barClearance: 0,
              sideInset: 0,
              extras: const [],
              jump: HubMosaicDockJump.none,
              onSearch: () {},
              onMore: () {},
              onTop: () {},
            ),
          ],
        ),
      ),
    );

    // O Tooltip publica a dica no nó de semântica — é o que o VoiceOver e o
    // TalkBack leem junto do botão.
    expect(
      tester.getSemantics(find.byIcon(Icons.admin_panel_settings_outlined)),
      containsSemantics(tooltip: 'Painel da arena'),
    );
    expect(find.bySemanticsLabel('Buscar no Hub'), findsOneWidget);
    semantics.dispose();
  });
}
