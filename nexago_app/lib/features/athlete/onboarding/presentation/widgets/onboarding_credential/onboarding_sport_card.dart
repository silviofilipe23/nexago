import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_motion.dart';
import '../../../../../../core/theme/app_typography.dart';
import '../../../../domain/sport_art_catalog.dart';
import '../../../domain/athlete_onboarding_options.dart';
import 'onboarding_opening_controls.dart';

/// A foto do esporte no tamanho em que o passo 1 a usa; `null` para "Outro".
///
/// Quem adianta o carregamento precisa pedir a mesma imagem que o card.
ImageProvider? onboardingSportPhoto(String sportId, double pixelRatio) {
  final asset = SportArtCatalog.assetFor(sportId);
  if (asset == null) return null;
  return ResizeImage(
    AssetImage(asset),
    width: (OnboardingSportCard.photoWidth * 1.2 * pixelRatio).round(),
  );
}

/// Um esporte do passo 1. A foto é noturna nos dois temas, e o texto claro.
class OnboardingSportCard extends StatelessWidget {
  const OnboardingSportCard({
    super.key,
    required this.option,
    required this.isSelected,
    required this.isDimmed,
    required this.height,
    required this.onTap,
  });

  final OnboardingSportOption option;
  final bool isSelected;

  /// Outro esporte foi escolhido: a foto recua.
  final bool isDimmed;
  final double height;
  final VoidCallback onTap;

  static const double photoWidth = 186;
  static const double _photoRatio = 1.5;
  static const double _designHeight = 70;
  static const double _labelWidth = 84;
  static const double _labelInset = 14;
  static const Color _ground = Color(0xFF0E0E10);
  static const BorderRadius _radius = BorderRadius.all(Radius.circular(16));

  /// Quanto cada foto sobe no card de 70, para o atleta não perder a cabeça.
  static const Map<String, double> _photoRise = {
    'beach_volleyball': 26,
    'indoor_volleyball': 12,
    'footvolley': 17,
    'football': 20,
    'basketball': 14,
    'tennis': 26,
    'beach_tennis': 20,
    'running': 22,
    'padel': 20,
  };

  static TextStyle get _labelStyle => AppTypography.soraRegular(
        fontSize: onboardingTextSize(15),
        height: 19 / 15,
        letterSpacing: -0.3,
        color: AppColors.onSurface,
      );

  /// O menor card em que duas linhas cabem na letra do aparelho.
  static double minHeightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(onboardingTextSize(15)) *
          (19 / 15) *
          2 +
      16;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        checked: isSelected,
        label: option.label,
        excludeSemantics: true,
        onTap: onTap,
        child: OnboardingPressable(
          builder: (onPressedChanged) => SizedBox(
            height: height,
            child: Material(
              color: _ground,
              borderRadius: _radius,
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _photo(context),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xF20E0E10),
                          Color(0x800E0E10),
                          Color(0x000E0E10),
                        ],
                        stops: [0.22, 0.52, 0.72],
                      ),
                    ),
                  ),
                  _label(context),
                  Positioned(right: 8, top: 8, child: _check(context)),
                  _border(context),
                  InkWell(onTap: onTap, onHighlightChanged: onPressedChanged),
                ],
              ),
            ),
          ),
        ),
      );

  Duration _duration(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base;

  Widget _photo(BuildContext context) {
    final image = onboardingSportPhoto(
      option.id,
      MediaQuery.devicePixelRatioOf(context),
    );
    if (image == null) {
      return Align(
        alignment: const Alignment(0.72, 0),
        child: Icon(
          Icons.more_horiz_rounded,
          size: 34,
          color: isSelected ? AppColors.brand : const Color(0xFF8E8E98),
        ),
      );
    }
    final scale = height / _designHeight;
    final width = photoWidth * scale;
    return AnimatedOpacity(
      opacity: isDimmed ? 0.6 : 1,
      duration: _duration(context),
      child: Stack(
        children: [
          Positioned(
            right: 0,
            top: -(_photoRise[option.id] ?? 0) * scale,
            width: width,
            height: width / _photoRatio,
            child: Image(image: image, fit: BoxFit.cover),
          ),
        ],
      ),
    );
  }

  Widget _label(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final grown = MediaQuery.textScalerOf(context)
                  .scale(onboardingTextSize(15)) /
              15;
          final room = constraints.maxWidth - 2 * _labelInset;
          return Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: _labelInset),
              child: SizedBox(
                width: (_labelWidth * grown).clamp(0, room).toDouble(),
                // Uma palavra maior que o card encolhe em vez de ser cortada.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    option.label.replaceFirst(RegExp(r' (?=\S+$)'), '\n'),
                    maxLines: 2,
                    style: _labelStyle,
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _check(BuildContext context) => AnimatedScale(
        scale: isSelected ? 1 : 0,
        duration: _duration(context),
        curve: Curves.easeOutBack,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.brand,
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(
            dimension: 22,
            child: Icon(Icons.check_rounded, size: 16, color: AppColors.black),
          ),
        ),
      );

  Widget _border(BuildContext context) => IgnorePointer(
        child: AnimatedContainer(
          duration: _duration(context),
          decoration: BoxDecoration(
            borderRadius: _radius,
            border: Border.all(
              color: isSelected ? AppColors.brand : const Color(0x17FFFFFF),
              width: isSelected ? 2.5 : 1,
            ),
          ),
        ),
      );
}
