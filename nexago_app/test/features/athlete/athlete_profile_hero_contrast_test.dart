import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_logic.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_providers.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_providers.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_profile_main_view.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_hero.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_hero_cover.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/squad/application/squad_providers.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';

/// Razão de contraste WCAG entre [fg] (composto sobre [bg]) e [bg].
double contrastRatio(Color fg, Color bg) {
  final a = Color.alphaBlend(fg, bg).computeLuminance();
  final b = bg.computeLuminance();
  final (hi, lo) = a > b ? (a, b) : (b, a);
  return (hi + 0.05) / (lo + 0.05);
}

// Apelido diferente do nome: o topo mostra as duas linhas.
const _profile = AthleteProfile(
  id: 'u1',
  name: 'Maria Alves',
  nickname: 'Mari',
  sport: 'Vôlei de praia',
  level: 'Intermediário',
  city: 'Goiânia',
  state: 'GO',
  onboardingCompleted: true,
);

// xp 340 com o elo desligado → só "340 XP" (XP não vira nível).
const _gamification = GamificationSummary(
  xp: 340,
  level: 3,
  streak: 2,
  totalGames: 12,
  lastGameDate: null,
  updatedAt: null,
);

Future<void> _pumpProfile(WidgetTester tester, ThemeData theme) async {
  tester.view.physicalSize = const Size(402, 874);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sandRankEnabledProvider.overrideWith((ref) => Stream.value(false)),
        athleteProfileStatsProvider.overrideWith(
          (ref) async => AthleteProfileStats.empty,
        ),
        athleteProfilePartnerMatchCountsProvider
            .overrideWith((ref) async => const {}),
        currentAthletePlayPartnersProvider
            .overrideWith((ref) async => const []),
        competeHubUserRankingProvider.overrideWith((ref) async => null),
        squadEntryProvider.overrideWithValue(MySquad.none),
        currentAthleteMatchHistoryBundleProvider.overrideWith(
          (ref) async => const AthleteMatchHistoryBundle(
            matches: [],
            tournaments: [],
            seasonSummary: AthleteSeasonSummary(
              year: 2026,
              winRatePercent: 0,
              wins: 0,
              losses: 0,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: theme,
        home: Scaffold(
          body: AthleteProfileMainView(
            profile: _profile,
            embedded: true,
            readOnly: false,
            totalBookings: 0,
            nextBooking: null,
            gamificationSummary: _gamification,
            badges: const [],
            onEdit: () {},
            onShare: () {},
            onOpenSettings: () {},
            onCompleteProfile: () {},
            onOpenAgenda: () {},
            onOpenAchievements: () {},
            onOpenMatchHistory: () {},
            onOpenPartner: (_) {},
            onOpenLevels: () {},
            onInvite: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

AppThemeColors _colors(WidgetTester tester) =>
    AppThemeColors(Theme.of(tester.element(find.byType(Scaffold))).colorScheme);

final _coverBox = find.byType(AthleteProfileHeroCover);

/// Degradês da capa: o do fundo pintado (sem foto nem arte) e o véu por cima.
List<LinearGradient> _coverGradients(WidgetTester tester) => [
      for (final box in tester.widgetList<DecoratedBox>(
        find.descendant(of: _coverBox, matching: find.byType(DecoratedBox)),
      ))
        if (box.decoration case BoxDecoration(
          gradient: final LinearGradient gradient
        ))
          gradient,
    ];

/// Cada fundo possível atrás de [element], que está sobre a capa: o que os
/// ancestrais pintam (botão de vidro), composto sobre cada cor do véu sobre
/// cada cor da capa. A capa é irmã do conteúdo no Stack, e com a safe area o
/// botão pode cair em qualquer altura dela.
List<Color> _backdropsOf(WidgetTester tester, Element element) {
  final fills = <Color>[];
  element.visitAncestorElements((e) {
    if (e.widget is CustomScrollView) return false;
    final fill = switch (e.widget) {
      Material(:final type, :final color?)
          when type != MaterialType.transparency =>
        color,
      DecoratedBox(
        position: DecorationPosition.background,
        decoration: BoxDecoration(:final color?),
      ) =>
        color,
      ColoredBox(:final color) => color,
      _ => null,
    };
    if (fill != null) fills.add(fill);
    return true;
  });
  final [cover, veil] = _coverGradients(tester);
  return [
    for (final art in cover.colors)
      for (final stop in veil.colors)
        fills.reversed.fold(
          Color.alphaBlend(stop, Color.alphaBlend(art, AppColors.canvas)),
          (bg, fill) => Color.alphaBlend(fill, bg),
        ),
  ];
}

/// Cor de [element] a 3:1 sobre todo fundo possível na capa (WCAG 1.4.11).
void _expectOnCover(
  WidgetTester tester,
  Color fg,
  Element element,
  String what,
) {
  for (final bg in _backdropsOf(tester, element)) {
    expect(
      contrastRatio(fg, bg),
      greaterThanOrEqualTo(3.0),
      reason: '$what ($fg) sobre $bg',
    );
  }
}

Finder _rich(String text) => find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText() == text,
    );

/// Cor do primeiro trecho de [text].
Color _textColor(WidgetTester tester, String text) {
  Color? color;
  tester.widget<RichText>(_rich(text)).text.visitChildren((span) {
    if (span is! TextSpan || span.text == null) return true;
    color = span.style?.color;
    return false;
  });
  return color ?? tester.widget<RichText>(_rich(text)).text.style!.color!;
}

/// Texto [text] abaixo da capa, direto no canvas, a 4,5:1.
void _expectTextOnCanvas(WidgetTester tester, String text) {
  final canvas = _colors(tester).canvas;
  expect(
    tester.getRect(_rich(text)).top,
    greaterThanOrEqualTo(tester.getRect(_coverBox).bottom),
    reason: '"$text" tem de ficar fora da capa',
  );
  final color = _textColor(tester, text);
  expect(
    contrastRatio(color, canvas),
    greaterThanOrEqualTo(4.5),
    reason: '"$text" ($color) sobre $canvas',
  );
}

/// Ícone [icon] de uma ação, a 3:1 sobre o círculo dela.
void _expectActionIcon(WidgetTester tester, IconData icon) {
  final finder = find.byIcon(icon);
  final circle = tester.widget<Ink>(
    find.ancestor(of: finder, matching: find.byType(Ink)).first,
  );
  final color = tester.widget<Icon>(finder).color!;
  final fill = (circle.decoration! as BoxDecoration).color!;
  expect(
    contrastRatio(color, fill),
    greaterThanOrEqualTo(3.0),
    reason: 'Ícone $icon ($color) sobre $fill',
  );
}

final _contextLine = '${_profile.locationLabel} · Vôlei de praia';

void main() {
  for (final (name, theme) in [
    ('claro', AppTheme.light),
    ('escuro', AppTheme.dark),
  ]) {
    group('tema $name', () {
      testWidgets('nome, nome completo, cidade e esporte legíveis', (
        tester,
      ) async {
        await _pumpProfile(tester, theme);

        _expectTextOnCanvas(tester, 'Mari');
        _expectTextOnCanvas(tester, 'Maria Alves');
        _expectTextOnCanvas(tester, _contextLine);
      });

      testWidgets('ações do topo legíveis', (tester) async {
        await _pumpProfile(tester, theme);

        for (final (label, icon) in [
          ('Editar', Icons.edit_outlined),
          ('Níveis', Icons.layers_outlined),
          ('Convidar', Icons.card_giftcard_rounded),
        ]) {
          _expectTextOnCanvas(tester, label);
          _expectActionIcon(tester, icon);
        }
      });

      testWidgets('botões e ponto de aviso visíveis sobre a capa', (
        tester,
      ) async {
        await _pumpProfile(tester, theme);

        final hero = find.byType(AthleteProfileHero);
        for (final icon in [Icons.settings_outlined, Icons.ios_share_rounded]) {
          final element = find
              .descendant(of: hero, matching: find.byIcon(icon))
              .evaluate()
              .single;
          final color = (element.widget as Icon).color!;
          _expectOnCover(tester, color, element, 'Ícone $icon');
        }

        final dot = find.descendant(
          of: find.byTooltip('Ajustes'),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration ==
                    const BoxDecoration(
                      color: AppColors.brand,
                      shape: BoxShape.circle,
                    ),
          ),
        );
        expect(dot, findsOneWidget);
        final button = tester.element(
          find.descendant(
            of: find.byTooltip('Ajustes'),
            matching: find.byIcon(Icons.settings_outlined),
          ),
        );
        // O fundo do ponto é o do botão, não o próprio ponto.
        _expectOnCover(tester, AppColors.brand, button, 'Ponto de aviso');
      });

      // O fim do véu não pode desbotar o XP: a capa acaba antes dele.
      testWidgets('capa acaba antes do XP, que fica legível', (tester) async {
        await _pumpProfile(tester, theme);

        _expectTextOnCanvas(tester, '340 XP');
      });
    });
  }

  // O tema escuro é o visual de referência: mexer no claro não pode mudar
  // nenhuma cor dele.
  testWidgets('tema escuro: véu e cores de referência', (tester) async {
    await _pumpProfile(tester, AppTheme.dark);
    final colors = _colors(tester);
    final veil = _coverGradients(tester).last;

    expect(veil.colors, [
      AppColors.canvas.withValues(alpha: 0.50),
      AppColors.canvas.withValues(alpha: 0),
      colors.canvas.withValues(alpha: 0),
      colors.canvas.withValues(alpha: 0.86),
      colors.canvas,
    ]);
    expect(veil.stops, [0, 0.30, 0.46, 0.86, 1]);
    expect(tester.getRect(_coverBox).topLeft, Offset.zero);

    expect(_textColor(tester, 'Mari'), colors.onSurface);
    expect(_textColor(tester, 'Maria Alves'), colors.onSurfaceMuted);
    expect(_textColor(tester, _contextLine), colors.onSurfaceMuted);
    expect(_textColor(tester, '340 XP'), colors.onSurface);
    final edit = tester.widget<Ink>(
      find
          .ancestor(
            of: find.byIcon(Icons.edit_outlined),
            matching: find.byType(Ink),
          )
          .first,
    );
    expect((edit.decoration! as BoxDecoration).color, AppColors.brand);
  });
}
