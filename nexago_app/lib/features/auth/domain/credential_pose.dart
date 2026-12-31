import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';

import 'credential_motion.dart';
import 'credential_progress.dart';
import 'post_login_step.dart';

part 'credential_pose_exit.dart';

/// Medidas do desenho aprovado, num quadro de 390 × 844 (o "palco").
abstract final class CredentialStage {
  static const double width = 390;
  static const double height = 844;
  static const Offset center = Offset(width / 2, height / 2);

  static const Rect card = Rect.fromLTWH(36, 208, 318, 428);
  static const double cardRadius = 28;

  /// Lado da marca na tela de abertura do sistema, de onde a peça nasce.
  static const double systemMarkSide = 96;
  static const double markSide = 30;
  static const Offset markInset = Offset(24, 22);

  static const double discSide = 114;
  static const Offset discInset = Offset(22, 74);

  static const double nameLeft = 24;
  static const double nameTop = 224;
  static const double namelessTop = 212;

  static const double punchTop = 92;
  static const double punchGap = 52;
  static const double punchRadius = 18;

  /// Da base da peça ao topo da linha de estado.
  static const double lineFromBottom = 76;

  /// Entre a peça levantada e o texto de demora ou falha.
  static const double textGap = 34;
}

/// Um picote desenhado: o estado e quanto da troca já passou.
typedef CredentialPunchPose = ({
  CredentialPunch punch,
  double outlineOpacity,
  double glow,
  double scale,
});

/// A peça num instante. Função pura do que aconteceu ([CredentialProgress]) e
/// do relógio, em coordenadas do palco ([CredentialStage]).
@immutable
class CredentialPose {
  const CredentialPose._({
    required this.card,
    required this.cardRadius,
    required this.cardOpacity,
    required this.surface,
    required this.content,
    required this.edge,
    required this.tilt,
    required this.push,
    required this.mark,
    required this.markOpacity,
    required this.slotOpacity,
    required this.punches,
    required this.lineOpacity,
    required this.lineRise,
    required this.name,
    required this.disc,
    required this.slowText,
    required this.failure,
    required this.exit,
  });

  factory CredentialPose.at(
    CredentialProgress progress,
    double now, {
    bool still = false,
    bool hasName = true,
    double nameSize = 52,
    double systemMarkSide = CredentialStage.systemMarkSide,
    Offset lift = const Offset(0, -58),
    CredentialHomeTarget? home,
    CredentialWelcomeTarget? welcome,
  }) {
    // Na falha tudo para onde estava.
    final t = math.min(now, progress.failedAt ?? double.infinity);
    final opened = progress.openedAt;
    double spring(double? from, double duration) =>
        credentialSpring(t, from, duration, still: still);
    double ramp(double? from, double duration) =>
        credentialRamp(t, from, duration, still: still);

    final exit = CredentialExitPose._at(
      now,
      progress.leavesAt,
      still: still,
      toHome: home != null,
      welcome: welcome,
    );
    final e = exit.travel;

    // Parado não há escalonamento: tudo entra junto.
    double opening(double after) => still ? opened : opened + after;

    // Abertura: a marca vira a peça.
    final open = spring(opened, 340);
    final content = ramp(opening(130), 130);

    // Demora e falha dividem o mesmo lugar: a peça sobe.
    final slow = spring(progress.slowAt, 360);
    final failed = credentialSpring(now, progress.failedAt, 360, still: still);
    final resuming =
        progress.resumedAt == null ? 0.0 : 1 - spring(progress.resumedAt, 340);
    final raised = math.max(slow, math.max(failed, resuming));
    final shift = lift * raised * (home == null && welcome == null ? 1 : 1 - e);

    const rest = CredentialStage.card;
    final systemMark = Rect.fromCenter(
      center: CredentialStage.center,
      width: systemMarkSide,
      height: systemMarkSide,
    );
    final seated = Rect.lerp(systemMark, rest, open)!.shift(shift);
    final radius = credentialLerp(6, CredentialStage.cardRadius, open);

    final mark = Rect.lerp(
      systemMark,
      (rest.topLeft + CredentialStage.markInset) &
          const Size.square(CredentialStage.markSide),
      open,
    )!
        .shift(shift);

    return CredentialPose._(
      card: home == null ? seated : Rect.lerp(seated, home.card, e)!,
      cardRadius: radius,
      cardOpacity: exit.card,
      surface: ramp(opening(20), 90),
      content: content * exit.details,
      edge: ramp(opening(60), 80) * exit.edge,
      tilt: welcome == null || still
          ? _tilt(progress, t, open: open * (1 - e), still: still)
          : welcome._tiltFrom(
              _tilt(progress, t, open: open, still: still),
              e,
            ),
      push: still ? 0 : _push(progress, t),
      mark: mark,
      markOpacity: exit.path,
      slotOpacity: content * exit.path,
      punches: [
        for (final step in PostLoginStep.values)
          _punch(progress, step, t, still: still),
      ],
      lineOpacity: _lineChange(progress, now, still: still) * exit.path,
      lineRise: (1 - _lineChange(progress, now, still: still)) * 6,
      name: CredentialNamePose._at(
        shift: shift,
        content: content,
        accountDone: spring(progress.accountDoneAt, 260),
        profileDone: spring(progress.profileDoneAt, 260),
        hasName: hasName,
        size: nameSize,
        exit: exit,
        home: home,
      ),
      disc: CredentialDiscPose._at(
        shift: shift,
        content: content,
        filled: spring(progress.profileDoneAt, 280),
        exit: exit,
        home: home,
      ),
      slowText: (
        opacity: credentialUnit(slow * (1 - failed) * exit.details),
        rise: (1 - slow) * 16,
      ),
      failure: (
        opacity: progress.hasFailed
            ? credentialRamp(
                now,
                still ? progress.failedAt : progress.failedAt! + 60,
                180,
                still: still,
              )
            : credentialUnit(resuming * 1.4 - 0.4),
        rise: 1 - math.max(failed, resuming),
      ),
      exit: exit,
    );
  }

