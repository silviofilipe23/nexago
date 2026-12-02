import 'package:flutter/material.dart';

import '../../../../core/brand/nexa_hashtag.dart';
import '../../../../core/deep_link/app_domains.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../arenas/domain/booking_story.dart';
import '../../../arenas/presentation/widgets/booking_story/booking_story_card.dart';
import '../../domain/year_recap.dart';

/// Cores de uma arte da retrospectiva, derivadas do fundo.
@immutable
class YearRecapPalette {
  const YearRecapPalette._({
    required this.theme,
    required this.ink,
    required this.sub,
    required this.accent,
    required this.pill,
    required this.onPill,
  });

  /// [accent] só vale nos fundos escuros; no areia o destaque é a tinta.
  factory YearRecapPalette.of(BookingStoryTheme theme, {Color? accent}) {
    final ink = BookingStoryArtFrame.inkOf(theme);
    final sub = BookingStoryArtFrame.subOf(theme);
    if (theme.isLight) {
      return YearRecapPalette._(
        theme: theme,
        ink: ink,
        sub: sub,
        accent: ink,
        pill: ink,
        onPill: const Color(0xFFE9D3B0),
      );
    }
    if (theme == BookingStoryTheme.ember) {
      return YearRecapPalette._(
        theme: theme,
        ink: ink,
        sub: sub,
        accent: accent ?? ink,
        pill: const Color(0xFF120703),
        onPill: ink,
      );
    }
    final tone = accent ?? AppColors.brand;
    return YearRecapPalette._(
      theme: theme,
      ink: ink,
      sub: sub,
      accent: tone == AppColors.brand ? AppColors.brandHover : tone,
      pill: tone,
      onPill: const Color(0xFF0A0A0A),
    );
  }

  final BookingStoryTheme theme;
  final Color ink;
  final Color sub;
  final Color accent;
  final Color pill;
  final Color onPill;

  bool get light => theme.isLight;

  /// Fundo e borda dos cartões internos.
  Color get cardFill =>
      light ? ink.withValues(alpha: 0.07) : const Color(0xC70B0B0C);
  Color get cardBorder => light
      ? ink.withValues(alpha: 0.14)
      : Colors.white.withValues(alpha: 0.10);
  Color get divider => light
      ? ink.withValues(alpha: 0.18)
      : Colors.white.withValues(alpha: 0.16);
  Color get track => ink.withValues(alpha: light ? 0.28 : 0.3);
}

/// A moldura das artes da retrospectiva: a mesma dos outros stories (marca,
/// selo, rodapé e margens que fogem da interface do Instagram), com o bloco
/// de conteúdo limitado em altura — passou do teto, encolhe em vez de subir
/// por cima da marca.
class YearRecapArt extends StatelessWidget {
  const YearRecapArt({
    super.key,
    required this.year,
    required this.palette,
    required this.children,
    this.footerLead = 'SUA RETROSPECTIVA',
  });

  static const Size size = BookingStoryCard.size;
  static const double _contentWidth = 312;
  static const double _blocksBottom = 124;

  /// Do fim da linha da marca (92 + selo + respiro) até o bloco.
  static const double _maxBlocksHeight = 640 - 92 - 40 - _blocksBottom;

  final int year;
  final YearRecapPalette palette;
  final List<Widget> children;
  final String footerLead;

  @override
  Widget build(BuildContext context) {
    return BookingStoryArtFrame(
      theme: palette.theme,
      pillLabel: 'RETROSPECTIVA $year',
      pillColor: palette.pill,
      pillTextColor: palette.onPill,
      footerLabel: '$footerLead · ${AppDomains.siteHost.toUpperCase()}',
      blocksBottom: _blocksBottom,
      blocks: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: _maxBlocksHeight),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: SizedBox(
              width: _contentWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Hashtag da campanha, igual à do rodapé das artes.
const String kYearRecapHashtag = nexaHashtagStamp;

/// Linha de abertura em mono ("TEMPO EM QUADRA").
class YearRecapKicker extends StatelessWidget {
  const YearRecapKicker(this.text, {super.key, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.mono(
        fontSize: 10,
        fontWeight: FontWeight.w400,
        letterSpacing: 2,
        color: color,
      ),
    );
  }
}

/// Título grande em Sora 800, com teto de linhas.
class YearRecapHeadline extends StatelessWidget {
  const YearRecapHeadline(
    this.text, {
    super.key,
    required this.color,
    this.fontSize = 56,
    this.maxLines = 2,
  });

  final String text;
  final Color color;
  final double fontSize;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: -fontSize * 0.04,
        height: 0.94,
        color: color,
      ),
    );
  }
}

/// O número-herói da tela, com um sufixo opcional ao lado ("186" + "h").
class YearRecapHero extends StatelessWidget {
  const YearRecapHero({
    super.key,
    required this.value,
    required this.color,
    this.fontSize = 160,
    this.suffix,
  });

  final String value;
  final Color color;
  final double fontSize;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    final trailing = suffix;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppTypography.soraRegular(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -fontSize * 0.065,
              height: 0.86,
              color: color,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            Padding(
              padding: EdgeInsets.only(top: fontSize * 0.08),
              child: trailing,
            ),
          ],
        ],
      ),
    );
  }
}

/// Parágrafo de apoio.
class YearRecapBody extends StatelessWidget {
  const YearRecapBody(this.text, {super.key, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.4,
        color: color,
      ),
    );
  }
}

