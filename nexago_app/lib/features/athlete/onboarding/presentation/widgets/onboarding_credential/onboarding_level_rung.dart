import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_motion.dart';
import '../../../../../../core/theme/app_typography.dart';
import '../../../domain/athlete_onboarding_options.dart';
import 'onboarding_credential_tones.dart';
import 'onboarding_opening_controls.dart';

/// Um degrau da escada de níveis. Cada um avança mais que o de cima; os sete
/// encostados formam a escada, e escolher acende os degraus até ali.
class OnboardingLevelRung extends StatelessWidget {
  const OnboardingLevelRung({
    super.key,
    required this.option,
    required this.index,
    required this.count,
    required this.isSelected,
    required this.isClimbed,
    required this.inset,
    required this.tones,
    required this.onTap,
  });

  final OnboardingLevelOption option;
  final int index;
  final int count;
  final bool isSelected;

  /// Do primeiro degrau até o escolhido.
  final bool isClimbed;

  /// O respiro acima e abaixo do texto.
  final double inset;
  final OnboardingCredentialTones tones;
  final VoidCallback onTap;

  static const double _minHeight = 48;
  static const double _textInset = 14;
  static const double _checkSide = 22;
  static const double _checkGap = 10;
  static const double _lineGap = 1;
  static const Radius _corner = Radius.circular(18);

  static TextStyle get _nameStyle => AppTypography.soraRegular(
        fontSize: onboardingTextSize(15.5),
        height: 20 / 15.5,
        letterSpacing: -0.3,
      );

  static TextStyle get _descriptionStyle => AppTypography.ui(
        fontSize: onboardingTextSize(12.5),
        height: 16 / 12.5,
      );

  /// A altura do texto do degrau numa escada de [width].
  static double textHeightOf(
    BuildContext context,
    OnboardingLevelOption option,
    double width,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    double heightOf(String text, TextStyle style, double taken) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout(maxWidth: math.max(0, width - 2 * _textInset - taken));
      final height = painter.height;
      painter.dispose();
      return height;
    }

    return heightOf(option.label, _nameStyle, _checkSide + _checkGap) +
        _lineGap +
        heightOf(option.description, _descriptionStyle, 0);
  }

  @override
  Widget build(BuildContext context) {
    final borders = BorderRadius.vertical(
      top: index == 0 ? _corner : Radius.zero,
      bottom: index == count - 1 ? _corner : Radius.zero,
    );
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      label: '${option.label}. ${option.description}',
      excludeSemantics: true,
      onTap: onTap,
      child: OnboardingPressable(
        scale: 0.985,
        builder: (onPressedChanged) => TweenAnimationBuilder<double>(
          tween: Tween(end: isClimbed ? 1 : 0),
          duration: _duration(context, 160 + 40 * index),
          curve: Curves.easeOutCubic,
          builder: (_, lit, child) => CustomPaint(
            painter: _RungPainter(
              index: index,
              count: count,
              lit: lit,
              tones: tones,
              borders: borders,
            ),
            foregroundPainter: _RungOutlinePainter(isSelected: isSelected),
            child: child,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              onHighlightChanged: onPressedChanged,
              borderRadius: borders,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _minHeight),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: _textInset,
                    vertical: inset,
                  ),
                  child: _content(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Duration _duration(BuildContext context, int ms) =>
      MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: ms);

  Widget _content(BuildContext context) => Stack(
        // O selo fica na linha do nome, para a frase usar a largura toda, e
        // passa dela sem empurrar nada.
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: _checkSide + _checkGap),
                child: Text(
                  option.label,
                  style: _nameStyle.copyWith(color: tones.palette.text),
                ),
              ),
              const SizedBox(height: _lineGap),
              SizedBox(
                width: double.infinity,
                child: Text(
                  option.description,
                  style: _descriptionStyle.copyWith(
                    color: tones.palette.textSoft,
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            top: 0,
            right: 0,
            child: AnimatedScale(
              scale: isSelected ? 1 : 0,
              duration: _duration(context, AppMotion.base.inMilliseconds),
              curve: Curves.easeOutBack,
              child: const OnboardingCheck(side: _checkSide),
            ),
          ),
        ],
      );
}

/// O pedaço da escada neste degrau: até onde ele avança, mais claro perto da
/// quina, e o piso que leva ao próximo.
class _RungPainter extends CustomPainter {
  const _RungPainter({
    required this.index,
    required this.count,
    required this.lit,
    required this.tones,
    required this.borders,
  });

  final int index;
  final int count;
  final double lit;
  final OnboardingCredentialTones tones;
  final BorderRadius borders;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final edge = size.width * (index + 1) / count;
    final step = Rect.fromLTWH(0, 0, edge, size.height);
    final fill = Color.lerp(tones.step, tones.climbed, lit) ?? tones.step;
    final next = math.min(size.width, edge + size.width / count);
    canvas
      ..save()
      ..clipRRect(borders.toRRect(rect))
      ..drawRect(rect, Paint()..color = tones.field)
      ..drawRect(
        step,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Color.lerp(tones.field, fill, 0.35) ?? fill,
              fill,
            ],
          ).createShader(step),
      );
    // O último degrau vai até a borda: não tem quina.
    if (index < count - 1) {
      canvas.drawLine(
        Offset(edge, size.height - 1),
        Offset(next, size.height - 1),
        Paint()
          ..strokeWidth = 2
          ..color = Color.lerp(tones.stepEdge, AppColors.brand, lit) ??
              tones.stepEdge,
      );
    }
    canvas
      ..restore()
      ..drawRRect(
        borders.toRRect(rect).deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = tones.fieldLine,
      );
  }

  @override
  bool shouldRepaint(_RungPainter old) =>
      old.lit != lit || old.tones != tones || old.borders != borders;
}

class _RungOutlinePainter extends CustomPainter {
  const _RungOutlinePainter({required this.isSelected});

  final bool isSelected;

  @override
  void paint(Canvas canvas, Size size) {
    if (!isSelected) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1.25),
        const Radius.circular(16),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = AppColors.brand,
    );
  }

  @override
  bool shouldRepaint(_RungOutlinePainter old) => old.isSelected != isSelected;
}
