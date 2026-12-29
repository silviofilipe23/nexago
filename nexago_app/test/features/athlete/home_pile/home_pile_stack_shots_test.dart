import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_upcoming.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_all_clear.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_error.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_palette.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_skeleton.dart';

import 'home_pile_stack_test_support.dart';
import 'home_pile_test_support.dart';

/// Capturas da pilha com miolos de mentira, para comparar com o desenho:
/// `HOME_PILE_SHOTS=/pasta flutter test --no-pub <este arquivo>`.

/// O teste troca sombra por contorno; na captura ela precisa aparecer.
void _shot(
  String description,
  Future<void> Function(WidgetTester tester) body,
) => testWidgets(description, skip: homePileShotsDir == null, (tester) async {
  debugDisableShadows = false;
  try {
    await body(tester);
  } finally {
    debugDisableShadows = true;
  }
});

/// Só o bastante para ver a cor, o véu e a rotação trabalhando.
class _ShotBody extends StatelessWidget {
  const _ShotBody(this.card);

  final HomePileCard card;

  @override
  Widget build(BuildContext context) {
    final palette = homePilePaletteOf(context, card.tone);
    TextStyle style(double size, Color color) =>
        AppTypography.soraRegular(fontSize: size, color: color, height: 1.1);
    return LayoutBuilder(
      builder: (_, box) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(card.summary, style: style(16, palette.accent), maxLines: 1),
            if (box.maxHeight > 200)
              Text('19:00', style: style(80, palette.onSurface)),
            Text(
              'Arena Pé na Areia',
              maxLines: 1,
              style: style(18, palette.onSurface),
            ),
            const Spacer(),
            Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.brand,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Text('Como chegar', style: style(18, AppColors.canvas)),
            ),
          ],
        ),
      ),
    );
  }
}

Future<PileHostState> _pump(
  WidgetTester tester,
  Brightness brightness,
  List<HomePileCard> cards,
) => pumpPile(
  tester,
  cards: cards,
  brightness: brightness,
  bodyBuilder: (_, card) => _ShotBody(card),
);

Future<void> _run(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _dragScenes(
  WidgetTester tester,
  Brightness brightness,
  String suffix,
) async {
  final host = await _pump(tester, brightness, pileSixCards());
  await savePileShot(tester, 'fechada-$suffix');

  final front = pileRectOf(tester, host.cards.first.id);
  final gesture = await tester.startGesture(front.center);
  await gesture.moveBy(const Offset(30, 0));
  await gesture.moveBy(const Offset(60, 6));
  await _run(tester, 20);
  await savePileShot(tester, 'arrasto-antes-$suffix');
  await gesture.moveBy(const Offset(110, 10));
  await _run(tester, 20);
  await savePileShot(tester, 'arrasto-vale-$suffix');
  await gesture.up();
  await _run(tester, 7);
  await savePileShot(tester, 'soltou-$suffix');
  await tester.pumpAndSettle();
}

Future<void> _listScenes(
  WidgetTester tester,
  Brightness brightness,
  String suffix,
) async {
  final host = await _pump(tester, brightness, pileSixCards());
  final counter = tester.getCenter(find.text('1 de 6'));
  await tester.tapAt(counter);
  await _run(tester, 6);
  await savePileShot(tester, 'leque-abrindo-$suffix');
  await tester.pumpAndSettle();
  await savePileShot(tester, 'leque-$suffix');
  await tester.tapAt(tester.getCenter(find.text('1 de 6')));
  await tester.pumpAndSettle();

  // O último para a frente: sai de baixo pelo lado e volta por cima.
  final last = host.cards.last;
  host.replace([last, ...host.cards.take(5)]);
  await _run(tester, 8);
  await savePileShot(tester, 'traz-saindo-$suffix');
  await _run(tester, 16);
  await savePileShot(tester, 'traz-voltando-$suffix');
  await tester.pumpAndSettle();

  host.remove(last.id);
  await _run(tester, 9);
  await savePileShot(tester, 'resolvido-$suffix');
  await tester.pumpAndSettle();
}

List<HomePileUpcomingRow> _rows() => buildHomePileUpcoming([
  pileBookingCard(),
  pileTrainingCard(pileTraining(rsvp: 'yes')),
]);

void main() {
  setUpAll(setUpHomePileStackTests);

  const sizes = [Size(390, 844), Size(320, 568)];

  for (final brightness in Brightness.values) {
    for (final size in sizes) {
      final theme = brightness == Brightness.dark ? 'escuro' : 'claro';
      final suffix = '${size.height.toInt()}-$theme';

      _shot('arrasto ($suffix)', (tester) async {
        setHomePileSurface(tester, size: size);
        await _dragScenes(tester, brightness, suffix);
      });

      _shot('leque e lista ($suffix)', (tester) async {
        setHomePileSurface(tester, size: size);
        await _listScenes(tester, brightness, suffix);
      });

      _shot('Focus e um cartão só ($suffix)', (tester) async {
        setHomePileSurface(tester, size: size);
        final focus = HomePileFocusCard(pileFocus(match: pileMatch()));
        await _pump(tester, brightness, [focus, ...pileSixCards().skip(1)]);
        await savePileShot(tester, 'focus-$suffix');
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, brightness, [const HomePileFirstReserveCard()]);
        await savePileShot(tester, 'uma-$suffix');
      });

      _shot('sem cartões ($suffix)', (tester) async {
        setHomePileSurface(tester, size: size);
        final rows = _rows();
        final scenes = <String, Widget>{
          'tudo-em-dia': HomePileAllClear(
            headline: homePileUpcomingHeadline(rows),
            rows: rows,
            onRowTap: (_) {},
          ),
          'esqueleto': const HomePileSkeleton(),
          'erro': HomePileError(
            message: 'Sem conexão. Confira a internet e tente de novo.',
            onRetry: () {},
          ),
        };
        for (final MapEntry(:key, :value) in scenes.entries) {
          await pumpPileArea(tester, value, brightness: brightness);
          await _run(tester, 60);
          await savePileShot(tester, '$key-$suffix');
        }
      });
    }

    _shot('letra 1,3× em 320 (${brightness.name})', (tester) async {
      final theme = brightness == Brightness.dark ? 'escuro' : 'claro';
      setHomePileSurface(tester, size: sizes.last, textScale: 1.3);
      await _pump(tester, brightness, pileSixCards());
      await savePileShot(tester, 'letra-fechada-$theme');
      await tester.tapAt(tester.getCenter(find.text('1 de 6')));
      await tester.pumpAndSettle();
      await savePileShot(tester, 'letra-leque-$theme');
    });
  }
}
