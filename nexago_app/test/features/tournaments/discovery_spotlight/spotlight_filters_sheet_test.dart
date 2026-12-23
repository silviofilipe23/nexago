import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_filter_chips.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_filters_sheet.dart';

const _sports = [
  SpotlightOption(value: 'beach_volleyball', label: 'Vôlei de praia'),
  SpotlightOption(value: 'beach_tennis', label: 'Beach tennis'),
  SpotlightOption(value: 'footvolley', label: 'Futevôlei'),
];
final _nextYear = DateTime.now().year + 1;
final _dates = [
  SpotlightOption(value: DateTime(_nextYear), label: 'Janeiro'),
  SpotlightOption(value: DateTime(_nextYear, 2), label: 'Fevereiro'),
];

/// Conta que muda a cada filtro ligado: 10, 9, 8…
int _count(DiscoveryFilters draft) => 10 - draft.activeCount;

class _Outcome {
  bool closed = false;
  DiscoveryFilters? value;
}

Future<void> _loadFont(String family, List<String> assets) async {
  final loader = FontLoader(family);
  for (final asset in assets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFont('Sora', const ['assets/fonts/Sora/Sora-Variable.ttf']);
    await _loadFont('JetBrains Mono', const [
      'assets/fonts/JetBrainsMono/JetBrainsMono-SemiBold.ttf',
    ]);
  });

  Future<_Outcome> openSheet(
    WidgetTester tester, {
    DiscoveryFilters initial = DiscoveryFilters.empty,
    List<SpotlightOption<String>> sports = _sports,
    List<double> prices = const [80, 100, 120, 150],
    int Function(DiscoveryFilters) countFor = _count,
    Size size = const Size(390, 844),
    double textScale = 1,
    ThemeData? theme,
    bool disableAnimations = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final outcome = _Outcome();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.dark,
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  outcome.value = await showSpotlightFiltersSheet(
                    context,
                    initial: initial,
                    sportOptions: sports,
                    dateShortcuts: _dates,
                    priceStops: prices,
                    countFor: countFor,
                  );
                  outcome.closed = true;
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return outcome;
  }

  Finder chip(String suffix) =>
      find.byKey(ValueKey('spotlight-filter-$suffix'));
  bool isSelected(WidgetTester tester, String suffix) =>
      tester.widget<SpotlightFilterChip>(chip(suffix)).selected;

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('abre com os filtros atuais marcados', (tester) async {
    await openSheet(
      tester,
      initial: DiscoveryFilters(
        category: TournamentDiscoveryCategoryFilter.f,
        format: TournamentFormat.dupla,
        sports: const {'beach_tennis'},
        dateFrom: DateTime(_nextYear, 1, 5),
        priceMax: 120,
        openOnly: true,
      ),
    );

    expect(isSelected(tester, 'category-f'), isTrue);
    expect(isSelected(tester, 'category-all'), isFalse);
    expect(isSelected(tester, 'format-dupla'), isTrue);
    expect(isSelected(tester, 'sport-beach_tennis'), isTrue);
    expect(isSelected(tester, 'sport-all'), isFalse);
    expect(isSelected(tester, 'date-custom'), isTrue);
    expect(find.text('05/01/$_nextYear'), findsOneWidget);
    expect(find.text('R\$ 120'), findsOneWidget);
    expect(find.text('Ver 4 resultados'), findsOneWidget);
  });

  testWidgets('cada grupo muda o rascunho e o número do botão', (tester) async {
    final outcome = await openSheet(tester);
    expect(find.text('Ver 10 resultados'), findsOneWidget);

    await tapVisible(tester, chip('category-mix'));
    expect(find.text('Ver 9 resultados'), findsOneWidget);
    await tapVisible(tester, chip('format-individual'));
    expect(find.text('Ver 8 resultados'), findsOneWidget);
    await tapVisible(tester, chip('sport-beach_volleyball'));
    await tapVisible(tester, chip('sport-footvolley'));
    expect(find.text('Ver 7 resultados'), findsOneWidget);
    await tapVisible(tester, find.text('Fevereiro'));
    expect(find.text('01/02/$_nextYear'), findsOneWidget);
    expect(find.text('Ver 6 resultados'), findsOneWidget);
    await tapVisible(tester, find.text('100'));
    expect(find.text('R\$ 100'), findsOneWidget);
    expect(find.text('Ver 5 resultados'), findsOneWidget);
    await tapVisible(tester, find.text('Só com inscrições abertas'));
    expect(find.text('Ver 4 resultados'), findsOneWidget);

    await tester.tap(find.text('Ver 4 resultados'));
    await tester.pumpAndSettle();
    expect(
      outcome.value,
      DiscoveryFilters(
        category: TournamentDiscoveryCategoryFilter.mix,
        format: TournamentFormat.individual,
        sports: const {'beach_volleyball', 'footvolley'},
        dateFrom: DateTime(_nextYear, 2),
        priceMax: 100,
        openOnly: true,
      ),
    );
  });

  testWidgets('a opção padrão desfaz o grupo', (tester) async {
    final outcome = await openSheet(
      tester,
      initial: DiscoveryFilters(
        category: TournamentDiscoveryCategoryFilter.m,
        format: TournamentFormat.dupla,
        sports: const {'beach_tennis', 'footvolley'},
        dateFrom: DateTime(_nextYear),
        priceMax: 80,
      ),
    );

    await tapVisible(tester, chip('category-all'));
    await tapVisible(tester, chip('format-all'));
    await tapVisible(tester, chip('sport-footvolley'));
    expect(isSelected(tester, 'sport-beach_tennis'), isTrue);
    await tapVisible(tester, chip('sport-all'));
    await tapVisible(tester, chip('date-any'));
    await tapVisible(tester, find.bySemanticsLabel('Qualquer preço'));

    await tester.tap(find.text('Ver 10 resultados'));
    await tester.pumpAndSettle();
    expect(outcome.value, DiscoveryFilters.empty);
  });

  testWidgets('Limpar zera o rascunho sem fechar', (tester) async {
    final outcome = await openSheet(
      tester,
      initial: const DiscoveryFilters(openOnly: true, priceMax: 100),
    );

    await tester.tap(find.text('Limpar'));
    await tester.pumpAndSettle();
    expect(outcome.closed, isFalse);
    expect(find.text('Ver 10 resultados'), findsOneWidget);
    final clear = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Limpar'),
    );
    expect(clear.onPressed, isNull);
  });

  testWidgets('fechar pelo fundo, pela alça ou arrastando devolve nulo', (
    tester,
  ) async {
    final closers = <Future<void> Function()>[
      () => tester.tapAt(const Offset(195, 10)),
      () => tester.tap(find.bySemanticsLabel('Fechar filtros')),
      () => tester.fling(find.text('Filtros'), const Offset(0, 500), 1500),
    ];
    for (final close in closers) {
      final outcome = await openSheet(tester);
      await tapVisible(tester, chip('category-f'));
      await close();
      await tester.pumpAndSettle();
      expect(outcome.closed, isTrue);
      expect(outcome.value, isNull);
    }
  });

  testWidgets('esporte e preço somem sem opções', (tester) async {
    await openSheet(tester, sports: const [], prices: const []);

    expect(find.text('Esporte'), findsNothing);
    expect(find.text('Preço até'), findsNothing);
    expect(find.text('Categoria'), findsOneWidget);
  });

  testWidgets('um resultado fica no singular', (tester) async {
    await openSheet(tester, countFor: (_) => 1);
    expect(find.text('Ver 1 resultado'), findsOneWidget);
  });

  testWidgets('zero resultados sem mudança desabilita o botão', (tester) async {
    await openSheet(
      tester,
      initial: const DiscoveryFilters(format: TournamentFormat.individual),
      countFor: (_) => 0,
    );
    FilledButton button() =>
        tester.widget<FilledButton>(find.byType(FilledButton));
    expect(find.text('Nenhum resultado'), findsOneWidget);
    expect(button().onPressed, isNull);

    // Mexer e voltar ao filtro inicial trava de novo.
    await tapVisible(tester, chip('format-dupla'));
    expect(button().onPressed, isNotNull);
    await tapVisible(tester, chip('format-individual'));
    expect(find.text('Nenhum resultado'), findsOneWidget);
    expect(button().onPressed, isNull);
  });

  testWidgets('zero resultados ainda deixa aplicar a limpeza', (tester) async {
    final outcome = await openSheet(
      tester,
      initial: const DiscoveryFilters(format: TournamentFormat.individual),
      countFor: (_) => 0,
    );

    await tester.tap(find.text('Limpar'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhum resultado'), findsNothing);
    await tester.tap(find.text('Aplicar filtros'));
    await tester.pumpAndSettle();
    expect(outcome.closed, isTrue);
    expect(outcome.value, DiscoveryFilters.empty);
  });

  testWidgets('Escolher dia abre o calendário em português', (tester) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final outcome = await openSheet(tester);

    await tapVisible(tester, chip('date-custom'));
    expect(find.byType(DatePickerDialog), findsOneWidget);
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(picker.firstDate, DateTime(today.year - 1));
    expect(picker.lastDate, today.add(const Duration(days: 730)));
    expect(find.text('Cancelar'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver 9 resultados'));
    await tester.pumpAndSettle();
    expect(outcome.value?.dateFrom, today);
  });

  testWidgets('o calendário abre na data passada já aplicada', (tester) async {
    final past = DateTime(DateTime.now().year - 1, 3, 10);
    await openSheet(tester, initial: DiscoveryFilters(dateFrom: past));

    await tapVisible(tester, chip('date-custom'));
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(picker.initialDate, past);
  });

  testWidgets('a data mostra o ano só quando não é o corrente', (tester) async {
    final year = DateTime.now().year;
    await openSheet(
      tester,
      initial: DiscoveryFilters(dateFrom: DateTime(year, 1, 5)),
    );
    expect(find.text('05/01'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await openSheet(
      tester,
      initial: DiscoveryFilters(dateFrom: DateTime(year - 1, 1, 5)),
    );
    expect(find.text('05/01/${year - 1}'), findsOneWidget);
    expect(find.text('05/01'), findsNothing);
  });

  testWidgets('arrastar na régua escolhe o degrau', (tester) async {
    await openSheet(tester);
    final last = find.bySemanticsLabel('Qualquer preço');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();

    await tester.dragFrom(tester.getCenter(last), const Offset(-140, 0));
    await tester.pumpAndSettle();
    expect(find.text('R\$ 120'), findsOneWidget);
  });

  testWidgets('teto fora dos degraus atuais continua na régua', (tester) async {
    await openSheet(tester, initial: const DiscoveryFilters(priceMax: 90));

    expect(find.text('90'), findsOneWidget);
    expect(find.text('R\$ 90'), findsOneWidget);
  });

  testWidgets('laranja só no que filtra e semântica de selecionado', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openSheet(
      tester,
      initial: const DiscoveryFilters(format: TournamentFormat.dupla),
    );

    Color? fillOf(String suffix) => tester
        .widget<Material>(
          find.descendant(of: chip(suffix), matching: find.byType(Material)),
        )
        .color;
    expect(fillOf('category-all'), AppColors.onSurface);
    expect(fillOf('format-dupla'), AppColors.brand);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Dupla')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Individual')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    expect(tester.getSize(chip('format-dupla')).height, 48);
    semantics.dispose();
  });

  testWidgets('com menos movimento a folha abre no lugar', (tester) async {
    await openSheet(tester, disableAnimations: true);
    expect(find.text('Filtros'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (label, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('cabe em 320x568 no tema $label com texto ${scale}x', (
        tester,
      ) async {
        await openSheet(
          tester,
          size: const Size(320, 568),
          textScale: scale,
          theme: theme,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Ver 10 resultados').hitTestable(), findsOneWidget);

        await tapVisible(tester, find.text('Só com inscrições abertas'));
        expect(find.text('Ver 9 resultados').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
