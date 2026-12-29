import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_partner_seat/partner_seat_layout.dart';

void main() {
  PartnerSeatLayout layout({
    PartnerSeatMode mode = PartnerSeatMode.stage,
    int seats = 2,
    double width = 358,
    PartnerSeatFoot foot = PartnerSeatFoot.none,
    bool hasChosen = false,
    bool hasError = false,
    double textScale = 1,
  }) => PartnerSeatLayout.of(
    mode: mode,
    seatCount: seats,
    width: width,
    foot: foot,
    hasChosen: hasChosen,
    hasError: hasError,
    textScale: textScale,
  );

  test('os lugares cabem no encaixe, sem um cobrir o outro', () {
    for (final mode in [PartnerSeatMode.stage, PartnerSeatMode.done]) {
      for (final width in [288.0, 328.0, 358.0, 480.0]) {
        for (final seats in [2, 3, 4, 5, 6]) {
          final it = layout(mode: mode, seats: seats, width: width);
          final why = '$mode, $seats lugares em $width';
          expect(it.recess.left, greaterThanOrEqualTo(0), reason: why);
          expect(it.recess.right, lessThanOrEqualTo(width), reason: why);
          for (var i = 0; i < seats; i++) {
            final seat = it.seatRect(i);
            expect(seat.left, greaterThanOrEqualTo(it.recess.left - 0.01));
            expect(seat.right, lessThanOrEqualTo(it.recess.right + 0.01));
            if (i == 0) continue;
            expect(
              seat.left,
              greaterThanOrEqualTo(it.seatRect(i - 1).right),
              reason: why,
            );
          }
        }
      }
    }
  });

  test('a faixa do teclado tem 64 e o convite não a faz crescer', () {
    expect(layout(mode: PartnerSeatMode.band).height, 64);
    expect(layout(mode: PartnerSeatMode.band, hasChosen: true).height, 64);
  });

  test('com alguém no lugar os discos se aproximam', () {
    expect(layout(hasChosen: true).step, lessThan(layout().step));
  });

  test('o erro abre espaço para a frase em cima do botão', () {
    const foot = PartnerSeatFoot.invite;
    final plain = layout(foot: foot, hasChosen: true);
    final failed = layout(foot: foot, hasChosen: true, hasError: true);

    expect(failed.footTop, greaterThan(plain.footTop));
    expect(failed.height - plain.height, PartnerSeatLayout.errorHeight(1));
  });

  test('fonte maior aumenta o estojo, não os discos', () {
    final normal = layout(foot: PartnerSeatFoot.invite);
    final large = layout(foot: PartnerSeatFoot.invite, textScale: 1.3);

    expect(large.height, greaterThan(normal.height));
    expect(large.discSize, normal.discSize);
  });

  test('tela baixa perde primeiro os passos, depois o título', () {
    PartnerSeatStage stage(double available) =>
        PartnerSeatStage.of(available: available, seatCount: 2, width: 358);

    expect(stage(640).hasSteps, isTrue);
    expect(stage(640).hasTitle, isTrue);
    expect(stage(560).hasSteps, isFalse);
    expect(stage(560).hasTitle, isTrue);
    expect(stage(460).hasTitle, isFalse);
  });
}
