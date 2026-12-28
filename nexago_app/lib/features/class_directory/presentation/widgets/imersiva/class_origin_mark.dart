import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../domain/class_directory.dart';
import '../class_directory_widgets.dart';
import 'class_look.dart';

/// Marca cheia na cor da origem, com o logo (ou a foto do professor) por cima.
class ClassOriginMark extends StatelessWidget {
  const ClassOriginMark({
    super.key,
    required this.kind,
    required this.name,
    required this.logoUrl,
    required this.tone,
    required this.size,
    required this.corner,
    required this.letter,
    double? smallLetter,
  }) : smallLetter = smallLetter ?? letter;

  final ClassProviderKind kind;
  final String name;
  final String? logoUrl;
  final ClassOriginTone tone;
  final double size;

  /// Raio dos cantos; a do professor é sempre redonda.
  final double corner;

  /// Corpo das iniciais, e o de três letras.
  final double letter;
  final double smallLetter;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      kind == ClassProviderKind.professor ? size / 2 : corner,
    );
    final initials = classProviderInitials(kind, name);
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-0.34, -1),
          end: const Alignment(0.34, 1),
          colors: tone.mark,
          stops: const [0, 0.7],
        ),
      ),
      child: Center(
        child: Text(
          initials,
          // A marca tem tamanho fixo: a letra não cresce para fora dela.
          textScaler: TextScaler.noScaling,
          style: SumulaType.sora(
            initials.length > 2 ? smallLetter : letter,
            line: 24,
            weight: FontWeight.w800,
            spacing: -0.4,
            color: JogarLook.onVivid,
          ),
        ),
      ),
    );
    final url = logoUrl;

    return CustomPaint(
      foregroundPainter: JogarEdgeLight(
        radius: radius,
        top: AppColors.white.withValues(alpha: 0.42),
        bottom: AppColors.white.withValues(alpha: 0),
        reach: corner,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox.square(
          dimension: size,
          child: url == null
              ? fallback
              : CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => fallback,
                  errorWidget: (_, _, _) => fallback,
                ),
        ),
      ),
    );
  }
}
