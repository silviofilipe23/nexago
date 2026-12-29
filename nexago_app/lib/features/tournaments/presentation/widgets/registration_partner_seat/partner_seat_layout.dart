import 'dart:math' as math;
import 'dart:ui';

/// Quanto a vaga ocupa da tela.
enum PartnerSeatMode {
  /// Parada, com tudo à mostra.
  stage,

  /// Menor, com os resultados embaixo.
  list,

  /// Uma faixa, com a busca em foco.
  band,

  /// Sozinha no meio, com o convite a caminho.
  done,
}

/// O que ocupa o pé do estojo.
enum PartnerSeatFoot { none, steps, reservation, invite }

/// Onde cada peça da vaga fica, em px dentro do estojo.
///
/// As medidas são as do desenho, num estojo de [_drawnWidth]; os discos
/// acompanham a largura e o que é texto acompanha a fonte.
class PartnerSeatLayout {
  const PartnerSeatLayout._({
    required this.mode,
    required this.recess,
    required this.discSize,
    required this.pad,
    required this.step,
    required this.captionTop,
    required this.captionWidth,
    required this.errorTop,
    required this.footTop,
    required this.footHeight,
    required this.height,
  });

  factory PartnerSeatLayout.of({
    required PartnerSeatMode mode,
    required int seatCount,
    required double width,
    bool hasChosen = false,
    bool hasError = false,
    PartnerSeatFoot foot = PartnerSeatFoot.none,
    double textScale = 1,
  }) {
    final isTeam = seatCount > 2;
    final frame = switch (mode) {
      PartnerSeatMode.band => _band(seatCount, hasChosen, textScale),
      _ when isTeam => _team(seatCount, width, mode, textScale),
      _ => _pair(width, mode, hasChosen, textScale),
    };
    final captionTop = frame.recess.bottom + _captionGap;
    final captionHeight = (isTeam ? 38 : 39) * textScale;
    final footSlot = captionTop + captionHeight + (isTeam ? 10 : 13);
    final footTop = footSlot + (hasError ? errorHeight(textScale) : 0);
    final footHeight = footHeightFor(textScale);
    return PartnerSeatLayout._(
      mode: mode,
      recess: frame.recess,
      discSize: frame.disc,
      pad: frame.pad,
      step: frame.step,
      captionTop: captionTop,
      captionWidth: isTeam ? frame.step - 6 : math.min(150, frame.step - 6),
      errorTop: footSlot - 6,
      footTop: footTop,
      footHeight: footHeight,
      height: switch (mode) {
        PartnerSeatMode.band => bandHeight(textScale),
        PartnerSeatMode.done => captionTop + captionHeight + 19,
        _ when foot == PartnerSeatFoot.none => footSlot + 4,
        _ => footTop + footHeight + footInset,
      },
    );
  }

  static const double _drawnWidth = 358;
  static const double _captionGap = 8;
  static const double _minGap = 4;

  /// Folga do pé até a borda do estojo.
  static const double footInset = 14;
  static const double headTop = 14;

  static double bandHeight(double textScale) =>
      math.max(64, 28 + 36 * textScale);
  static double footHeightFor(double textScale) =>
      math.max(56, 20 + 36 * textScale);
  static double errorHeight(double textScale) => 8 + 32 * textScale;

  /// Onde o encaixe começa quando a categoria aparece em cima dele.
  static double _headed(double textScale) => 28 + 20 * textScale;

  final PartnerSeatMode mode;
  final Rect recess;
  final double discSize;
  final double pad;

  /// De um lugar ao outro, de centro a centro.
  final double step;
  final double captionTop;
  final double captionWidth;
  final double errorTop;
  final double footTop;
  final double footHeight;
  final double height;

  bool get isBand => mode == PartnerSeatMode.band;

  Offset seatCenter(int index) =>
      Offset(recess.left + pad + discSize / 2 + step * index, recess.center.dy);

  Rect seatRect(int index) => Rect.fromCenter(
    center: seatCenter(index),
    width: discSize,
    height: discSize,
  );

