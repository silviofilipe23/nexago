import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../tournaments/presentation/widgets/groups_deck/groups_deck_atoms.dart'
    show GroupsDeckTextScale;
import '../../../domain/agenda/agenda_pass_logic.dart';
import 'agenda_pass_card_day_line.dart';
import 'agenda_pass_card_footer.dart';
import 'agenda_pass_card_paper.dart';
import 'agenda_pass_card_parts.dart';
import 'agenda_pass_palette.dart';

/// Acima disto o passe não cresce mais: é uma peça de altura fixa, e o
/// detalhe do compromisso repete tudo em texto corrido.
const kAgendaPassMaxTextScale = 1.3;

/// Escala de texto das peças do passe. Desenhado e aprovado nos tamanhos
/// finais: fora da redução de 90% do app; a fonte do sistema vale.
class AgendaPassTextScale extends StatelessWidget {
  const AgendaPassTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => GroupsDeckTextScale(
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: kAgendaPassMaxTextScale,
      child: child,
    ),
  );
}

/// O que está escrito num passe, emitido ou em branco.
class AgendaPassFaceData {
  const AgendaPassFaceData({
    required this.icon,
    required this.kindLabel,
    required this.whenLabel,
    required this.title,
    required this.hero,
    required this.fields,
    required this.footer,
    this.subtitle = '',
    this.dayLine,
    this.noteIcon,
    this.isLive = false,
  });

  final IconData icon;
  final String kindLabel;
  final String whenLabel;
  final String title;
  final String subtitle;
  final AgendaPassHero hero;
  final AgendaPassDayLine? dayLine;
  final List<AgendaPassFieldSpec> fields;
  final AgendaPassFooter footer;
  final IconData? noteIcon;
  final bool isLive;
}

/// A face do passe, na altura e na largura que o pai der. Quando falta
/// altura, sai primeiro a linha do dia, depois o rodapé, depois o subtítulo:
/// o número grande e os campos ficam.
class AgendaPassFace extends StatelessWidget {
  const AgendaPassFace({super.key, required this.data, required this.palette});

  final AgendaPassFaceData data;
  final AgendaPassPalette palette;

  @override
  Widget build(BuildContext context) => AgendaPassTextScale(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final title = _TitleFit.measure(
          data.title,
          maxWidth: constraints.maxWidth - _Fit.side * 2,
          scaler: scaler,
        );
        final fit = _Fit.of(
          data,
          height: constraints.maxHeight,
          textFactor: scaler.scale(14) / 14,
          titleHeight: title.height,
        );
        return AgendaPassPaper(
          palette: palette,
          stubHeight: fit.stubHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _Fit.side),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._top(title, fit),
                Expanded(
                  child: AgendaPassHeroView(hero: data.hero, palette: palette),
                ),
                if (fit.dayLine)
                  _dayLine(fit)
                else
                  const SizedBox(height: _Fit.heroGap),
                const SizedBox(height: _Fit.tear),
                SizedBox(height: fit.stubHeight, child: _stub(fit)),
              ],
            ),
          ),
        );
      },
    ),
  );

  List<Widget> _top(_TitleFit title, _Fit fit) => [
    const SizedBox(height: _Fit.topPad),
    SizedBox(
      height: fit.headerHeight,
      child: AgendaPassHeaderRow(
        palette: palette,
        icon: data.icon,
        kindLabel: data.kindLabel,
        whenLabel: data.whenLabel,
        isLive: data.isLive,
      ),
    ),
    const SizedBox(height: _Fit.titleGap),
    SizedBox(
      height: title.height,
      child: Text(
        data.title,
        maxLines: title.lines,
        overflow: TextOverflow.ellipsis,
        style: title.style.copyWith(color: palette.ink),
      ),
    ),
    if (fit.subtitle)
      SizedBox(
        height: fit.subtitleHeight,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            data.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.secondary,
              letterSpacing: -0.25,
              height: 1.3,
            ),
          ),
        ),
      ),
  ];

  Widget _dayLine(_Fit fit) {
    final line = data.dayLine;
    if (line == null) return const SizedBox.shrink();
    return Container(
      height: fit.dayLineHeight,
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: AgendaPassDayLineView(line: line, palette: palette),
    );
  }

  Widget _stub(_Fit fit) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: _Fit.stubTop),
      SizedBox(
        height: fit.fieldsHeight,
        child: AgendaPassFieldsRow(fields: data.fields, palette: palette),
      ),
      if (fit.footer) ...[
        const SizedBox(height: _Fit.footerGap),
        SizedBox(
          height: _Fit.footerHeight,
          child: AgendaPassFooterRow(
            footer: data.footer,
            palette: palette,
            noteIcon: data.noteIcon,
          ),
        ),
      ],
    ],
  );
}

