import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_card_motion.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_geometry.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_motion.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_spring.dart';

import 'home_pile_stack_test_support.dart';

const _roomy = HomePileGeometry(area: Size(358, 477));
const _tight = HomePileGeometry(area: Size(288, 229));

void main() {
  setUpAll(setUpHomePileStackTests);

  group('HomePileSpring', () {
    test('chega ao mesmo lugar com quadro curto ou longo', () {
      final smooth = HomePileSpring.pixels(0)..springTo(100, velocity: 900);
      final janky = HomePileSpring.pixels(0)..springTo(100, velocity: 900);
      for (var i = 0; i < 12; i++) {
        smooth.advance(0.01);
      }
      janky.advance(0.12);
      expect(smooth.value, moreOrLessEquals(janky.value, epsilon: 0.01));
    });

    test('trocar o alvo no meio mantém posição e velocidade', () {
      final spring = HomePileSpring.pixels(0)..springTo(100);
      spring.advance(0.08);
      final (value, velocity) = (spring.value, spring.velocity);
      spring.springTo(-50);
      expect(spring.value, value);
      expect(spring.velocity, velocity);
    });

    test('para no alvo', () {
      final spring = HomePileSpring(0)..springTo(1);
      var steps = 0;
      while (spring.advance(1 / 60)) {
        expect(++steps, lessThan(120));
      }
      expect(spring.value, 1);
      expect(spring.isAtRest, isTrue);
    });
  });

  group('HomePileGeometry', () {
    test('as medidas do protótipo em 390×844', () {
      expect(_roomy.peek, 71);
      expect(_roomy.cardHeight, 406);
      expect(_roomy.levelAt(1), (rise: 32.0, scale: 0.955, veil: 0.2));
      expect(_roomy.fanStep(6), 48);
      expect(_roomy.fanScrollExtent(6), 0);
    });

    test('em tela baixa sobra mais cartão e só a primeira aba se lê', () {
      expect(_tight.peek, lessThan(50));
      expect(_tight.isTabReadable(1), isTrue);
      expect(_tight.isTabReadable(2), isFalse);
      expect(_roomy.isTabReadable(2), isTrue);
      expect(_tight.fanScrollExtent(6), greaterThan(0));
    });

    test('a resistência cresce e tem volta', () {
      expect(_roomy.resisted(400), lessThan(90));
      expect(_roomy.resisted(400), greaterThan(_roomy.resisted(200)));
      expect(_roomy.fingerFor(_roomy.resisted(-120)), closeTo(-120, 0.01));
    });

    test('gira com o deslocamento, com teto', () {
      expect(_roomy.tiltFor(100), greaterThan(0));
      expect(_roomy.tiltFor(-9000), -_roomy.tiltFor(9000));
    });
  });

  group('HomePileMotion', () {
    HomePileMotion motionWith(int count) => HomePileMotion(onWake: () {})
      ..layout(_roomy)
      ..sync(pileSixCards().take(count).toList());

    test('a velocidade do dedo entra na mola ao voltar', () {
      double furthest(double velocity) {
        final motion = motionWith(3)
          ..startDrag(canSwipe: true, acknowledges: false)
          ..dragBy(60, 0);
        expect(motion.endDrag(velocity), isFalse);
        var peak = 0.0;
        while (motion.tick(1 / 120)) {
          final x = motion.front!.x.value;
          if (x > peak) peak = x;
        }
        return peak;
      }

      expect(furthest(450), greaterThan(furthest(0) + 2));
    });

    test('jogado mais forte sai mais cedo', () {
      int ticksToTurn(double velocity) {
        final motion = motionWith(3)
          ..startDrag(canSwipe: true, acknowledges: false)
          ..dragBy(100, 0);
        final card = motion.front!;
        expect(motion.endDrag(velocity), isTrue);
        var ticks = 0;
        while (card.flight == HomePileFlight.thrown) {
          motion.tick(1 / 240);
          ticks++;
        }
        return ticks;
      }

      expect(ticksToTurn(3000), lessThan(ticksToTurn(0)));
    });

    test('girar a tela no meio da saída não prende o cartão', () {
      final motion = motionWith(3)..sync(pileSixCards().sublist(1, 3));
      motion.tick(0.05);
      motion.layout(const HomePileGeometry(area: Size(800, 1200)));
      var steps = 0;
      while (motion.tick(1 / 60)) {
        expect(++steps, lessThan(300));
      }
      expect(motion.layers, hasLength(2));
    });
  });
}
