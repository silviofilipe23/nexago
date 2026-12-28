import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_pulso_logic.dart';

const _width = 358.0;

void main() {
  group('trilha: do dedo para a nota', () {
    test('cada quinto da trilha é uma estrela', () {
      expect(arenaPulsoRatingAt(1, _width), 1);
      expect(arenaPulsoRatingAt(71, _width), 1);
      expect(arenaPulsoRatingAt(73, _width), 2);
      expect(arenaPulsoRatingAt(179, _width), 3);
      expect(arenaPulsoRatingAt(357, _width), 5);
    });

    test('fora da trilha fica na ponta mais próxima', () {
      expect(arenaPulsoRatingAt(-40, _width), 1);
      expect(arenaPulsoRatingAt(900, _width), 5);
      expect(arenaPulsoRatingAt(20, 0), 1);
    });

    test('tocar no centro de uma estrela dá a nota dela', () {
      for (var star = 1; star <= 5; star++) {
        final center = arenaPulsoStarCenter(star, _width);
        expect(arenaPulsoRatingAt(center, _width), star);
      }
    });

    test('a folga lateral junta as estrelas sem tirá-las do meio', () {
      expect(arenaPulsoStarCenter(3, _width, inset: 54), _width / 2);
      expect(arenaPulsoStarCenter(1, _width, inset: 54), 54 + 25);
    });

    test('a lente não passa do centro das estrelas das pontas', () {
      expect(arenaPulsoLensX(-10, _width), arenaPulsoStarCenter(1, _width));
      expect(arenaPulsoLensX(999, _width), arenaPulsoStarCenter(5, _width));
      expect(arenaPulsoLensX(120, _width), 120);
    });

    test('a estrela sob o dedo cresce mais que as vizinhas', () {
      final center = arenaPulsoStarCenter(2, _width);
      final under = arenaPulsoNearness(center, center);
      final next = arenaPulsoNearness(arenaPulsoStarCenter(3, _width), center);
      expect(under, 1);
      expect(next, inExclusiveRange(0, 0.2));
    });
  });

  group('controle ajustável (leitor de tela)', () {
    test('aumenta e diminui sem sair de 1 a 5', () {
      expect(arenaPulsoStep(3, 1), 4);
      expect(arenaPulsoStep(3, -1), 2);
      expect(arenaPulsoStep(5, 1), isNull);
      expect(arenaPulsoStep(1, -1), isNull);
    });

    test('sem nota, aumentar começa no 1 e diminuir não faz nada', () {
      expect(arenaPulsoStep(null, 1), 1);
      expect(arenaPulsoStep(null, -1), isNull);
    });
  });

  test('humor: vermelho em 1 e 2, âmbar em 3, verde em 4 e 5', () {
    expect(arenaPulsoMoodOf(null), ArenaPulsoMood.none);
    expect(arenaPulsoMoodOf(1), ArenaPulsoMood.bad);
    expect(arenaPulsoMoodOf(2), ArenaPulsoMood.bad);
    expect(arenaPulsoMoodOf(3), ArenaPulsoMood.regular);
    expect(arenaPulsoMoodOf(4), ArenaPulsoMood.good);
    expect(arenaPulsoMoodOf(5), ArenaPulsoMood.good);
  });

  test('acende um refletor por estrela', () {
    expect(arenaPulsoBeams(null), [0, 0, 0, 0, 0]);
    final two = arenaPulsoBeams(2);
    expect(two.take(2), everyElement(greaterThan(0)));
    expect(two.skip(2), everyElement(0));
    expect(arenaPulsoBeams(5).last, greaterThan(two.first));
  });

  group('fase do palco', () {
    ArenaPulsoStage stage({
      int? rating,
      int? settled,
      bool writing = false,
      bool sent = false,
    }) =>
        arenaPulsoStageFor(
          rating: rating,
          settled: settled,
          writing: writing,
          sent: sent,
        );

    test('pergunta, prévia com o dedo na trilha e nota firme', () {
      expect(stage(), ArenaPulsoStage.ask);
      expect(stage(rating: 4), ArenaPulsoStage.preview);
      expect(stage(rating: 4, settled: 4), ArenaPulsoStage.rate);
      expect(stage(rating: 2, settled: 4), ArenaPulsoStage.rate);
    });

    test('comentário e fim', () {
      expect(
        stage(rating: 4, settled: 4, writing: true),
        ArenaPulsoStage.write,
      );
      expect(
        stage(rating: 4, settled: 4, writing: true, sent: true),
        ArenaPulsoStage.sent,
      );
    });
  });

  group('convite da abertura', () {
    test('percorre as cinco estrelas em ordem e termina', () {
      const firstPeak = 1286.0;
      expect(arenaPulsoInvitePulse(firstPeak, 1), closeTo(1, 0.01));
      expect(arenaPulsoInvitePulse(firstPeak + 696 * 4, 5), closeTo(1, 0.01));
      expect(arenaPulsoInvitePulse(0, 5), 0);
      final end = arenaPulsoInviteLength.inMilliseconds.toDouble();
      for (var star = 1; star <= 5; star++) {
        expect(arenaPulsoInvitePulse(end, star), 0);
      }
    });

    test('a lente do convite aparece, anda e some', () {
      expect(arenaPulsoInviteLens(0).opacity, 0);
      final middle = arenaPulsoInviteLens(900 + 4800 * 0.4);
      expect(middle.opacity, 1);
      expect(middle.travel, inExclusiveRange(0.4, 0.7));
      final end = arenaPulsoInviteLength.inMilliseconds.toDouble();
      expect(arenaPulsoInviteLens(end).opacity, 0);
    });
  });

  group('medidas', () {
    ArenaPulsoMetrics metrics({
      double width = 390,
      double height = 844,
      double top = 59,
      double bottom = 34,
      double keyboard = 0,
      double textScale = 1,
    }) =>
        ArenaPulsoMetrics(
          width: width,
          height: height,
          safeTop: top,
          safeBottom: bottom,
          keyboard: keyboard,
          textScale: textScale,
        );

    test('no aparelho do desenho, os números do desenho', () {
      final m = metrics();
      expect(m.headerTop, 59);
      expect(m.dockBottom, 34);
      expect(m.columnWidth, 390);
      expect(m.trackWidth, 358);
      expect(m.moodSize, 68);
      expect(m.photoHeight(ArenaPulsoStage.ask), 640);
      expect(m.photoHeight(ArenaPulsoStage.rate), 512);
    });

    test('com teclado a doca sobe para logo acima dele', () {
      expect(metrics(bottom: 0, keyboard: 336).dockBottom, 348);
    });

    test('tela baixa encolhe a palavra do humor, com piso', () {
      expect(metrics(height: 667, top: 20, bottom: 0).moodSize, 68);
      final small = metrics(width: 320, height: 568, top: 20, bottom: 0);
      expect(small.moodSize, lessThan(68));
      expect(
        metrics(width: 844, height: 390, top: 0, bottom: 21).moodSize,
        ArenaPulsoMetrics.moodSizeMin,
      );
    });

    test('no tablet a coluna para na largura de leitura', () {
      final m = metrics(width: 834, height: 1194);
      expect(m.columnWidth, ArenaPulsoMetrics.maxColumn);
      expect(m.columnLeft, (834 - ArenaPulsoMetrics.maxColumn) / 2);
    });

    test('fonte grande ou tela estreita empilha a pergunta do horário', () {
      expect(metrics().stacksOnTime, isFalse);
      expect(metrics(width: 320).stacksOnTime, isTrue);
      expect(metrics(textScale: 1.3).stacksOnTime, isTrue);
    });
  });
}
