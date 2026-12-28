/// Regras puras do palco "Pulso" de "Avaliar a arena": do dedo na trilha para a
/// nota, o humor de cada nota, a fase do palco e as medidas que cabem na tela.
library;

import 'dart:math' as math;

const int arenaPulsoStars = 5;

// ── Trilha ────────────────────────────────────────────────────────────────

/// Centro da estrela [star] (1 a 5) numa trilha de [width]. [inset] é a folga de
/// cada lado que junta as estrelas no fim da avaliação.
double arenaPulsoStarCenter(int star, double width, {double inset = 0}) =>
    inset + (width - inset * 2) / arenaPulsoStars * (star - 0.5);

/// Nota sob o dedo em [dx]; fora da trilha vale a ponta mais próxima.
int arenaPulsoRatingAt(double dx, double width) {
  if (width <= 0) return 1;
  return (dx / width * arenaPulsoStars).ceil().clamp(1, arenaPulsoStars);
}

/// Centro da lente: segue o dedo, presa entre a primeira e a última estrela.
double arenaPulsoLensX(double dx, double width) => dx
    .clamp(
      arenaPulsoStarCenter(1, width),
      arenaPulsoStarCenter(arenaPulsoStars, width),
    )
    .toDouble();

/// Alcance do crescimento em volta da lente.
const double _nearnessReach = 52;

/// Quanto a estrela em [center] sente a lente em [lensX]: 1 embaixo dela, quase 0
/// na vizinha.
double arenaPulsoNearness(double center, double lensX) =>
    math.exp(-math.pow((center - lensX) / _nearnessReach, 2).toDouble());

/// Nota seguinte ([delta] 1) ou anterior (-1) para o leitor de tela; `null`
/// quando não há para onde ir.
int? arenaPulsoStep(int? rating, int delta) {
  final next = (rating ?? 0) + delta;
  return next < 1 || next > arenaPulsoStars ? null : next;
}

// ── Humor ─────────────────────────────────────────────────────────────────

/// Tom do palco: vermelho em 1 e 2, âmbar em 3, verde em 4 e 5.
enum ArenaPulsoMood { none, bad, regular, good }

ArenaPulsoMood arenaPulsoMoodOf(int? rating) => switch (rating) {
      1 || 2 => ArenaPulsoMood.bad,
      3 => ArenaPulsoMood.regular,
      4 || 5 => ArenaPulsoMood.good,
      _ => ArenaPulsoMood.none,
    };

const _beamStrength = [0.42, 0.5, 0.6, 0.62, 0.72];

/// Força de cada refletor: um aceso por estrela, mais forte na nota maior.
List<double> arenaPulsoBeams(int? rating) => [
      for (var star = 1; star <= arenaPulsoStars; star++)
        rating != null && star <= rating ? _beamStrength[rating - 1] : 0.0,
    ];

// ── Fases ─────────────────────────────────────────────────────────────────

/// O que o palco mostra.
enum ArenaPulsoStage {
  /// Sem nota: a pergunta.
  ask,

  /// Primeiro toque com o dedo ainda na trilha: só a palavra do humor.
  preview,

  /// Nota firme: opções, horário e comentário.
  rate,

  /// Comentário aberto.
  write,

  /// Avaliação enviada.
  sent,
}

/// [rating] é a nota sob o dedo; [settled], a última em que ele soltou.
ArenaPulsoStage arenaPulsoStageFor({
  required int? rating,
  required int? settled,
  required bool writing,
  required bool sent,
}) {
  if (sent) return ArenaPulsoStage.sent;
  if (rating == null) return ArenaPulsoStage.ask;
  if (settled == null) return ArenaPulsoStage.preview;
  return writing ? ArenaPulsoStage.write : ArenaPulsoStage.rate;
}

// ── Convite da abertura ───────────────────────────────────────────────────

const double _inviteCycle = 4800;
const double _inviteDelay = 900;
const double _pulseStart = 14;
const double _pulseStep = 696;
const double _pulsePeak = 0.12;
const double _pulseEnd = 0.34;

/// O convite passa três vezes e descansa: movimento sem fim cansa e gasta bateria.
const int _inviteRounds = 3;

final Duration arenaPulsoInviteLength = Duration(
  milliseconds: (_inviteDelay + _inviteCycle * _inviteRounds).round(),
);

/// Pulso (0 a 1) da estrela [star] e do refletor dela, [elapsed] ms depois de abrir.
double arenaPulsoInvitePulse(double elapsed, int star) {
  final local = elapsed - (_pulseStart + _pulseStep * star);
  if (local < 0 || local >= _inviteCycle * _inviteRounds) return 0;
  final t = local % _inviteCycle / _inviteCycle;
  if (t >= _pulseEnd) return 0;
  return t <= _pulsePeak
      ? t / _pulsePeak
      : 1 - (t - _pulsePeak) / (_pulseEnd - _pulsePeak);
}

