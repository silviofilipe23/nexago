import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType, sumulaTextWidth;
import '../../../domain/class_trial_sheet.dart';
import '../imersiva/class_look.dart';
import '../palco/palco_dock_glass.dart';
import '../palco/palco_glyph.dart';
import '../palco/palco_look.dart';
import '../palco/palco_text.dart';
import 'trial_button.dart';
import 'trial_sheet_look.dart';

/// Pé da folha enquanto se escolhe: a aula e o botão que a agenda. Quando os
/// dois não cabem lado a lado, o botão desce e a doca fica mais alta.
class TrialDock extends StatelessWidget {
  const TrialDock({
    super.key,
    required this.state,
    required this.tone,
    required this.onAction,
  });

  final TrialDockState state;
  final ClassOriginTone tone;
  final VoidCallback onAction;

  static const Key _submit = Key('class-trial-submit');
  static const double _minHeight = 72;
  static const double _inset = 8;
  static const double _textInset = 18;
  static const double _gap = 10;
  static const double _titleShrink = 0.85;

  static TextStyle _titleStyle(Color? color) => SumulaType.sora(
        16,
        line: 22,
        weight: FontWeight.w800,
        spacing: -0.5,
        color: color,
      );

  static TextStyle _subtitleStyle(Color color) => SumulaType.sora(
        12,
        line: 17,
        weight: FontWeight.w600,
        spacing: -0.25,
        color: color,
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final button = TrialButton(
      key: _submit,
      label: state.actionLabel,
      semanticLabel: state.semanticLabel,
      kind: TrialButtonKind.tone,
      tone: tone.base,
      icon: state.viaWhatsApp ? PalcoGlyph.chat : PalcoGlyph.calendar,
      busy: state.saving,
      size: TrialButtonSize.dock,
      onTap: state.enabled ? onAction : null,
    );
    return PalcoDockGlass(
      solid: TrialSheetLook.dock(colors),
      child: MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TrialSheetLook.fixedScaler(context)),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final room = constraints.maxWidth - _textInset - _gap - _inset;
            final buttonWidth = math.max(
              TrialButtonSize.dock.minWidth,
              button.widthIn(context),
            );
            final least = _titleShrink *
                sumulaTextWidth(
                  context,
                  TextSpan(text: state.title, style: _titleStyle(null)),
                );
            return room - buttonWidth >= least
                ? _inline(colors, button)
                : _stacked(colors, button);
          },
        ),
      ),
    );
  }

  Widget _inline(AppThemeColors colors, Widget button) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: Padding(
          padding:
              const EdgeInsets.fromLTRB(_textInset, _inset, _inset, _inset),
          child: Row(
            children: [
              Expanded(child: _texts(colors)),
              const SizedBox(width: _gap),
              button,
            ],
          ),
        ),
      );

  Widget _stacked(AppThemeColors colors, Widget button) => Padding(
        padding: const EdgeInsets.all(_inset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(_gap, 4, _gap, _inset),
              child: _texts(colors),
            ),
            button,
          ],
        ),
      );

  Widget _texts(AppThemeColors colors) => Semantics(
        container: true,
        liveRegion: true,
        label: '${state.title}. ${state.subtitle}',
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PalcoFitText(state.title, style: _titleStyle(colors.onSurface)),
            // Sem aula escolhida é uma frase, e quebra em vez de encolher.
            if (state.nothingChosen)
              Text(
                state.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _subtitleStyle(PalcoLook.support(colors)),
              )
            else
              PalcoFitText(
                state.subtitle,
                style: _subtitleStyle(PalcoLook.support(colors)),
              ),
          ],
        ),
      );
}
