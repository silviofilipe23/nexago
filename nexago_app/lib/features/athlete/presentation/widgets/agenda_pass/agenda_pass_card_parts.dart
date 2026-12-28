import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../tournaments/presentation/widgets/league_season/season_pulse.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import 'agenda_pass_palette.dart';

/// Linha que ocupa a largura toda e, se o texto não couber (fonte grande,
/// aparelho estreito), encolhe inteira em vez de cortar.
class AgendaPassFitRow extends StatelessWidget {
  const AgendaPassFitRow({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  /// Folga mínima entre as pontas.
  static const gap = 10.0;

  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: constraints.maxWidth),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: crossAxisAlignment,
          children: children,
        ),
      ),
    ),
  );
}

/// Tipo e ícone à esquerda (com "AO VIVO" quando rola), quando à direita.
class AgendaPassHeaderRow extends StatelessWidget {
  const AgendaPassHeaderRow({
    super.key,
    required this.palette,
    required this.icon,
    required this.kindLabel,
    required this.whenLabel,
    required this.isLive,
  });

  final AgendaPassPalette palette;
  final IconData icon;
  final String kindLabel;
  final String whenLabel;
  final bool isLive;

  @override
  Widget build(BuildContext context) {
    TextStyle style(FontWeight weight, Color color) =>
        AppTypography.soraRegular(
          fontSize: 14,
          fontWeight: weight,
          color: color,
          letterSpacing: -0.25,
          height: 1.3,
        );
    return AgendaPassFitRow(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: palette.accent),
            const SizedBox(width: 7),
            Text(kindLabel, style: style(FontWeight.w700, palette.ink)),
            if (isLive) const _LivePill(),
            const SizedBox(width: AgendaPassFitRow.gap),
          ],
        ),
        Text(whenLabel, style: style(FontWeight.w600, palette.secondary)),
      ],
    );
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill();

  @override
  Widget build(BuildContext context) => Container(
    height: 24,
    margin: const EdgeInsets.only(left: 10),
    padding: const EdgeInsets.symmetric(horizontal: 9),
    decoration: BoxDecoration(
      color: const Color(0xFF0A0A0A),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SeasonPulse(
          active: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.live,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(dimension: 7),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          'AO VIVO',
          // A pílula tem altura fixa; o texto já é curto e em caixa alta.
          textScaler: TextScaler.noScaling,
          style: AppTypography.mono(
            fontSize: 11,
            color: AppColors.onSurface,
            letterSpacing: 0.4,
          ),
        ),
      ],
    ),
  );
}

/// O número gigante e a linha de cima. Encolhe até caber; nunca estoura.
class AgendaPassHeroView extends StatelessWidget {
  const AgendaPassHeroView({
    super.key,
    required this.hero,
    required this.palette,
  });

  /// "18:30" é mais largo que "1h40".
  static const _numberSize = 110.0;
  static const _longNumberSize = 98.0;
  static const _numberHeight = 80.0;
  static const _wordSize = 66.0;
  static const _wordHeight = 64.0;

  final AgendaPassHero hero;
  final AgendaPassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            hero.eyebrow,
            maxLines: 1,
            style: AppTypography.mono(
              fontSize: 11,
              color: palette.secondary,
              letterSpacing: 0.66,
              height: 14 / 11,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: hero.isWord ? _word() : _number(),
          ),
        ),
      ],
    );
  }

  /// Entrelinha dividida por igual: o topo do algarismo encosta no topo da
  /// caixa e a base, no pé, como no desenho.
  Widget _big(String text, TextStyle style, {required double shift}) =>
      Transform.translate(
        offset: Offset(shift, 0),
        child: Text(
          text,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: style.copyWith(
            leadingDistribution: TextLeadingDistribution.even,
          ),
        ),
      );

  Widget _word() => _big(
    hero.value,
    AppTypography.soraRegular(
      fontSize: _wordSize,
      fontWeight: FontWeight.w800,
      color: palette.accent,
      letterSpacing: _wordSize * -0.055,
      height: _wordHeight / _wordSize,
    ),
    shift: -1,
  );

  Widget _number() {
    final size = hero.value.length > 4 ? _longNumberSize : _numberSize;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        _big(
          hero.value,
          AppTypography.mono(
            fontSize: size,
            fontWeight: FontWeight.w800,
            color: palette.accent,
            letterSpacing: size * -0.085,
            height: _numberHeight / size,
          ),
          shift: -1,
        ),
        if (hero.unit.isNotEmpty)
          _big(
            hero.unit,
            AppTypography.soraRegular(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: palette.accent,
              letterSpacing: -1,
              height: 28 / 26,
            ),
            shift: 2,
          ),
      ],
    );
  }
}

/// Um campo do canhoto; sem valor ([blankWidth]), a tarja do passe em branco.
class AgendaPassFieldSpec {
  const AgendaPassFieldSpec(this.label, this.value) : blankWidth = null;
  const AgendaPassFieldSpec.blank(this.label, double this.blankWidth)
    : value = '';

  final String label;
  final String value;
  final double? blankWidth;
}

class AgendaPassFieldsRow extends StatelessWidget {
  const AgendaPassFieldsRow({
    super.key,
    required this.fields,
    required this.palette,
  });

  /// Nome comprido (professor, quadra) corta em vez de miudar a linha toda.
  /// O primeiro campo é o horário: esse nunca corta.
  static const _maxShareOfThree = 0.44;
  static const _maxShareOfTwo = 0.6;

  final List<AgendaPassFieldSpec> fields;
  final AgendaPassPalette palette;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => AgendaPassFitRow(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, field) in fields.indexed)
          Padding(
            padding: EdgeInsets.only(
              left: index == 0 ? 0 : AgendaPassFitRow.gap,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: index == 0
                    ? constraints.maxWidth
                    : constraints.maxWidth *
                          (fields.length < 3
                              ? _maxShareOfTwo
                              : _maxShareOfThree),
              ),
              child: _Field(field: field, palette: palette),
            ),
          ),
      ],
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field({required this.field, required this.palette});

  final AgendaPassFieldSpec field;
  final AgendaPassPalette palette;

  @override
  Widget build(BuildContext context) {
    final blankWidth = field.blankWidth;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          field.label,
          maxLines: 1,
          style: AppTypography.mono(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: palette.secondary,
            letterSpacing: 0.2,
            height: 14 / 11,
          ),
        ),
        if (blankWidth != null)
          Container(
            width: blankWidth,
            height: 9,
            margin: const EdgeInsets.only(top: 6, bottom: 5),
            decoration: BoxDecoration(
              color: palette.perforation,
              borderRadius: BorderRadius.circular(5),
            ),
          )
        else
          Text(
            field.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 15,
              color: palette.ink,
              letterSpacing: -0.3,
              height: 20 / 15,
            ),
          ),
      ],
    );
  }
}
