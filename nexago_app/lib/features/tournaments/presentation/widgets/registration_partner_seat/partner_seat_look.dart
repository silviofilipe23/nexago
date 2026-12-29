import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_photo.dart';
import '../registration_spot/spot_disc.dart';

/// O que o passo Parceiro soma às medidas e cores da vaga ([SpotLook]).
abstract final class PartnerSeatLook {
  PartnerSeatLook._();

  /// O estojo mudando de tamanho e os discos indo para o lugar.
  static const Duration reshape = Duration(milliseconds: 320);
  static const Duration flight = Duration(milliseconds: 440);

  /// Quanto "Convite a caminho" fica na tela antes de seguir.
  static const Duration farewell = Duration(milliseconds: 900);

  /// O botão de convidar nasce perto do dedo: o segundo toque de um toque
  /// duplo não pode enviar.
  static const Duration guard = Duration(milliseconds: 380);

  /// Acima disso o texto do estojo para de crescer; a lista segue crescendo.
  static const double maxTextScale = 1.45;

  static const double bandRadius = 32;

  static const LinearGradient action = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, 0.6],
    colors: [Color(0xFFFF7E36), AppColors.brand],
  );

  static const LinearGradient graphite = LinearGradient(
    begin: Alignment(-0.42, -0.91),
    end: Alignment(0.42, 0.91),
    stops: [0, 0.62],
    colors: [Color(0xFF5A565A), Color(0xFF2C2A2D)],
  );

  /// Texto e ícone sobre o grafite, igual nos dois temas.
  static const Color onGraphite = Color(0xFFF5F5F7);

  static const Color amber = AppColors.pending;
  static const Color onAmber = Color(0xFF1A1405);

  static Color ring(SpotPalette palette) =>
      palette.isDark ? const Color(0xFFFF8A4A) : palette.accent;

  /// O valor embaixo do nome e as notas de peso.
  static Color value(SpotPalette palette) =>
      palette.isDark ? const Color(0xFFD6D2D0) : palette.support;

  static Color hairline(SpotPalette palette) =>
      palette.text.withValues(alpha: palette.isDark ? 0.08 : 0.10);
}

/// Quem ainda está fora da vaga: disco de grafite, com a foto ou as iniciais.
class PartnerSeatGraphiteDisc extends StatelessWidget {
  const PartnerSeatGraphiteDisc({
    super.key,
    required this.initials,
    required this.size,
    this.photoUrl,
  });

  final String initials;
  final double size;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final letters = SpotInitials(
      initials,
      discSize: size,
      color: PartnerSeatLook.onGraphite,
    );
    final url = photoUrl;
    return Container(
      width: size,
      height: size,
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: PartnerSeatLook.graphite,
      ),
      child: url == null
          ? letters
          : SpotPortrait(url: url, size: size, fallback: letters),
    );
  }
}

/// Uma linha que encolhe um pouco antes de cortar.
class PartnerSeatFitText extends StatelessWidget {
  const PartnerSeatFitText(
    this.text, {
    super.key,
    required this.style,
    this.alignment = Alignment.center,
    this.smallest = floor,
  });

  final String text;
  final TextStyle style;
  final Alignment alignment;

  /// Até quanto a linha encolhe antes das reticências.
  final double smallest;

  static const double floor = 0.78;

  /// A largura de [text] numa linha só, na fonte do aparelho.
  static double widthOf(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: box.maxWidth / smallest),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    ),
  );
}