  final Rect card;
  final double cardRadius;
  final double cardOpacity;

  /// Quanto da cor da peça já entrou sobre o fundo da tela.
  final double surface;

  /// O que há dentro da peça: disco, nome, picotes e marca-d'água.
  final double content;

  /// A espessura da peça, com o miolo laranja.
  final double edge;

  /// Inclinação em graus nos três eixos. Cada passo feito endireita a peça.
  final ({double x, double y, double z}) tilt;

  /// Recuo do picote sendo cortado.
  final double push;

  final Rect mark;
  final double markOpacity;
  final double slotOpacity;
  final List<CredentialPunchPose> punches;
  final double lineOpacity;
  final double lineRise;
  final CredentialNamePose name;
  final CredentialDiscPose disc;
  final ({double opacity, double rise}) slowText;

  /// [rise] vai de 1 (fora do lugar) a 0.
  final ({double opacity, double rise}) failure;
  final CredentialExitPose exit;

  bool get isFlat => tilt == (x: 0.0, y: 0.0, z: 0.0) && push == 0;

  /// Depois da falha, quando já não há nada se mexendo.
  static const double failureSettlesMs = 700;

  /// Período do único laço da espera, a respiração do picote em curso.
  static const double _breathMs = 1600;

  /// Inclinação com 0, 1, 2 e 3 passos feitos.
  static const List<({double x, double y, double z})> _tilts = [
    (x: 7, y: -17, z: -2.6),
    (x: 5.5, y: -13, z: -2),
    (x: 3, y: -7, z: -1),
    (x: 0, y: 0, z: 0),
  ];

  static ({double x, double y, double z}) _tilt(
    CredentialProgress progress,
    double t, {
    required double open,
    required bool still,
  }) {
    if (still || open == 0) return (x: 0, y: 0, z: 0);
    var tilt = _tilts.first;
    for (final step in PostLoginStep.values) {
      final next = _tilts[step.index + 1];
      final k = credentialSpring(t, progress.doneAt(step), 300);
      tilt = (
        x: credentialLerp(tilt.x, next.x, k),
        y: credentialLerp(tilt.y, next.y, k),
        z: credentialLerp(tilt.z, next.z, k),
      );
    }
    return (x: tilt.x * open, y: tilt.y * open, z: tilt.z * open);
  }

  static double _push(CredentialProgress progress, double t) {
    var push = 0.0;
    for (final step in PostLoginStep.values) {
      final x = credentialRamp(t, progress.doneAt(step), 150);
      if (x > 0 && x < 1) push += math.sin(math.pi * x);
    }
    return push * 18;
  }

  static CredentialPunchPose _punch(
    CredentialProgress progress,
    PostLoginStep step,
    double t, {
    required bool still,
  }) {
    final punch = progress.punchOf(step);
    final cut = credentialSpring(t, progress.doneAt(step), 240, still: still);
    final breath =
        still ? 0.6 : 0.5 + 0.5 * math.sin(t / _breathMs * 2 * math.pi);
    return (
      punch: punch,
      outlineOpacity: credentialUnit(1 - cut * 2),
      glow: punch == CredentialPunch.active ? 0.1 + 0.32 * breath : 0,
      scale: credentialLerp(0.5, 1, cut),
    );
  }

  /// A linha entra de novo a cada texto novo.
  static double _lineChange(
    CredentialProgress progress,
    double now, {
    required bool still,
  }) {
    final failedAt = progress.failedAt;
    if (failedAt != null) {
      return credentialRamp(now, failedAt, 140, still: still);
    }
    var since = still ? progress.openedAt : progress.openedAt + 130;
    for (final step in PostLoginStep.values) {
      since = math.max(since, progress.doneAt(step) ?? since);
    }
    since = math.max(since, progress.resumedAt ?? since);
    return credentialRamp(now, since, 140, still: still);
  }
}
