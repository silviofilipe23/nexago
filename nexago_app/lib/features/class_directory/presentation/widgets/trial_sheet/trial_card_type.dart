import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../palco/palco_look.dart';
import 'trial_sheet_look.dart';

/// Medidas e letras dos cartões de aula numa escala de texto. A altura é
/// contada antes de montar: a área dos cartões é a mesma em todos os dias.
class TrialCardType {
  TrialCardType(TextScaler scaler)
      : body = scaler.clamp(maxScaleFactor: _maxBody),
        name = scaler.clamp(maxScaleFactor: _maxName),
        big = scaler.clamp(maxScaleFactor: PalcoLook.maxFixedTextScale),
        stacked = scaler.scale(_nameSize) / _nameSize > _roomy;

  factory TrialCardType.of(BuildContext context) =>
      TrialCardType(MediaQuery.textScalerOf(context));

  /// Texto corrido (dia, professor, vagas).
  final TextScaler body;
  final TextScaler name;

  /// O horário, já grande no desenho.
  final TextScaler big;

  /// Fonte grande: as vagas descem para uma linha e o nome ganha duas.
  final bool stacked;

  static const double _maxBody = 2;
  static const double _maxName = 1.7;
  static const double _roomy = 1.35;
  static const double _nameSize = 18;

  static double _line(TextScaler scaler, double size, double line) =>
      scaler.scale(size) * line / size;

  /// Fora do tamanho do desenho cada linha pode arredondar para cima.
  double get _slack => body.scale(1) > 1 ? 4 : 0;

  int get nameLines => stacked ? 2 : 1;

  double get _tag => _line(body, 10.5, 20);
  double get _day => _line(body, 14, 20);
  double get _spots => stacked ? spotsGap + _line(body, 14, 20) : 0;
  double get _person => math.max(
        personDisc,
        _line(body, 14, 20) + _line(body, 12.5, 18),
      );

  static const double personDisc = 40;
  static const double compactDisc = 28;
  static const double compactHour = 30;
  static const double spotsGap = 8;

  /// Cartão de um dia com uma aula só: 250 no desenho.
  double get full => _tall(TrialTallMetrics.full, 250);

  /// O mesmo, encurtado para dividir a área com a faixa de erro: 176.
  double get medium => _tall(TrialTallMetrics.medium, 176);

  double _tall(TrialTallMetrics m, double least) {
    final sum = m.top +
        _tag +
        m.tagGap +
        _day +
        _line(big, m.hour, m.hour) +
        m.nameGap +
        nameLines * _line(name, _nameSize, 24) +
        m.least +
        (m.divided ? 1 + m.personGap : 0) +
        _person +
        _spots +
        m.bottom;
    return math.max(least, sum.ceilToDouble() + _slack);
  }

  /// Cartão de um dia com duas aulas: 120. Com três ou mais ([dense]) aperta,
  /// para o seguinte aparecer no pé da área.
  double compact({bool dense = false}) {
    final m = TrialCompactMetrics.of(dense: dense);
    final who = math.max(compactDisc, _line(body, 12.5, 18) * nameLines);
    final sum = m.top +
        (stacked ? _tag + 2 : 0) +
        _line(big, compactHour, m.hourLine) +
        nameLines * _line(name, 15.5, 22) +
        m.whoGap +
        who +
        _spots +
        m.bottom;
    return sum.ceilToDouble() + _slack;
  }

  /// Altura reservada para os cartões, qualquer que seja o dia.
  double get stage => math.max(full, 2 * compact() + TrialSheetLook.cardGap);

  /// A marcada ocupa a área toda. Com fonte grande a folha já rola, e reservar
  /// o lugar de dois cartões só abriria um vão.
  double get booked => stacked ? full - _spots : stage;

  static TextStyle tag(Color color) =>
      SumulaType.mono(10.5, line: 20, spacing: 0.5, color: color);
  static TextStyle day(Color color) => SumulaType.sora(
        14,
        line: 20,
        weight: FontWeight.w600,
        spacing: -0.2,
        color: color,
      );
  static TextStyle hour(double size, Color color) => SumulaType.sora(
        size,
        line: size,
        weight: FontWeight.w800,
        spacing: -0.045 * size,
        color: color,
      );
  static TextStyle end(double size, Color color) =>
      SumulaType.sora(size, line: size + 5, spacing: -0.2, color: color);
  static TextStyle title(Color color) => SumulaType.sora(
        _nameSize,
        line: 24,
        weight: FontWeight.w700,
        spacing: -0.5,
        color: color,
      );
  static TextStyle compactTitle(Color color) => SumulaType.sora(
        15.5,
        line: 22,
        weight: FontWeight.w700,
        spacing: -0.4,
        color: color,
      );
  static TextStyle person(Color color) => day(color);
  static TextStyle place(Color color) =>
      SumulaType.sora(12.5, line: 18, spacing: -0.1, color: color);
  static TextStyle spots(Color color, {double size = 14}) => SumulaType.sora(
        size,
        line: 20,
        weight: FontWeight.w700,
        spacing: -0.3,
        color: color,
      );
}

/// Respiros do cartão alto, no tamanho cheio e no encurtado.
enum TrialTallMetrics {
  full(
    top: 18,
    tagGap: 12,
    hour: 54,
    nameGap: 6,
    least: 14,
    divided: true,
    personGap: 14,
    bottom: 18,
    sideTop: 16,
  ),
  medium(
    top: 12,
    tagGap: 0,
    hour: 36,
    nameGap: 2,
    least: 10,
    divided: false,
    personGap: 0,
    bottom: 12,
    sideTop: 12,
  );

  const TrialTallMetrics({
    required this.top,
    required this.tagGap,
    required this.hour,
    required this.nameGap,
    required this.least,
    required this.divided,
    required this.personGap,
    required this.bottom,
    required this.sideTop,
  });

  final double top;
  final double tagGap;

  /// Corpo do horário.
  final double hour;
  final double nameGap;

  /// O menor vão entre o nome da turma e o professor.
  final double least;

  /// Fio entre a aula e o professor.
  final bool divided;
  final double personGap;
  final double bottom;

  /// Da linha do dia ao número de vagas.
  final double sideTop;
}

/// Respiros do cartão curto.
enum TrialCompactMetrics {
  regular(
      top: 13, hourLine: 40, whoGap: 8, bottom: 9, sideTop: 3, sideBottom: 5),
  dense(top: 9, hourLine: 34, whoGap: 4, bottom: 8, sideTop: 3, sideBottom: 2);

  const TrialCompactMetrics({
    required this.top,
    required this.hourLine,
    required this.whoGap,
    required this.bottom,
    required this.sideTop,
    required this.sideBottom,
  });

  static TrialCompactMetrics of({required bool dense}) =>
      dense ? TrialCompactMetrics.dense : regular;

  final double top;

  /// Altura da linha do horário, no corpo [TrialCardType.compactHour].
  final double hourLine;
  final double whoGap;
  final double bottom;

  /// Do alto à etiqueta, e das vagas ao pé.
  final double sideTop;
  final double sideBottom;
}
