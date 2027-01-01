import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_plastic.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_lanyard_painter.dart';
import '../../../domain/credential_identity.dart';
import '../../../domain/credential_motion.dart';
import '../../../domain/credential_pose.dart';
import '../../../domain/credential_progress.dart';
import '../../../domain/login_credential_layout.dart';
import '../../../domain/login_credential_motion.dart';
import '../../../domain/login_credential_shape.dart';
import '../auth_loading_credential/credential_arrival.dart';
import '../auth_loading_credential/credential_clock.dart';
import '../auth_loading_credential/credential_footer.dart';
import '../auth_loading_credential/credential_handoff.dart';
import '../auth_loading_credential/credential_layout.dart';
import '../auth_loading_credential/credential_name.dart';
import '../auth_loading_credential/credential_view.dart';
import 'login_credential_face.dart';
import 'login_credential_placement.dart';
import 'login_credential_written.dart';

/// Quanto esperar o router sair do login antes de devolver a tela. Ele ainda
/// pode buscar o token numa rede ruim, e a tela devolvida diz que não entrou.
const Duration kLoginArrivalPatience = Duration(seconds: 8);

/// O que a peça do login era no instante em que o login deu certo.
typedef LoginCredentialSnapshot = ({
  LoginCredentialLayout layout,
  LoginCredentialMotion motion,
  OnboardingCredentialTones tones,
  LoginCredentialMarks marks,
  double scroll,
  String email,
});

/// Solta a credencial do cordão e a leva, por cima da troca de tela, ao lugar da
/// que carrega: ela gira, e do outro lado já é a da pessoa.
///
/// É só desenho. O router troca de tela quando quiser; se ele não for para o
/// carregamento, [onAbandoned] devolve a peça ao login.
void startLoginCredentialArrival(
  OverlayState overlay, {
  required LoginCredentialSnapshot from,
  required String? accountName,
  required VoidCallback onAbandoned,
}) {
  CredentialArrival.inFlight.value = true;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _LoginCredentialArrival(
      from: from,
      identity: CredentialIdentity(accountName: accountName),
      onDone: ({required bool hasLanded}) {
        entry
          ..remove()
          ..dispose();
        CredentialArrival.inFlight.value = false;
        if (!hasLanded) onAbandoned();
      },
    ),
  );
  overlay.insert(entry);
}

class _LoginCredentialArrival extends StatefulWidget {
  const _LoginCredentialArrival({
    required this.from,
    required this.identity,
    required this.onDone,
  });

  final LoginCredentialSnapshot from;
  final CredentialIdentity identity;
  final void Function({required bool hasLanded}) onDone;

  @override
  State<_LoginCredentialArrival> createState() =>
      _LoginCredentialArrivalState();
}

class _LoginCredentialArrivalState extends State<_LoginCredentialArrival>
    with SingleTickerProviderStateMixin {
  late final CredentialClock _clock = CredentialClock(this);
  late final LoginCredentialFace _face = LoginCredentialFace(
    shape: widget.from.layout.shape,
    tones: widget.from.tones,
    marks: widget.from.marks,
  );

  static const double _flightMs = 560;

  @override
  void initState() {
    super.initState();
    credentialHandoffInFlight.addListener(_onHandoff);
    _clock
      ..addListener(_onTick)
      ..run();
  }

  @override
  void dispose() {
    credentialHandoffInFlight.removeListener(_onHandoff);
    // A árvore caiu com a peça no ar: quem espera por ela não pode ficar preso.
    if (CredentialArrival.inFlight.value) {
      scheduleMicrotask(() => CredentialArrival.inFlight.value = false);
    }
    _clock.dispose();
    _face.dispose();
    super.dispose();
  }

  void _onTick() {
    if (_clock.now < _flightMs) return;
    if (CredentialArrival.isAwaited) {
      _finish(hasLanded: true);
    } else if (_clock.now >= kLoginArrivalPatience.inMilliseconds) {
      _finish(hasLanded: false);
    }
  }

  /// O carregamento acabou antes de a peça pousar: a dele já está saindo.
  void _onHandoff() {
    if (credentialHandoffInFlight.value) _finish(hasLanded: true);
  }

  void _finish({required bool hasLanded}) {
    _clock.stop();
    credentialHandoffInFlight.removeListener(_onHandoff);
    widget.onDone(hasLanded: hasLanded);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final landing = CredentialLayout.of(
      size: size,
      padding: MediaQuery.paddingOf(context),
      textHeight: credentialFooterTextHeight(context, size.width),
    );
    final nameSize = credentialNameSizeOf(widget.identity);
    const progress =
        CredentialProgress(openedAt: CredentialArrival.openedLongAgo);
    final pose = CredentialPose.at(
      progress,
      0,
      hasName: widget.identity.hasName,
      nameSize: nameSize,
      lift: landing.lift,
    );
    final loading = CredentialView(
      pose: pose,
      progress: progress,
      identity: widget.identity,
      nameSize: nameSize,
      layout: landing,
    );
    final written = LoginCredentialWritten(
      shape: _face.shape,
      tones: _face.tones,
      marks: _face.marks,
      email: widget.from.email,
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: ListenableBuilder(
            listenable: _clock,
            builder: (_, _) => _flight(
              _Flight.at(
                credentialSpring(_clock.now, 0, _flightMs),
                from: widget.from,
                landing: landing,
                rest: pose.tilt,
              ),
              loading: loading,
              written: written,
            ),
          ),
        ),
      ),
    );
  }

  Widget _flight(
    _Flight flight, {
    required Widget loading,
    required Widget written,
  }) =>
      Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _FlightPainter(
              flight: flight,
              from: widget.from,
              face: _face,
            ),
          ),
          if (flight.isTurned)
            Transform(transform: flight.arriving, child: loading)
          else
            Positioned(
              left: 0,
              top: 0,
              width: LoginCredentialShape.width,
              height: _face.shape.height,
              child: Transform(transform: flight.leaving, child: written),
            ),
        ],
      );
}