/// Etiqueta arredondada. [filled] pinta o fundo com [color].
class YearRecapChip extends StatelessWidget {
  const YearRecapChip(
    this.label, {
    super.key,
    required this.color,
    this.filled = false,
    this.onFilled = const Color(0xFF0A0A0A),
  });

  final String label;
  final Color color;
  final bool filled;
  final Color onFilled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: filled ? 1 : 0.28)),
      ),
      child: Text(
        label,
        style: AppTypography.mono(
          fontSize: 8.5,
          fontWeight: filled ? FontWeight.w800 : FontWeight.w400,
          letterSpacing: 1.1,
          height: 1,
          color: filled ? onFilled : color,
        ),
      ),
    );
  }
}

/// Cartão interno com borda fina.
class YearRecapCard extends StatelessWidget {
  const YearRecapCard({
    super.key,
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final YearRecapPalette palette;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: palette.cardFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.cardBorder),
      ),
      child: child,
    );
  }
}

/// Valor em mono com a legenda embaixo ("82" / "SETS VENCIDOS").
class YearRecapStat extends StatelessWidget {
  const YearRecapStat({
    super.key,
    required this.value,
    required this.label,
    required this.palette,
    this.valueColor,
    this.labelColor,
    this.fontSize = 24,
  });

  final String value;
  final String label;
  final YearRecapPalette palette;
  final Color? valueColor;
  final Color? labelColor;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppTypography.mono(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -fontSize * 0.04,
              height: 1,
              color: valueColor ?? palette.ink,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.mono(
            fontSize: 7.5,
            fontWeight: FontWeight.w400,
            letterSpacing: 1.3,
            height: 1,
            color: labelColor ?? palette.sub,
          ),
        ),
      ],
    );
  }
}

/// Linha "RÓTULO ........ valor" dos cartões de lista.
class YearRecapRow extends StatelessWidget {
  const YearRecapRow({
    super.key,
    required this.label,
    required this.value,
    required this.palette,
    this.last = false,
  });

  final String label;
  final Widget value;
  final YearRecapPalette palette;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border:
            last ? null : Border(bottom: BorderSide(color: palette.cardBorder)),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: AppTypography.mono(
              fontSize: 8,
              fontWeight: FontWeight.w400,
              letterSpacing: 1.3,
              color: palette.sub,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(alignment: Alignment.centerRight, child: value),
          ),
        ],
      ),
    );
  }
}

/// Texto de valor das linhas de lista.
TextStyle yearRecapRowValueStyle(Color color, {bool strong = true}) {
  return AppTypography.soraRegular(
    fontSize: 13,
    fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
    letterSpacing: -0.3,
    color: color,
  );
}

/// Barras verticais com rótulo embaixo (meses, dias da semana); a maior
/// barra sai na cor de destaque.
class YearRecapBars extends StatelessWidget {
  const YearRecapBars({
    super.key,
    required this.values,
    required this.labels,
    required this.palette,
    this.barHeight = 34,
    this.gap = 5,
  });

  final List<int> values;
  final List<String> labels;
  final YearRecapPalette palette;
  final double barHeight;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final max = values.fold<int>(0, (a, b) => b > a ? b : a);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  // Barra mínima: mês sem jogo ainda marca presença no eixo.
                  height: max == 0 ? 2 : 2 + (barHeight - 2) * values[i] / max,
                  decoration: BoxDecoration(
                    color: max > 0 && values[i] == max
                        ? palette.accent
                        : palette.track,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  labels[i],
                  style: AppTypography.mono(
                    fontSize: 7.5,
                    fontWeight: max > 0 && values[i] == max
                        ? FontWeight.w800
                        : FontWeight.w400,
                    height: 1,
                    color: palette.sub,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Barra horizontal de 0 a 100.
class YearRecapMeter extends StatelessWidget {
  const YearRecapMeter({
    super.key,
    required this.percent,
    required this.color,
    required this.track,
    this.height = 8,
  });

  final int percent;
  final Color color;
  final Color track;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: track),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: percent.clamp(0, 100) / 100,
              child: ColoredBox(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// Foto redonda com aro branco (iniciais quando não há foto).
class YearRecapAvatar extends StatelessWidget {
  const YearRecapAvatar({
    super.key,
    required this.person,
    required this.size,
    this.hueIndex = 0,
  });

  final YearRecapPerson person;
  final double size;
  final int hueIndex;

  @override
  Widget build(BuildContext context) {
    return BookingStoryAvatar(
      person: BookingStoryPerson(
        firstName: yearRecapFirstName(person.name),
        initials: yearRecapInitials(person.name),
        avatarUrl: person.photoUrl,
      ),
      size: size,
      hue: BookingStoryAvatar.hues[hueIndex % BookingStoryAvatar.hues.length],
      borderColor: Colors.white,
    );
  }
}

String yearRecapFirstName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.isEmpty || parts.first.isEmpty ? 'Atleta' : parts.first;
}

/// Até duas iniciais: primeiro e último nome.
String yearRecapInitials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  if (parts.length == 1) return first.toUpperCase();
  return '$first${parts.last.characters.first}'.toUpperCase();
}

/// Nome em até duas linhas para a arte: "Bia\nRocha".
String yearRecapStackedName(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.length < 2) return name.trim();
  return '${parts.first}\n${parts.sublist(1).join(' ')}';
}
