import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_achievements_tab.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_cover.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_dock.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_palette.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_sports_section.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_tab_bar.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_tab_deck.dart';

import '../../core/theme/state_tone_contrast.dart';
import 'public_profile/public_profile_test_support.dart';

const _profile = AthleteProfile(
  id: testAthleteId,
  name: 'Maria Alves',
  nickname: 'Mari',
  sport: 'Vôlei de praia',
  primarySportFirestoreId: 'VOLEI_PRAIA',
  level: 'Intermediário',
  city: 'Goiânia',
  state: 'GO',
);

/// Cor do degradê [g] na altura [t] (0 no topo, 1 no pé).
Color _sample(LinearGradient g, double t) {
  final stops = g.stops!;
  for (var i = 1; i < stops.length; i++) {
    if (t <= stops[i]) {
      final f = (t - stops[i - 1]) / (stops[i] - stops[i - 1]);
      return Color.lerp(g.colors[i - 1], g.colors[i], f)!;
    }
  }
  return g.colors.last;
}

Color _textColor(WidgetTester tester, Finder text) => tester
    .widget<RichText>(
        find.descendant(of: text, matching: find.byType(RichText)))
    .text
    .style!
    .color!;

Future<void> _pump(WidgetTester tester, ThemeData theme, Widget child) async {
  tester.view.physicalSize = const Size(402, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pump();
}

/// Confere todo texto (4,5:1) e ícone (3:1) dentro de [within]. A folha é irmã
/// do conteúdo na pilha, e não ancestral: onde nada pinta por cima, o fundo é
/// [ground].
int _expectAllLegible(Finder within, Color ground) {
  var checked = 0;
  for (final rich in find
      .descendant(of: within, matching: find.byType(RichText))
      .evaluate()) {
    final painted = backdropOf(rich);
    final bg = painted == PublicProfileStageColors.ground ? ground : painted;
    final isIcon = rich.findAncestorWidgetOfExactType<Icon>() != null;
    void visit(InlineSpan span, Color? inherited) {
      if (span is! TextSpan) return;
      final color = span.style?.color ?? inherited;
      final text = span.text ?? '';
      if (text.trim().isNotEmpty) {
        expect(
          contrastRatio(color!, bg),
          greaterThanOrEqualTo(isIcon ? 3.0 : 4.5),
          reason: '"$text" ($color) sobre $bg',
        );
        checked++;
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        visit(child, color);
      }
    }

    visit((rich.widget as RichText).text, null);
  }
  return checked;
}

void main() {
  setUpAll(setUpPublicProfileTests);

  for (final (name, theme, brightness) in [
    ('claro', AppTheme.light, Brightness.light),
    ('escuro', AppTheme.dark, Brightness.dark),
  ]) {
    group('tema $name', () {
      // A identidade é branca e fica no pé da capa. O véu é quem garante a
      // leitura, então ele tem de estar escuro em cada linha de texto mesmo
      // sobre a foto mais clara possível (branca).
      testWidgets('nome, apelido, cidade e ranking legíveis sobre a capa', (
        tester,
      ) async {
        usePublicProfileScreen(tester);
        await PublicProfileHarness(tester)
            .open(profile: _profile, brightness: brightness);

        // O mesmo véu nos dois temas.
        final veilFinder = find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).gradient ==
                  PublicProfileCover.footGradient,
        );
        final veilRect = tester.getRect(veilFinder);

        for (final text in [
          'Maria',
          'Alves',
          '@mari · Goiânia · GO',
          'Ranking BR',
          '#12',
          'seguidores',
          'seguindo',
        ]) {
          final finder = find.text(text).first;
          final color = _textColor(tester, finder);
          final rect = tester.getRect(finder);
          for (final y in [rect.top, rect.center.dy, rect.bottom]) {
            final t = ((y - veilRect.top) / veilRect.height).clamp(0.0, 1.0);
            for (final photo in [AppColors.white, AppColors.black]) {
              final bg = Color.alphaBlend(
                _sample(PublicProfileCover.footGradient, t),
                photo,
              );
              expect(
                contrastRatio(color, bg),
                greaterThanOrEqualTo(4.5),
                reason: '"$text" ($color) a ${(t * 100).round()}% do véu '
                    'sobre foto $photo',
              );
            }
          }
        }
      });

      testWidgets('card do esporte principal e dos outros: texto legível', (
        tester,
      ) async {
        await _pump(
          tester,
          theme,
          const PublicProfileSportsSection(
            sports: [
              AthletePublicSportEntry(
                label: 'Vôlei de praia',
                levelLabel: 'Intermediário',
                levelSegments: 3,
                isPrimary: true,
                firestoreCode: 'VOLEI_PRAIA',
              ),
              AthletePublicSportEntry(
                label: 'Corrida',
                levelLabel: 'Iniciante 1',
                levelSegments: 1,
                isPrimary: false,
                firestoreCode: 'CORRIDA',
              ),
            ],
          ),
        );

        for (final text in [
          'Vôlei de praia',
          'Intermediário',
          'Corrida',
          'Iniciante 1',
          'Nível',
          'Ranking',
          '—',
        ]) {
          for (final element in find.text(text).evaluate()) {
            final color = _textColor(tester, find.byWidget(element.widget));
            expect(
              contrastRatio(color, backdropOf(element)),
              greaterThanOrEqualTo(4.5),
              reason: '"$text" ($color) sobre ${backdropOf(element)}',
            );
          }
        }
      });

      testWidgets('medalhas e degraus de Conquistas legíveis', (tester) async {
        usePublicProfileScreen(tester);
        final harness = PublicProfileHarness(tester);
        await harness.open(brightness: brightness);
        await harness.toggleSheet();
        await harness.tapTab('achievements');

        for (final place in ['1º', '2º', '3º']) {
          for (final element in find.text(place).evaluate()) {
            final color = _textColor(tester, find.byWidget(element.widget));
            expect(
              contrastRatio(color, backdropOf(element)),
              greaterThanOrEqualTo(4.5),
              reason: '"$place" ($color) sobre ${backdropOf(element)}',
            );
          }
        }

        // Quatro degraus: rótulo e contagem de cada um.
        expect(
          _expectAllLegible(
            find.byKey(PublicProfileAchievementsTab.summaryKey),
            _sheetOf(brightness),
          ),
          8,
        );
      });

      testWidgets('toda a folha, as abas e a doca passam de 4,5:1', (
        tester,
      ) async {
        usePublicProfileScreen(tester);
        final harness = PublicProfileHarness(tester);
        await harness.open(brightness: brightness);
        await harness.toggleSheet();

        for (final tab in ['overview', 'matches', 'peladas', 'achievements']) {
          await harness.tapTab(tab);
          expect(
            _expectAllLegible(
              find.byType(PublicProfileTabDeck),
              _sheetOf(brightness),
            ),
            greaterThan(10),
            reason: tab,
          );
          _expectAllLegible(
            find.byType(PublicProfileTabBar),
            _sheetOf(brightness),
          );
        }
        _expectAllLegible(
          find.byType(PublicProfileDock),
          _sheetOf(brightness),
        );
      });
    });
  }

  // A capa é escura nos dois temas: o véu termina no preto da tela.
  test('o véu escurece sem voltar atrás até o fundo da capa', () {
    const veil = PublicProfileCover.footGradient;
    final alphas = [for (final c in veil.colors) c.a];
    expect(alphas, orderedEquals([...alphas]..sort()));
    expect(veil.colors.last, PublicProfileStageColors.ground);
    expect(veil.colors.last.a, 1);
  });
}

Color _sheetOf(Brightness brightness) {
  final colors = AppThemeColors.ofBrightness(brightness);
  return brightness == Brightness.dark
      ? colors.surfaceRaised
      : colors.surfaceCard;
}