/// A peça entre o login e o carregamento. As duas giram como uma só e trocam
/// quando estão de perfil, onde nenhuma se vê.
@immutable
class _Flight {
  const _Flight._({
    required this.progress,
    required this.tilt,
    required this.leaving,
    required this.arriving,
    required this.isTurned,
  });

  factory _Flight.at(
    double progress, {
    required LoginCredentialSnapshot from,
    required CredentialLayout landing,
    required ({double x, double y, double z}) rest,
  }) {
    final shape = from.layout.shape;
    final scale = from.layout.seatAt(from.motion.open).scale;
    final start = from.motion.tilt;
    final tilt = (
      x: credentialLerp(start.x, rest.x, progress),
      y: credentialLerp(start.y, rest.y, progress) - 180 * progress,
      z: credentialLerp(start.z + from.motion.swing, rest.z, progress),
    );
    final card = CredentialStage.card.size * landing.scale;
    final width = credentialLerp(
      LoginCredentialShape.width * scale,
      card.width,
      progress,
    );
    final height = credentialLerp(shape.height * scale, card.height, progress);
    final center = Offset.lerp(
          MatrixUtils.transformPoint(
            loginHangMatrix(from.layout, from.motion)
              ..multiply(loginTiltMatrix(start, height: shape.height)),
            shape.bounds.center,
          ).translate(0, -from.scroll),
          landing.center,
          progress,
        ) ??
        landing.center;

    final unit = width / LoginCredentialShape.width;
    return _Flight._(
      progress: progress,
      tilt: tilt,
      isTurned: math.cos(_radians(tilt.y)) < 0,
      leaving: _around(
        center,
        shape.bounds.center,
        scale: unit,
        stretch: height / (shape.height * unit),
        tilt: tilt,
        depth: 1 / OnboardingLanyard.eyeDistance,
      ),
      arriving: _around(
        center,
        landing.center,
        scale: width / card.width,
        stretch: height / card.height * card.width / width,
        // A do carregamento já se inclina sozinha: aqui só o que falta.
        tilt: (
          x: tilt.x - rest.x,
          y: tilt.y + 180 - rest.y,
          z: tilt.z - rest.z,
        ),
        depth: (1 - progress) / OnboardingLanyard.eyeDistance,
      ),
    );
  }

  final double progress;
  final ({double x, double y, double z}) tilt;

  /// Dos pontos da peça do login para a tela.
  final Matrix4 leaving;

  /// Da peça do carregamento, parada no lugar dela, para onde ela está. No fim
  /// não muda nada.
  final Matrix4 arriving;
  final bool isTurned;

  static double _radians(double degrees) => degrees * math.pi / 180;

  static Matrix4 _around(
    Offset center,
    Offset origin, {
    required double scale,
    required double stretch,
    required ({double x, double y, double z}) tilt,
    required double depth,
  }) =>
      Matrix4.translationValues(center.dx, center.dy, 0)
        ..multiply(Matrix4.diagonal3Values(scale, scale, 1))
        ..multiply(Matrix4.identity()..setEntry(3, 2, -depth))
        ..multiply(Matrix4.rotationX(_radians(tilt.x)))
        ..multiply(Matrix4.rotationY(_radians(tilt.y)))
        ..multiply(Matrix4.rotationZ(_radians(tilt.z)))
        ..multiply(Matrix4.diagonal3Values(1, stretch, 1))
        ..multiply(Matrix4.translationValues(-origin.dx, -origin.dy, 0));
}

/// O cordão, que sobe vazio, e a frente da peça enquanto ainda é a do login.
class _FlightPainter extends CustomPainter {
  const _FlightPainter({
    required this.flight,
    required this.from,
    required this.face,
  });

  final _Flight flight;
  final LoginCredentialSnapshot from;
  final LoginCredentialFace face;

  @override
  void paint(Canvas canvas, Size size) {
    final progress = credentialUnit(flight.progress);
    _paintLanyard(canvas, progress, OnboardingLanyard.paintStraps);
    if (!flight.isTurned) {
      canvas
        ..save()
        ..transform(flight.leaving.storage);
      OnboardingCredentialPlastic(face.tones).paintShadow(
        canvas,
        tilt: flight.tilt,
        strength: 1 - progress,
        height: face.shape.height,
      );
      face.paintFront(canvas, from.motion, tilt: flight.tilt);
      canvas.restore();
    }
    _paintLanyard(canvas, progress, OnboardingLanyard.paintClip);
  }

  void _paintLanyard(
    Canvas canvas,
    double progress,
    void Function(Canvas canvas) paint,
  ) {
    canvas
      ..save()
      ..translate(0, -from.scroll)
      ..transform(loginHangMatrix(from.layout, from.motion).storage)
      ..translate(0, -OnboardingLanyard.drop * progress);
    paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlightPainter old) => old.flight != flight;
}
