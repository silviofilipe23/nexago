part of 'credential_pose.dart';

/// Onde cada parte pousa na Início, em coordenadas do palco.
@immutable
class CredentialHomeTarget {
  const CredentialHomeTarget({
    required this.avatarRing,
    required this.name,
    required this.nameSize,
    required this.card,
  });

  /// O avatar do cabeçalho com o anel em volta.
  final Rect avatarRing;

  /// Meio da borda esquerda do nome, depois do "Oi, ".
  final Offset name;

  /// Tamanho da letra da saudação.
  final double nameSize;

  /// O cartão da frente da Início.
  final Rect card;
}

/// Onde a credencial das boas-vindas espera, em coordenadas do palco: a da
/// abertura vai até lá e uma vira a outra.
@immutable
class CredentialWelcomeTarget {
  const CredentialWelcomeTarget({required this.card, required this.tilt});

  final Rect card;
  final ({double x, double y, double z}) tilt;

  double get _scale => card.width / CredentialStage.card.width;

  /// Deslocamento que, depois da escala em volta do meio do palco, encosta o
  /// topo de uma no topo da outra.
  Offset get _shift {
    const center = CredentialStage.center;
    return Offset(
      card.center.dx - center.dx,
      card.top - center.dy - (CredentialStage.card.top - center.dy) * _scale,
    );
  }

  ({double x, double y, double z}) _tiltFrom(
    ({double x, double y, double z}) from,
    double k,
  ) =>
      (
        x: credentialLerp(from.x, tilt.x, k),
        y: credentialLerp(from.y, tilt.y, k),
        z: credentialLerp(from.z, tilt.z, k),
      );
}

/// A saída da peça para o destino.
@immutable
class CredentialExitPose {
  const CredentialExitPose._({
    required this.travel,
    required this.backdrop,
    required this.card,
    required this.details,
    required this.path,
    required this.edge,
    required this.cover,
    required this.landing,
    required this.scale,
    this.shift = Offset.zero,
  });

  factory CredentialExitPose._at(
    double now,
    double? leavesAt, {
    required bool still,
    required bool toHome,
    CredentialWelcomeTarget? welcome,
  }) {
    if (leavesAt == null || now < leavesAt) return _resting;
    // Com "reduzir movimento" sobra só um fade curto.
    if (still) return _fade(1 - credentialRamp(now, leavesAt, _stillMs));
    if (welcome != null) {
      final travel =
          math.min(1.0, credentialSpring(now, leavesAt, _meetMs));
      return _fade(
        1 - credentialRamp(now, leavesAt + _meetFadeAfterMs, _meetFadeMs),
        travel: travel,
        scale: credentialLerp(1, welcome._scale, travel),
        shift: welcome._shift * travel,
        // Vazia antes da troca: cruzar as duas cheias mostraria dois nomes.
        inside: 1 - credentialRamp(now, leavesAt + 40, _meetFadeAfterMs - 40),
      );
    }
    if (!toHome) {
      return _fade(
        1 - credentialRamp(now, leavesAt, _fadeMs),
        travel: credentialSpring(now, leavesAt, _fadeMs),
      );
    }
    final quick = credentialRamp(now, leavesAt, 200);
    return CredentialExitPose._(
      // Sem passar do ponto: o avatar de verdade está parado lá.
      travel: math.min(1, credentialSpring(now, leavesAt, _travelMs)),
      backdrop: 1 - credentialRamp(now, leavesAt + 60, 200),
      card: 1 - credentialRamp(now, leavesAt + 100, 180),
      details: credentialUnit(1 - quick * 1.25),
      path: credentialUnit(1 - quick * 3),
      edge: 1 - quick,
      // Primeiro o de verdade aparece por baixo, depois o da peça sai: cruzar
      // os dois escureceria o avatar no meio.
      cover: 1 - credentialRamp(now, leavesAt + _landsAfterMs, _swapMs),
      landing:
          1 - credentialRamp(now, leavesAt + _landsAfterMs + _swapMs, _swapMs),
      scale: 1,
    );
  }

  static CredentialExitPose _fade(
    double opacity, {
    double travel = 0,
    double? scale,
    Offset shift = Offset.zero,
    double? inside,
  }) =>
      CredentialExitPose._(
        travel: travel,
        backdrop: opacity,
        card: opacity,
        details: inside ?? opacity,
        path: inside ?? opacity,
        edge: opacity,
        cover: opacity,
        landing: opacity,
        scale: scale ?? credentialLerp(1, _fadeScale, travel),
        shift: shift,
      );

  static const double _travelMs = 400;

  /// A mola chega ao alvo antes do fim: daqui em diante o disco já pousou.
  static const double _landsAfterMs = 280;
  static const double _swapMs = 60;
  static const double _fadeMs = 280;
  static const double _stillMs = 160;
  static const double _fadeScale = 0.94;

