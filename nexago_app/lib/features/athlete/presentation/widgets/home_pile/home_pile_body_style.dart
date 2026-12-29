import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'home_pile_palette.dart';

/// As tintas do texto: as do cartão, ou as fixas de quem escreve sobre foto.
@immutable
class HomePileInk {
  const HomePileInk({
    required this.text,
    required this.muted,
    required this.accent,
    required this.isDark,
  });

  factory HomePileInk.of(HomePilePalette palette) {
    final isDark =
        ThemeData.estimateBrightnessForColor(palette.surface) ==
        Brightness.dark;
    return HomePileInk(
      text: palette.onSurface,
      muted: palette.onSurfaceMuted,
      // Como texto, o tom do ícone fica pesado no escuro: clareia.
      accent: isDark ? lighten(palette.accent) : palette.accent,
      isDark: isDark,
    );
  }

  /// Sobre foto escura, em qualquer tema.
  factory HomePileInk.onPhoto(Color accent) => HomePileInk(
    text: AppColors.onSurface,
    muted: const Color(0xFFDAD5D2),
    accent: lighten(accent),
    isDark: true,
  );

  final Color text;
  final Color muted;
  final Color accent;

  /// O fundo por baixo é escuro.
  final bool isDark;

  Color faint(double opacity) => text.withValues(alpha: opacity);

  static Color lighten(Color color) => Color.lerp(color, AppColors.white, 0.4)!;
}

/// Texto em cima de [background]: preto no claro, branco no escuro.
Color homePileOn(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
    ? AppColors.white
    : AppColors.black;

/// Sora com o aperto de letras do desenho ([tracking] em px no tamanho dado).
TextStyle homePileText(
  double size,
  Color color, {
  FontWeight weight = FontWeight.w600,
  double? tracking,
  double? line,
}) => AppTypography.soraRegular(
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: tracking ?? -size * 0.02,
  height: line == null ? null : line / size,
);

/// Uma linha que corta com reticências.
class HomePileLine extends StatelessWidget {
  const HomePileLine(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );
}

/// Duas informações na mesma linha. A da direita é curta e encolhe antes de
/// tomar o lugar da outra, que corta com reticências.
class HomePileSplitLine extends StatelessWidget {
  const HomePileSplitLine({
    super.key,
    required this.leading,
    required this.trailing,
  });

  final Widget leading;
  final Widget trailing;

  static const double _trailingShare = 0.58;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Row(
      spacing: 12,
      children: [
        Expanded(child: leading),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: constraints.maxWidth * _trailingShare,
          ),
          child: FittedBox(fit: BoxFit.scaleDown, child: trailing),
        ),
      ],
    ),
  );
}

/// O número grande do cartão (hora, valor). Segue a altura que sobrou, não a
/// fonte do aparelho: já é o maior texto da tela. Largo demais, encolhe.
class HomePileBigNumber extends StatelessWidget {
  const HomePileBigNumber(
    this.text, {
    super.key,
    required this.height,
    required this.color,
    this.weight = FontWeight.w700,
    this.prefix,
    this.suffix,
  });

  final String text;
  final double height;
  final Color color;
  final FontWeight weight;

  /// "R$", pequeno e alinhado ao topo do número.
  final InlineSpan? prefix;

  /// "até 20:00", na linha de base do número.
  final InlineSpan? suffix;

  @override
  Widget build(BuildContext context) {
    final size = height * 1.02;
    final prefix = this.prefix;
    final suffix = this.suffix;
    return SizedBox(
      height: height,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            if (prefix != null)
              Padding(
                padding: EdgeInsets.only(right: size * 0.05),
                child: Transform.translate(
                  offset: Offset(0, -size * 0.32),
                  child: Text.rich(prefix, textScaler: TextScaler.noScaling),
                ),
              ),
            Text(
              text,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: homePileText(
                size,
                color,
                weight: weight,
                tracking: -size * 0.068,
                line: height,
              ),
            ),
            if (suffix != null)
              Padding(
                padding: EdgeInsets.only(left: size * 0.14),
                child: Text.rich(suffix, textScaler: TextScaler.noScaling),
              ),
          ],
        ),
      ),
    );
  }
}

/// Título na maior letra que cabe em [height] sem cortar nem partir palavra;
/// abaixo de [minSize] corta com reticências.
class HomePileFitTitle extends StatelessWidget {
  const HomePileFitTitle(
    this.text, {
    super.key,
    required this.height,
    required this.maxSize,
    required this.color,
    this.minSize = 16,
    this.maxLines = 2,
    this.weight = FontWeight.w800,
    this.lineRatio = 1.12,
  });

  final String text;
  final double height;
  final double maxSize;
  final double minSize;
  final int maxLines;
  final Color color;
  final FontWeight weight;
  final double lineRatio;

  TextStyle _style(double size) => homePileText(
    size,
    color,
    weight: weight,
    tracking: -size * 0.047,
    line: size * lineRatio,
  );

  /// `null` quando nem na menor letra cabe inteiro.
  double? _sizeFor(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    final longest = text
        .split(RegExp(r'\s+'))
        .fold('', (a, b) => b.length > a.length ? b : a);
    bool fits(double size) {
      final style = base.merge(_style(size));
      final word = _measure(longest, style, scaler, double.infinity, 1);
      if (word.width > width) return false;
      final all = _measure(text, style, scaler, width, maxLines);
      return !all.overflows && all.height <= height;
    }

    for (var size = maxSize; size >= minSize; size -= 1) {
      if (fits(size)) return size;
    }
    return null;
  }

  ({double width, double height, bool overflows}) _measure(
    String text,
    TextStyle style,
    TextScaler scaler,
    double width,
    int lines,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: lines,
    )..layout(maxWidth: width);
    final result = (
      width: painter.width,
      height: painter.height,
      overflows: painter.didExceedMaxLines,
    );
    painter.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = _sizeFor(context, constraints.maxWidth);
      final style = _style(size ?? minSize);
      final line = MediaQuery.textScalerOf(context).scale(minSize) * lineRatio;
      return Text(
        text,
        maxLines: size != null
            ? maxLines
            : (height / line).floor().clamp(1, maxLines),
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    },
  );
}
