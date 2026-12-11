import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/schedule_grid_scale.dart';

void main() {
  const base = ScheduleGridScale.basePxPerMin;

  group('ScheduleGridScale', () {
    test('without matches the axis keeps the base scale of 112 per slot', () {
      final scale = ScheduleGridScale.fromSpans(const [], minuteCount: 120);
      expect(scale.minuteToY(30), ScheduleGridScale.baseSlotPx);
      expect(scale.totalHeight, 4 * ScheduleGridScale.baseSlotPx);
    });

    test('a 30-minute match fits the base scale without stretching', () {
      final scale = ScheduleGridScale.fromSpans(
        const [ScheduleGridSpan(startMin: 60, durMin: 30)],
        minuteCount: 180,
      );
      expect(scale.totalHeight, 180 * base);
      expect(
        scale.blockHeight(const ScheduleGridSpan(startMin: 60, durMin: 30)),
        ScheduleGridScale.baseSlotPx - ScheduleGridScale.blockGapPx,
      );
    });

    test('a short match stretches only its own stretch of the axis', () {
      const span = ScheduleGridSpan(startMin: 60, durMin: 15);
      final scale = ScheduleGridScale.fromSpans(const [span], minuteCount: 180);
      // O card inteiro cabe na partida de 15 min.
      expect(scale.blockHeight(span), ScheduleGridScale.fullCardPx);
      // Antes da partida, escala base.
      expect(scale.minuteToY(60), 60 * base);
      // O eixo cresceu só o que a partida pediu a mais.
      final extra = ScheduleGridScale.fullCardPx +
          ScheduleGridScale.blockGapPx -
          15 * base;
      expect(scale.totalHeight, closeTo(180 * base + extra, 0.001));
    });

    test('overlapping asks keep the larger rate', () {
      const short = ScheduleGridSpan(startMin: 0, durMin: 10);
      const shorter = ScheduleGridSpan(startMin: 0, durMin: 5);
      final scale = ScheduleGridScale.fromSpans(
        const [short, shorter],
        minuteCount: 60,
      );
      expect(scale.blockHeight(shorter), ScheduleGridScale.fullCardPx);
      expect(
        scale.blockHeight(short),
        greaterThanOrEqualTo(ScheduleGridScale.fullCardPx),
      );
    });

    test('minuteToY keeps the base scale outside the drawn axis', () {
      final scale = ScheduleGridScale.fromSpans(const [], minuteCount: 60);
      expect(scale.minuteToY(-30), -30 * base);
      expect(scale.minuteToY(90), 90 * base);
    });
  });
}