  /// Até a credencial das boas-vindas: primeiro chega, depois vira a outra.
  static const double _meetMs = 380;
  static const double _meetFadeAfterMs = 200;
  static const double _meetFadeMs = 160;

  static const CredentialExitPose _resting = CredentialExitPose._(
    travel: 0,
    backdrop: 1,
    card: 1,
    details: 1,
    path: 1,
    edge: 1,
    cover: 1,
    landing: 1,
    scale: 1,
  );

  /// Quanto a saída inteira leva (ms).
  static double totalMs({
    required bool still,
    required bool toHome,
    bool toWelcome = false,
  }) {
    if (still) return _stillMs;
    if (toWelcome) return _meetFadeAfterMs + _meetFadeMs;
    return toHome ? _landsAfterMs + 2 * _swapMs : _fadeMs;
  }

  /// Do lugar na peça (0) ao lugar no destino (1).
  final double travel;

  /// O fundo da tela, que esconde o destino até a peça sair.
  final double backdrop;
  final double card;

  /// O que está dentro da peça e não vai a lugar nenhum.
  final double details;

  /// O que cruza o caminho do disco sai antes.
  final double path;
  final double edge;

  /// O que esconde o cabeçalho de verdade enquanto o disco não chega.
  final double cover;

  /// Disco e nome já pousados cedem o lugar aos de verdade.
  final double landing;

  /// Da peça inteira, em volta do meio do palco.
  final double scale;
  final Offset shift;
}

/// O nome: na Início vira a saudação.
@immutable
class CredentialNamePose {
  const CredentialNamePose._({
    required this.origin,
    required this.scale,
    required this.opacity,
    required this.greeting,
    required this.lastName,
    required this.lastNameDim,
  });

  factory CredentialNamePose._at({
    required Offset shift,
    required double content,
    required double accountDone,
    required double profileDone,
    required bool hasName,
    required double size,
    required CredentialExitPose exit,
    required CredentialHomeTarget? home,
  }) {
    final rest = CredentialStage.card.topLeft +
        Offset(
          CredentialStage.nameLeft,
          hasName ? CredentialStage.nameTop : CredentialStage.namelessTop,
        ) +
        shift;
    final shown = credentialUnit(
      content * (hasName ? credentialLerp(0.6, 1, accountDone) : 1),
    );
    if (home == null || !hasName) {
      return CredentialNamePose._(
        origin: rest,
        scale: 1,
        opacity: shown * exit.path,
        greeting: 0,
        lastName: 1,
        lastNameDim: hasName ? profileDone : 0,
      );
    }
    final e = exit.travel;
    final scale = home.nameSize / size;
    // De lado primeiro: abre caminho para o disco.
    final across = (e * 1.5).clamp(0, math.max(1, e)).toDouble();
    final up = e * credentialLerp(1, math.min(e, 1), 0.55);
    return CredentialNamePose._(
      origin: Offset(
        credentialLerp(rest.dx, home.name.dx, across),
        credentialLerp(
          rest.dy,
          home.name.dy - size * lineHeight * scale / 2,
          up,
        ),
      ),
      scale: credentialLerp(1, scale, e),
      opacity: shown * exit.landing,
      greeting: credentialUnit(e * 2.6 - 1.1),
      lastName: exit.path,
      lastNameDim: profileDone,
    );
  }

  static const double lineHeight = 1.02;

  final Offset origin;
  final double scale;
  final double opacity;

  /// O "Oi, " que entra antes do nome.
  final double greeting;
  final double lastName;

  /// O sobrenome recua quando o apelido assume a primeira linha.
  final double lastNameDim;
}

/// O disco: vulto, depois foto ou iniciais, e na Início o avatar.
@immutable
class CredentialDiscPose {
  const CredentialDiscPose._({
    required this.origin,
    required this.scale,
    required this.opacity,
    required this.filled,
    required this.ringWidth,
    required this.avatar,
  });

  factory CredentialDiscPose._at({
    required Offset shift,
    required double content,
    required double filled,
    required CredentialExitPose exit,
    required CredentialHomeTarget? home,
  }) {
    final rest =
        CredentialStage.card.topLeft + CredentialStage.discInset + shift;
    final e = home == null ? 0.0 : exit.travel;
    return CredentialDiscPose._(
      origin:
          home == null ? rest : Offset.lerp(rest, home.avatarRing.topLeft, e)!,
      scale: home == null
          ? 1
          : credentialLerp(
              1,
              home.avatarRing.width / CredentialStage.discSide,
              e,
            ),
      opacity: content * (home == null ? exit.details : exit.landing),
      filled: filled,
      ringWidth: credentialLerp(1.1, 2.75, e),
      avatar: credentialUnit((e - 0.35) / 0.5),
    );
  }

  final Offset origin;
  final double scale;
  final double opacity;

  /// Do vulto (0) à pessoa (1).
  final double filled;

  /// Num anel de 44 de lado.
  final double ringWidth;

  /// Quanto o disco já é o avatar do cabeçalho.
  final double avatar;
}
