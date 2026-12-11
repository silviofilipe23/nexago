import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import 'jogar_badge_pill.dart';

/// A foto sempre fica escura por baixo do texto, nos dois temas: o card lê
/// como uma capa, não como superfície do tema.
const _scrim = Color(0xFF0E0E11);
const _onPhoto = Color(0xFFF4F4F6);
const _onPhotoMuted = Color(0xFFA1A1AE);
const _chipOnPhoto = Color(0xFF24242A);
const double _pressedScale = 0.97;
const double _padding = 16;

/// Card com foto do hub Jogar (Reservar quadra, Torneios e ligas): ícone e
/// selo em cima, título e descrição embaixo, seta à direita.
class JogarFeatureCard extends StatefulWidget {
  const JogarFeatureCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.imageAsset,
    required this.height,
    required this.onTap,
    this.badge,
    this.highlighted = false,
    this.largeTitle = false,
  });

  final String title;
  final String description;
  final IconData icon;
  final String imageAsset;
  final double height;
  final VoidCallback onTap;
  final String? badge;

  /// O card principal (Reservar quadra): ícone laranja cheio, contorno
  /// laranja, seta laranja e selo verde com ponto ("agora").
  final bool highlighted;

  /// Título maior no tablet, onde o card é mais alto.
  final bool largeTitle;

  @override
  State<JogarFeatureCard> createState() => _JogarFeatureCardState();
}

class _JogarFeatureCardState extends State<JogarFeatureCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final highlighted = widget.highlighted;
    final badge = widget.badge;

    return Semantics(
      button: true,
      label: badge == null
          ? '${widget.title}. ${widget.description}'
          : '${widget.title}, $badge. ${widget.description}',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? _pressedScale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: SizedBox(
          height: widget.height,
          child: Material(
            color: _scrim,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.xlAll,
              side: BorderSide(
                color: highlighted
                    ? AppColors.brand.withValues(alpha: 0.3)
                    : _onPhoto.withValues(alpha: 0.1),
              ),
            ),
            child: Ink(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(widget.imageAsset),
                  fit: BoxFit.cover,
                ),
              ),
              child: InkWell(
                onTap: widget.onTap,
                onHighlightChanged: _setPressed,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        _scrim,
                        _scrim.withValues(alpha: 0.7),
                        _scrim.withValues(alpha: 0.3),
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(_padding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _TopRow(
                          large: widget.largeTitle,
                          icon: widget.icon,
                          badge: badge,
                          highlighted: highlighted,
                        ),
                        _BottomRow(
                          title: widget.title,
                          description: widget.description,
                          highlighted: highlighted,
                          largeTitle: widget.largeTitle,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.large,
    required this.icon,
    required this.badge,
    required this.highlighted,
  });

  final bool large;
  final IconData icon;
  final String? badge;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final badge = this.badge;
    return Row(
      children: [
        Container(
          width: large ? 40 : 36,
          height: large ? 40 : 36,
          decoration: BoxDecoration(
            color: highlighted ? AppColors.brand : _chipOnPhoto,
            borderRadius: AppRadii.mdAll,
            border: highlighted
                ? null
                : Border.all(color: _onPhoto.withValues(alpha: 0.1)),
          ),
          child: Icon(
            icon,
            size: large ? 21 : 19,
            color: highlighted ? const Color(0xFF1A0700) : AppColors.brand,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            heightFactor: 1,
            child: badge == null
                ? null
                : JogarBadgePill(
                    label: badge,
                    color: highlighted ? AppColors.win : AppColors.brand,
                    background: _scrim.withValues(alpha: 0.8),
                    showDot: highlighted,
                  ),
          ),
        ),
      ],
    );
  }
}

class _BottomRow extends StatelessWidget {
  const _BottomRow({
    required this.title,
    required this.description,
    required this.highlighted,
    required this.largeTitle,
  });

  final String title;
  final String description;
  final bool highlighted;
  final bool largeTitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleM.copyWith(
                  fontSize: largeTitle ? 22 : 18,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  color: _onPhoto,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyS.copyWith(
                  fontSize: 13,
                  height: 1.35,
                  color: _onPhotoMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Icon(
          Icons.arrow_forward_rounded,
          size: 20,
          color: highlighted ? AppColors.brand : _onPhotoMuted,
        ),
      ],
    );
  }
}
