import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_radii.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import 'consent_look.dart';
import 'consent_marked_row.dart';
import 'consent_pressable.dart';

const String _title = 'Quero receber avisos de novos torneios';
const String _body = 'Comunicações de marketing. Pode desativar quando quiser.';

/// O opt-in de marketing: separado dos dois aceites, só com contorno e com
/// interruptor, porque é opcional e vale para a plataforma, não para o evento.
class ConsentMarketingTile extends StatelessWidget {
  const ConsentMarketingTile({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  static const double _minHeight = 92;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final quiet = ConsentLook.quiet(colors);
    return ConsentPressable(
      label: '$_title. Opcional. $_body',
      toggled: value,
      enabled: enabled,
      radius: ConsentLook.cardRadius,
      onTap: () => onChanged(!value),
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(ConsentLook.cardRadius),
          border: Border.all(color: colors.onSurface.withValues(alpha: 0.16)),
        ),
        alignment: Alignment.center,
        child: ConsentMarkedRow(
          padding: const EdgeInsets.fromLTRB(19, 9, 11, 9),
          captionGap: 5,
          caption: value ? 'LIGADO' : 'DESLIGADO',
          captionColor: value ? colors.win : quiet,
          mark: _ConsentSwitch(value: value),
          text: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  text: '$_title  ',
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: _OptionalChip(colors: colors),
                    ),
                  ],
                ),
                style: SumulaType.sora(
                  14,
                  line: 19,
                  weight: FontWeight.w600,
                  spacing: -0.3,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(_body, style: SumulaType.sora(12, line: 16, color: quiet)),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionalChip extends StatelessWidget {
  const _OptionalChip({required this.colors});

  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: colors.onSurface.withValues(alpha: 0.26)),
    ),
    // O texto em volta já aplicou a escala do sistema à caixa.
    child: Text(
      'OPCIONAL',
      textScaler: TextScaler.noScaling,
      style: SumulaType.mono(
        10,
        line: 14,
        spacing: 0.4,
        color: ConsentLook.quiet(colors),
      ),
    ),
  );
}

/// Só o desenho: quem alterna e fala com o leitor de tela é o cartão.
class _ConsentSwitch extends StatelessWidget {
  const _ConsentSwitch({required this.value});

  final bool value;

  static const double _knob = 24;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final duration = ConsentLook.motion(context, ConsentLook.swap);
    return AnimatedContainer(
      duration: duration,
      curve: ConsentLook.curve,
      width: ConsentLook.markSize,
      height: 32,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        borderRadius: AppRadii.pillAll,
        color: value ? colors.win : colors.onSurface.withValues(alpha: 0.06),
        border: Border.all(
          width: 1.5,
          color: value ? colors.win : colors.onSurface.withValues(alpha: 0.55),
        ),
      ),
      child: AnimatedAlign(
        duration: duration,
        curve: ConsentLook.curve,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: AnimatedContainer(
          duration: duration,
          width: _knob,
          height: _knob,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: value ? colors.canvas : ConsentLook.glyph(colors),
          ),
        ),
      ),
    );
  }
}
