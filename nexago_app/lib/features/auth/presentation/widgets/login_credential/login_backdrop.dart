import 'package:flutter/material.dart';

import '../../../../athlete/onboarding/domain/onboarding_credential_shape.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_opening_backdrop.dart';
import '../../../domain/login_credential_layout.dart';
import 'login_credential_painter.dart';

const String kLoginBackdropAsset = 'assets/images/home/hero_neutro.webp';

/// O fundo do login. No escuro, a rede no fim de tarde atrás da credencial; no
/// claro, o mesmo clarão das boas-vindas do cadastro. Recua quando os campos
/// abrem.
class LoginBackdrop extends StatelessWidget {
  const LoginBackdrop({
    super.key,
    required this.controller,
    required this.layout,
    required this.tones,
  });

  final LoginCredentialController controller;
  final LoginCredentialLayout layout;
  final OnboardingCredentialTones tones;

  /// Quanto a foto se apaga atrás dos campos.
  static const double _veil = 0.5;

  /// O recorte aprovado, em frações da altura da tela: a foto passa por cima,
  /// e o que se vê é o canto direito, com o sol, a rede e o poste.
  static const double _photoTop = -0.275;
  static const double _photoHeight = 1.091;
  static const Alignment _photoCorner = Alignment(0.95, 0);

  /// Quanto do fundo cobre a foto, de cima para baixo.
  static const List<double> _fade = [0.35, 0.12, 0.05, 0.62, 1];

  /// Deitado o texto da capa fica por cima do sol e da rede.
  static const List<double> _sideFade = [0.66, 0.66, 0.66, 0.74, 1];

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.light) {
      return CustomPaint(
        painter: _GlowPainter(
          controller: controller,
          layout: layout,
          tones: tones,
        ),
      );
    }
    final canvas = tones.palette.canvas;
    final height = MediaQuery.sizeOf(context).height;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: canvas),
        Positioned(
          left: 0,
          right: 0,
          top: height * _photoTop,
          // Deitado a foto não some antes do fim da tela.
          height: height *
              (layout.isSideBySide ? 1 - _photoTop : _photoHeight),
          child: Image.asset(
            kLoginBackdropAsset,
            fit: BoxFit.cover,
            alignment: _photoCorner,
            excludeFromSemantics: true,
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                for (final alpha in layout.isSideBySide ? _sideFade : _fade)
                  canvas.withValues(alpha: alpha),
              ],
              stops: _fadeStops(layout, height),
            ),
          ),
        ),
        ListenableBuilder(
          listenable: controller,
          builder: (_, _) => ColoredBox(
            color: canvas.withValues(
              alpha: _veil * controller.motion.openUnit,
            ),
          ),
        ),
      ],
    );
  }

  /// A foto acaba onde o texto da capa começa. Deitado ele fica ao lado, e ela
  /// vai até o fim.
  static List<double> _fadeStops(LoginCredentialLayout layout, double height) {
    if (layout.isSideBySide) return const [0, 0.26, 0.5, 0.95, 1];
    final end = layout.footer.top / height;
    return [0, end * 0.38, end * 0.65, end * 0.85, end];
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter({
    required this.controller,
    required this.layout,
    required this.tones,
  }) : super(repaint: controller);

  final LoginCredentialController controller;
  final LoginCredentialLayout layout;
  final OnboardingCredentialTones tones;

  @override
  void paint(Canvas canvas, Size size) {
    final motion = controller.motion;
    final card = layout.rectOf(layout.cover);
    paintCredentialGlow(
      canvas,
      size,
      tones: tones,
      cardTop: card.top,
      unit: card.height / OnboardingCredentialCard.size.height,
      shift: Offset(
        (motion.tilt.y - motion.turn) * 0.5,
        -motion.pull * 0.05 - motion.open * 60,
      ),
      strength: 1 - 0.62 * motion.openUnit,
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.controller != controller ||
      old.layout != layout ||
      old.tones != tones;
}
