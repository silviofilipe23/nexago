import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import 'makeup_look.dart';

/// O aviso da fila dentro do cartão aberto.
typedef MakeupPanelText = ({String title, String body});

/// As alturas da pilha para a tela, a fonte e a quantidade de turmas: aperta
/// o que dá e, quando nem assim cabe, a pilha rola.
@immutable
class MakeupMetrics {
  const MakeupMetrics._({
    required this.compact,
    required this.open,
    required this.hour,
    required this.scrolls,
  });

  /// [height] é o que sobra para a pilha; [width], a largura do cartão.
  factory MakeupMetrics.fit(
    BuildContext context, {
    required double height,
    required double width,
    required int count,
    required MakeupPanelText? panel,
  }) {
    final text = MakeupTextMetrics.of(context);
    final body = text._bodyWithoutHour(panel, width);
    for (final (isDense, hour) in _fits) {
      final compact = text.compact(isDense: isDense);
      final room = height - compact * (count - 1);
      final needs = body + hour * MakeupLook.hourLine;
      if (room >= needs) {
        return MakeupMetrics._(
          compact: compact,
          open: math.min(room, math.max(needs, _maxOpen)),
          hour: hour,
          scrolls: false,
        );
      }
    }
    return MakeupMetrics._(
      compact: text.compact(isDense: true),
      open: body + _scrollHour * MakeupLook.hourLine,
      hour: _scrollHour,
      scrolls: true,
    );
  }

  /// A parte de um cartão fechado que aparece.
  final double compact;

  /// A parte do cartão aberto que aparece.
  final double open;

  /// O corpo da hora no cartão aberto.
  final double hour;

  /// Não coube: a tela rola, e abrir é só no toque.
  final bool scrolls;

  /// Do mais folgado ao mais apertado.
  static const _fits = [
    (false, 82.0),
    (true, 82.0),
    (true, 64.0),
    (true, 56.0),
  ];
  static const double _maxOpen = 380;
  static const double _scrollHour = 64;

  @override
  bool operator ==(Object other) =>
      other is MakeupMetrics &&
      other.compact == compact &&
      other.open == open &&
      other.hour == hour &&
      other.scrolls == scrolls;

  @override
  int get hashCode => Object.hash(compact, open, hour, scrolls);
}

/// Alturas que dependem da fonte do sistema.
@immutable
class MakeupTextMetrics {
  const MakeupTextMetrics._(this._scaler, this.isLarge);

  factory MakeupTextMetrics.of(BuildContext context) => MakeupTextMetrics._(
    MediaQuery.textScalerOf(context),
    ClassTicketLook.isLargeText(context),
  );

  final TextScaler _scaler;

  /// Fonte grande: o que está lado a lado vai um embaixo do outro.
  final bool isLarge;

  /// Com a fonte grande, o nome da turma ganha outra linha.
  int get nameLines => isLarge ? 2 : 1;

  static const double bodyPad = 16;
  static const double discSize = 36;
  static const double peopleGap = 10;
  static const double nameGap = 8;
  static const double panelPad = 10;
  static const double panelSide = 12;
  static const double panelGap = 2;

  static const double _roomyGap = 17;
  static const double _panelGapBetween = 6;

  /// Folga do arredondamento das linhas.
  static const double _slack = 3;

  static final titleStyle = ClassTicketText.sora(14, spacing: 0, line: 18);
  static final panelStyle = ClassTicketText.sora(
    12,
    weight: FontWeight.w500,
    line: 16,
  );

  /// A altura na tela de uma linha de [line] em corpo [px].
  double line(double px, double line) =>
      _scaler.scale(ClassTicketText.size(px)) * line / px;

  double compact({required bool isDense}) {
    final pad = isDense ? 15.0 : 21.0;
    final small = line(12, 16);
    return isLarge
        ? line(28, 30) + line(14, 20) + small * 2 + 9 + pad
        : line(28, 30) + 3 + small + pad;
  }

  double get people {
    final pair = line(14, 18) + line(12, 16);
    final teacher = math.max(discSize, pair);
    return isLarge ? teacher + peopleGap + pair : teacher;
  }

  double get dates => line(11, 14) + line(27, 34) + line(12, 16) + 24;

  /// A largura mínima de uma data sem apertar "29 dez" nem "2 vagas".
  double get dateWidth => math.max(74, line(12, 74));

  double panel(MakeupPanelText text, double width) {
    final room =
        width - (MakeupLook.inset + panelSide) * 2 - discSize - panelSide;
    return panelPad * 2 +
        math.max(
          discSize,
          _measure(text.title, titleStyle, room) +
              panelGap +
              _measure(text.body, panelStyle, room),
        );
  }

  double _measure(String text, TextStyle style, double width) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: _scaler,
    )..layout(maxWidth: math.max(0, width));
    final height = painter.height;
    painter.dispose();
    return height;
  }

  double _bodyWithoutHour(MakeupPanelText? text, double width) =>
      bodyPad * 2 +
      line(19, 24) +
      2 +
      line(18, 24) * nameLines +
      nameGap +
      people +
      dates +
      _slack +
      (text == null
          ? _roomyGap * 2
          : _panelGapBetween * 3 + panel(text, width));

  /// A parte do vale que fica acima da pilha.
  double voucher({required bool hasTabs}) {
    final rail = line(12, 22);
    if (hasTabs) return tab + 8 + rail + 8;
    return 10 + line(15, 20) * (isLarge ? 2 : 1) + 5 + rail + 7;
  }

  double get tab => line(14, 18) + line(12, 16) + 12;
}
