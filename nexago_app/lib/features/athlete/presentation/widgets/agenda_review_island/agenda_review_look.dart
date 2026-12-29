import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../jogar/widgets/jogar_look.dart' show JogarEdgeLight;
import '../arena_review_pulso/pulso_look.dart';

/// Cores da ilha. São fixas: a cápsula é vidro escuro nos dois temas do app,
/// com texto claro sobre a foto, como a tela de avaliar que ela abre.
abstract final class AgendaReviewLook {
  AgendaReviewLook._();

  static const Color ground = Color(0xFF1D1A1C);
  static const Color noticeGround = Color(0xFF1C1C20);
  static const Color idleStar = Color(0x75FFF0E8);

  /// Luz do pôr do sol que a foto derrama na cápsula em repouso.
  static const Color warmLight = Color(0xFFFF7A30);

  static const double radius = 32;
  static const double noticeRadius = 26;

  static const Duration leave = Duration(milliseconds: 200);
  static const Duration morph = Duration(milliseconds: 420);

  /// O instante entre soltar a nota e a tela abrir: dá para ver o que ficou.
  static const Duration hold = Duration(milliseconds: 260);

  static const List<Shadow> onPhoto = [
    Shadow(color: Color(0xF2000000), blurRadius: 4, offset: Offset(0, 1)),
    Shadow(color: Color(0x99000000), blurRadius: 10),
  ];
}

/// O vidro da ilha: fundo escuro com a luz de [light] vindo da esquerda, onde
/// fica a foto, e o fio claro da borda.
class AgendaReviewCapsule extends StatelessWidget {
  const AgendaReviewCapsule({
    super.key,
    required this.child,
    this.light,
    this.color = AgendaReviewLook.ground,
    this.radius = AgendaReviewLook.radius,
  });

  final Widget child;
  final Color? light;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return CustomPaint(
      foregroundPainter: JogarEdgeLight(
        radius: shape,
        top: PulsoLook.white(0.30),
        bottom: PulsoLook.white(0.12),
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: ColoredBox(
          color: color,
          child: AnimatedContainer(
            duration: PulsoMotion.of(context, PulsoMotion.word),
            decoration: BoxDecoration(gradient: _glow(light)),
            child: child,
          ),
        ),
      ),
    );
  }

  static LinearGradient _glow(Color? light) {
    final tone = light ?? AppColors.white;
    return LinearGradient(
      colors: [
        tone.withValues(alpha: light == null ? 0 : 0.27),
        tone.withValues(alpha: light == null ? 0 : 0.07),
        PulsoLook.white(0.03),
      ],
      stops: const [0, 0.6, 1],
    );
  }
}
