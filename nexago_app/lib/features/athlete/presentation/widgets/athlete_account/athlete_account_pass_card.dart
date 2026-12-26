import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'athlete_account_tiles.dart';

/// O que o cartão do atleta mostra: quem é, o que joga e quanto falta para o
/// próximo nível.
class AccountIdentity {
  const AccountIdentity({
    required this.name,
    required this.tagline,
    required this.level,
    required this.xp,
    required this.xpGoal,
    required this.artAsset,
  });

  final String name;

  /// "Vôlei de praia · Nível 7" (ou só "Nível 7" sem esporte no perfil).
  final String tagline;
  final int level;
  final int xp;
  final int xpGoal;

  /// Arte do hero do atleta (por esporte e gênero).
  final String artAsset;

  double get progress => xpGoal <= 0 ? 0 : (xp / xpGoal).clamp(0, 1).toDouble();
}

/// Cartão do atleta: credencial com a arte do esporte, avatar, nome, XP e um
/// canhoto picotado que é o próprio "Meu perfil".
///
/// As cores são fixas (texto claro sobre arte escura) nos dois temas: as artes
/// são escuras, então `onSurface` do tema claro sumiria na foto.
class AccountPassCard extends StatelessWidget {
  const AccountPassCard({
    super.key,
    required this.identity,
    required this.avatar,
    required this.onTap,
  });

  final AccountIdentity identity;

  /// Avatar de 72 já montado (com a moldura do Sand Rank quando ligada).
  final Widget avatar;
  final VoidCallback onTap;

  static const double _stubTop = 172;
  static const double _notch = 18;

  @override
  Widget build(BuildContext context) {
    final sheet = context.themeColors.surfaceSheet;
    const ink = AppColors.onSurface;
    final edge = AppColors.onSurface.withValues(alpha: 0.16);

    return AccountPressable(
      onTap: onTap,
      semanticLabel: 'Meu perfil: ${identity.name}, ${identity.tagline}, '
          'XP ${identity.xp} de ${identity.xpGoal}. '
          'Seus dados, níveis e histórico',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withValues(alpha: 0.5),
              blurRadius: 32,
              spreadRadius: -12,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: ColoredBox(
            color: AppColors.surfaceCard,
            child: Stack(
              children: [
                // Arte só na parte de cima; o canhoto fica liso.
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: _stubTop,
                  child: Image.asset(
                    identity.artAsset,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0.5, -0.35),
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                // Véu: escurece a esquerda (onde mora o texto) e o pé da arte.
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: _stubTop,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Color(0xC7020203),
                          Color(0x80020203),
                          Color(0x00020203),
                        ],
                        stops: [0, 0.44, 0.72],
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00020203), Color(0xD1020203)],
                          stops: [0.4, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                // Brilho diagonal de cartão plastificado.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: const Alignment(-1, -0.7),
                        end: const Alignment(1, 0.7),
                        colors: [
                          AppColors.white.withValues(alpha: 0.12),
                          AppColors.white.withValues(alpha: 0.03),
                          AppColors.white.withValues(alpha: 0),
                          AppColors.white.withValues(alpha: 0),
                          AppColors.white.withValues(alpha: 0.05),
                          AppColors.white.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.26, 0.263, 0.58, 0.583, 0.82],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 72,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: avatar,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        identity.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.soraRegular(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.48,
                          height: 28 / 24,
                          color: ink,
                        ),
                      ),
                      Text(
                        identity.tagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.soraRegular(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 16 / 12,
                          color: ink.withValues(alpha: 0.86),
                        ),
                      ),
                      const SizedBox(height: 6),
                      _XpLine(identity: identity),
                      const SizedBox(height: 10),
                      const _DashedLine(),
                      _Stub(ink: ink),
                    ],
                  ),
                ),
                // Picotes: dois furos da cor da folha nas laterais do tracejado.
                for (final left in const [true, false])
                  Positioned(
                    left: left ? -_notch / 2 : null,
                    right: left ? null : -_notch / 2,
                    top: _stubTop - _notch / 2 + 1,
                    child: Container(
                      width: _notch,
                      height: _notch,
                      decoration: BoxDecoration(
                        color: sheet,
                        shape: BoxShape.circle,
                        border: Border.all(color: edge),
                      ),
                    ),
                  ),
                // Borda por cima de tudo, para a arte não comer o contorno.
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: edge),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _XpLine extends StatelessWidget {
  const _XpLine({required this.identity});

  final AccountIdentity identity;

  @override
  Widget build(BuildContext context) {
    final mono = AppTypography.mono(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
      height: 16 / 11,
      color: AppColors.onSurface,
    );
    return Row(
      children: [
        Text('XP', style: mono.copyWith(color: AppColors.brandHover)),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: identity.progress,
              minHeight: 6,
              backgroundColor: AppColors.onSurface.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation(AppColors.brand),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text('${identity.xp}/${identity.xpGoal}', style: mono),
      ],
    );
  }
}

/// Canhoto do cartão: é a entrada do "Meu perfil".
class _Stub extends StatelessWidget {
  const _Stub({required this.ink});

  final Color ink;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 59,
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Meu perfil',
                  style: AppTypography.soraRegular(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    height: 20 / 15,
                    color: ink,
                  ),
                ),
                Text(
                  'Seus dados, níveis e histórico',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    height: 16 / 12,
                    color: ink.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Transform.translate(
            offset: const Offset(4, 0),
            child: Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.brand,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                size: 20,
                color: AppColors.canvas,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tracejado do picote.
class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1.5,
      width: double.infinity,
      child: CustomPaint(
        painter: _DashPainter(AppColors.onSurface.withValues(alpha: 0.24)),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const dash = 5.0;
    const gap = 4.0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.butt;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      final end = (x + dash).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => oldDelegate.color != color;
}