/// Lente do convite: [travel] vai de 0 (primeira estrela) a 1 (última).
({double opacity, double travel}) arenaPulsoInviteLens(double elapsed) {
  const start = 0.08, shown = 0.16, fading = 0.56, end = 0.66;
  final local = elapsed - _inviteDelay;
  if (local < 0 || local >= _inviteCycle * _inviteRounds) {
    return (opacity: 0, travel: 0);
  }
  final t = local % _inviteCycle / _inviteCycle;
  if (t <= start || t >= end) return (opacity: 0, travel: 0);
  final opacity = t < shown
      ? (t - start) / (shown - start)
      : t > fading
          ? (end - t) / (end - fading)
          : 1.0;
  return (opacity: opacity, travel: (t - start) / (end - start));
}

// ── Medidas ───────────────────────────────────────────────────────────────

/// Medidas do palco para a tela em que ele está. Os números são os do desenho
/// (390×844); o que não cabe encolhe a palavra do humor primeiro.
class ArenaPulsoMetrics {
  const ArenaPulsoMetrics({
    required this.width,
    required this.height,
    required this.safeTop,
    required this.safeBottom,
    required this.keyboard,
    required this.textScale,
  });

  final double width;
  final double height;
  final double safeTop;
  final double safeBottom;

  /// Altura do teclado (`viewInsets.bottom`).
  final double keyboard;

  /// Escala de fonte do sistema.
  final double textScale;

  /// Largura máxima da coluna em tablet.
  static const double maxColumn = 520;
  static const double margin = 16;
  static const double headerHeight = 48;
  static const double trackAskHeight = 88;
  static const double trackHeight = 68;
  static const double dockHeight = 56;
  static const double noticeHeight = 24;
  static const double noticeGap = 12;
  static const double moodSizeMax = 68;
  static const double moodSizeMin = 36;

  /// Altura de linha da palavra do humor, em relação ao tamanho.
  static const double moodLine = 76 / 68;

  static const double _designHeight = 844;
  static const double _photoAsk = 640;
  static const double _photoRate = 0.8;
  static const double _photoWrite = 0.86;
  static const double _minEdge = 16;
  static const double _keyboardGap = 12;

  /// Textos e controles do miolo com nota (frase, título, opções, horário e
  /// comentário), que crescem com a fonte, e o que não cresce (trilha e vãos).
  static const double _growing = 22 + 22 + 88 + 48 + 52;
  static const double _fixed = trackHeight + 84;
  static const double _stackedOnTimeExtra = 30;

  static const double _narrowColumn = 340;
  static const double _stackScale = 1.15;

  double get columnWidth => math.min(width, maxColumn);
  double get columnLeft => (width - columnWidth) / 2;
  double get trackWidth => columnWidth - margin * 2;
  double get headerTop => math.max(safeTop, _minEdge);
  double get dockBottom => keyboard > 0
      ? keyboard + _keyboardGap
      : math.max(safeBottom, _minEdge);

  /// Sem largura para a pergunta e o Sim/Atrasou lado a lado.
  bool get stacksOnTime =>
      columnWidth < _narrowColumn || textScale > _stackScale;

  /// Entre a cápsula do topo e o aviso público.
  double get middleHeight =>
      height -
      headerTop -
      headerHeight -
      noticeHeight -
      noticeGap -
      dockHeight -
      math.max(safeBottom, _minEdge);

  double get moodSize {
    final needed = _fixed +
        _growing * math.max(1, textScale) +
        (stacksOnTime ? _stackedOnTimeExtra * textScale : 0);
    return ((middleHeight - needed) / moodLine)
        .clamp(moodSizeMin, moodSizeMax)
        .toDouble();
  }

  double photoHeight(ArenaPulsoStage stage) {
    final open = height * _photoAsk / _designHeight;
    return switch (stage) {
      ArenaPulsoStage.rate => open * _photoRate,
      ArenaPulsoStage.write => open * _photoWrite,
      _ => open,
    };
  }

  /// A foto sobe um pouco quando o palco encolhe.
  double photoTop(ArenaPulsoStage stage) => switch (stage) {
        ArenaPulsoStage.rate => -12,
        ArenaPulsoStage.write => -60,
        _ => 0,
      };

  @override
  bool operator ==(Object other) =>
      other is ArenaPulsoMetrics &&
      other.width == width &&
      other.height == height &&
      other.safeTop == safeTop &&
      other.safeBottom == safeBottom &&
      other.keyboard == keyboard &&
      other.textScale == textScale;

  @override
  int get hashCode =>
      Object.hash(width, height, safeTop, safeBottom, keyboard, textScale);
}