/// Quanto cada pedaço ocupa e quais cabem na altura dada.
class _Fit {
  const _Fit._({
    required this.textFactor,
    required this.dayLine,
    required this.footer,
    required this.subtitle,
  });

  factory _Fit.of(
    AgendaPassFaceData data, {
    required double height,
    required double textFactor,
    required double titleHeight,
  }) {
    _Fit fit({
      required bool dayLine,
      required bool footer,
      required bool subtitle,
    }) => _Fit._(
      textFactor: textFactor,
      dayLine: dayLine && data.dayLine != null,
      footer: footer,
      subtitle: subtitle,
    );
    bool fits(_Fit option, double title) =>
        height - title - option._fixedHeight >=
        _minNumber + _eyebrowGap + _eyebrow * textFactor;

    // O rodapé sai pela altura do passe, não pelo texto dele: passes vizinhos
    // têm de ter o picote na mesma altura.
    final typical = fit(dayLine: false, footer: true, subtitle: true);
    final footer = fits(typical, _typicalTitle * textFactor);
    final subtitle = data.subtitle.isNotEmpty;
    final full = fit(dayLine: true, footer: footer, subtitle: subtitle);
    if (footer && fits(full, titleHeight)) return full;
    final short = fit(dayLine: false, footer: footer, subtitle: subtitle);
    if (fits(short, titleHeight)) return short;
    return fit(dayLine: false, footer: footer, subtitle: false);
  }

  static const side = 16.0;
  static const topPad = 14.0;
  static const titleGap = 12.0;
  static const tear = 2.0;
  static const stubTop = 12.0;
  static const footerGap = 7.0;
  static const footerHeight = 30.0;
  static const _stubBottom = 14.0;
  static const _eyebrow = 14.0;
  static const _eyebrowGap = 8.0;

  /// Menor altura em que o número ainda manda no passe.
  static const _minNumber = 50.0;
  static const _typicalTitle = 30.0;

  /// Sem a linha do dia, a folga entre o número e o picote.
  static const heroGap = 8.0;

  final double textFactor;
  final bool dayLine;
  final bool footer;
  final bool subtitle;

  double get headerHeight => math.max(24, 20 * textFactor);
  double get subtitleHeight => 22 * textFactor;
  double get dayLineHeight => 4 + 18 + 16 * textFactor + 10;
  double get fieldsHeight => 34 * textFactor;
  double get stubHeight =>
      stubTop +
      fieldsHeight +
      (footer ? footerGap + footerHeight : 0) +
      _stubBottom;

  double get _fixedHeight =>
      topPad +
      headerHeight +
      titleGap +
      (subtitle ? subtitleHeight : 0) +
      (dayLine ? dayLineHeight : heroGap) +
      tear +
      stubHeight;
}

/// O maior corpo em que o título cabe numa linha; não cabendo em nenhum, o
/// menor em duas linhas.
class _TitleFit {
  const _TitleFit._({
    required this.style,
    required this.lines,
    required this.height,
  });

  factory _TitleFit.measure(
    String title, {
    required double maxWidth,
    required TextScaler scaler,
  }) {
    for (final size in _sizes) {
      final painter = TextPainter(
        text: TextSpan(text: title, style: _style(size, _lineHeight)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final fits = painter.width <= maxWidth;
      painter.dispose();
      if (fits) {
        return _TitleFit._(
          style: _style(size, _lineHeight),
          lines: 1,
          height: scaler.scale(size) * _lineHeight / size,
        );
      }
    }
    final size = _sizes.last;
    return _TitleFit._(
      style: _style(size, _twoLinesHeight),
      lines: 2,
      height: scaler.scale(size) * _twoLinesHeight / size * 2,
    );
  }

  static const _sizes = [27.0, 24.0, 21.5, 19.5];
  static const _lineHeight = 30.0;
  static const _twoLinesHeight = 24.0;

  static TextStyle _style(double size, double lineHeight) =>
      AppTypography.soraRegular(
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: size * -0.036,
        height: lineHeight / size,
      );

  final TextStyle style;
  final int lines;
  final double height;
}