  static double _scale(double width) => (width / _drawnWidth).clamp(0.78, 1.2);

  static _Frame _band(int count, bool hasChosen, double textScale) {
    final isTeam = count > 2;
    final disc = isTeam ? 38.0 : 40.0;
    final pad = isTeam ? 5.0 : 4.0;
    // Do quinto lugar em diante eles se sobrepõem, para o botão caber.
    final step = isTeam ? (count > 4 ? 32.0 : 40.0) : (hasChosen ? 43.0 : 48.0);
    return _Frame(
      recess: Rect.fromLTWH(
        8,
        (bandHeight(textScale) - 48) / 2,
        pad * 2 + disc + step * (count - 1),
        48,
      ),
      disc: disc,
      pad: pad,
      step: step,
    );
  }

  static _Frame _pair(
    double width,
    PartnerSeatMode mode,
    bool hasChosen,
    double textScale,
  ) {
    final isSmall = mode == PartnerSeatMode.list;
    final scale = _scale(width);
    final disc = (isSmall ? 112 : 128) * scale;
    final pad = (isSmall ? 8 : 9) * scale;
    final gap = (hasChosen ? 12 : (isSmall ? 40 : 48)) * scale;
    final frame = pad * 2 + disc * 2 + gap;
    return _Frame(
      recess: Rect.fromLTWH(
        (width - frame) / 2,
        switch (mode) {
          PartnerSeatMode.list => 12,
          PartnerSeatMode.done => 20,
          _ => _headed(textScale),
        },
        frame,
        disc + pad * 2,
      ),
      disc: disc,
      pad: pad,
      step: disc + gap,
    );
  }

  static _Frame _team(
    int count,
    double width,
    PartnerSeatMode mode,
    double textScale,
  ) {
    final scale = _scale(width);
    final pad = 9 * scale;
    final room = 322 * scale - pad * 2;
    final widest = (count > 3 ? 72 : 84) * scale;
    final disc = math.min(widest, (room - _minGap * (count - 1)) / count);
    final step = math.min((room - disc) / (count - 1), disc + 20 * scale);
    final frame = pad * 2 + disc + step * (count - 1);
    return _Frame(
      recess: Rect.fromLTWH(
        (width - frame) / 2,
        mode == PartnerSeatMode.done ? 22 : _headed(textScale),
        frame,
        disc + pad * 2,
      ),
      disc: disc,
      pad: pad,
      step: step,
    );
  }
}

class _Frame {
  const _Frame({
    required this.recess,
    required this.disc,
    required this.pad,
    required this.step,
  });

  final Rect recess;
  final double disc;
  final double pad;
  final double step;
}

/// O que cabe acima da lista: em tela baixa saem primeiro os passos e depois o
/// título, para sobrar lista.
class PartnerSeatStage {
  const PartnerSeatStage._({
    required this.hasTitle,
    required this.hasSteps,
    required this.titleHeight,
  });

  factory PartnerSeatStage.of({
    required double available,
    required int seatCount,
    required double width,
    double textScale = 1,
  }) {
    final isTeam = seatCount > 2;
    final titleHeight = 36 * textScale + (isTeam ? 20 * textScale + 16 : 14);
    final full = PartnerSeatLayout.of(
      mode: PartnerSeatMode.stage,
      seatCount: seatCount,
      width: width,
      foot: PartnerSeatFoot.invite,
      textScale: textScale,
    ).height;
    final left = available - titleHeight - full - listGap;
    return PartnerSeatStage._(
      hasTitle: left >= _titleRoom * textScale,
      hasSteps: left >= _stepsRoom * textScale,
      titleHeight: titleHeight,
    );
  }

  /// Entre o estojo e a lista.
  static const double listGap = 10;
  static const double _titleRoom = 130;
  static const double _stepsRoom = 200;

  final bool hasTitle;
  final bool hasSteps;

  /// Do topo até o estojo, com o título.
  final double titleHeight;
}
