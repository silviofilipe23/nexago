import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/athlete/domain/sport_art_catalog.dart';

/// Imagem de capa do atleta, igual no perfil público e no privado: foto
/// enviada → arte do esporte principal → fundo pintado.
///
/// Só preenche o pai: altura e véu ficam com quem usa.
class AthleteProfileCoverImage extends StatelessWidget {
  const AthleteProfileCoverImage({
    super.key,
    required this.coverPhotoUrl,
    required this.sportFirestoreId,
    this.artAlignment = Alignment.center,
  });

  final String? coverPhotoUrl;
  final String? sportFirestoreId;

  /// Enquadramento da arte do esporte. A foto do atleta fica no centro do
  /// recorte que ele mesmo fez.
  final Alignment artAlignment;

  @override
  Widget build(BuildContext context) {
    // Sem capa própria, a arte do esporte PRINCIPAL entra no lugar: é mais
    // pessoal que uma genérica igual para todo mundo e não custa asset novo.
    // Quem não tem esporte reconhecido (ou joga `OUTROS`) cai no fundo
    // pintado, que continua sendo o último recurso.
    final fallback = _CoverFallback(
      art: SportArtCatalog.assetFor(sportFirestoreId),
      alignment: artAlignment,
    );
    final url = coverPhotoUrl?.trim() ?? '';
    if (url.isEmpty) return fallback;

    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 280),
      placeholder: (_, _) => const _CoverPhotoSkeleton(),
      // Falha de rede também cai no esporte, não no pintado.
      errorWidget: (_, _, _) => fallback,
    );
  }
}

class _CoverPhotoSkeleton extends StatefulWidget {
  const _CoverPhotoSkeleton();

  @override
  State<_CoverPhotoSkeleton> createState() => _CoverPhotoSkeletonState();
}

class _CoverPhotoSkeletonState extends State<_CoverPhotoSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_pulse.value);
        return ColoredBox(
          color: Color.lerp(
            context.themeColors.surfaceCard,
            context.themeColors.onSurfaceMuted.withValues(alpha: 0.22),
            t,
          )!,
        );
      },
    );
  }
}

/// Capa de quem não enviou a sua: a arte do esporte principal, ou o fundo
/// pintado quando nem isso existe.
class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.art, required this.alignment});

  final String? art;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final asset = art;
    if (asset == null) return const _DefaultCoverBackground();

    return Image.asset(
      asset,
      fit: BoxFit.cover,
      alignment: alignment,
      // Decorativa: quem carrega o significado é o nome, logo abaixo.
      excludeFromSemantics: true,
      // Se o asset sumir do bundle, o fundo pintado assume em vez de a tela
      // quebrar com o ícone de imagem quebrada.
      errorBuilder: (_, _, _) => const _DefaultCoverBackground(),
    );
  }
}

/// Escuro nos dois temas, como a arte do esporte que ele substitui: o véu e a
/// identidade branca por cima contam com isso.
class _DefaultCoverBackground extends StatelessWidget {
  const _DefaultCoverBackground();

  @override
  Widget build(BuildContext context) {
    // O canvas por baixo: o brand translúcido do canto pousava na página, que
    // no claro é creme.
    return ColoredBox(
      color: AppColors.canvas,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.brand.withValues(alpha: 0.14),
              AppColors.canvas,
              AppColors.canvas,
            ],
          ),
        ),
        child: CustomPaint(
          painter: _CoverLinesPainter(
            color: AppColors.brand.withValues(alpha: 0.07),
          ),
        ),
      ),
    );
  }
}

class _CoverLinesPainter extends CustomPainter {
  _CoverLinesPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var i = -3; i < 10; i++) {
      canvas.drawLine(
        Offset(size.width * 0.08 * i, 0),
        Offset(size.width * 0.18 + size.width * 0.08 * i, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
