import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arena/domain/aulas/arena_class_logic.dart'
    show arenaClassDateKeyWeekday;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/class_trial_sheet.dart';
import '../palco/palco_glyph.dart';
import '../palco/palco_look.dart';
import 'trial_button.dart';
import 'trial_sheet_look.dart';

/// Folha baixa: nenhuma aula com vaga na janela.
class TrialEmptyBody extends StatelessWidget {
  const TrialEmptyBody({
    super.key,
    required this.today,
    required this.tone,
    required this.onContact,
    this.notice,
  });

  final String today;
  final Color tone;

  /// `null` sem telefone.
  final VoidCallback? onContact;

  /// O erro que esvaziou a lista, quando foi o caso.
  final Widget? notice;

  @override
  Widget build(BuildContext context) => _MessageBody(
        key: const Key('class-trial-empty'),
        top: _WindowTicks(today: today),
        title: 'Nenhuma aula com vaga nas próximas semanas.',
        text: 'Fale com o local para combinar outro horário.',
        notice: notice,
        buttons: [
          if (onContact != null)
            _contact(kind: TrialButtonKind.tone, tone: tone, onTap: onContact!),
        ],
      );
}

/// Folha baixa: não deu para buscar os horários.
class TrialLoadErrorBody extends StatelessWidget {
  const TrialLoadErrorBody({
    super.key,
    required this.message,
    required this.retrying,
    required this.onRetry,
    required this.onContact,
  });

  final String message;
  final bool retrying;
  final VoidCallback onRetry;

  /// `null` sem telefone.
  final VoidCallback? onContact;

  @override
  Widget build(BuildContext context) => _MessageBody(
        title: message,
        buttons: [
          TrialButton(
            key: const Key('class-trial-retry'),
            label: retrying ? 'Carregando' : 'Tentar de novo',
            kind: TrialButtonKind.main,
            busy: retrying,
            onTap: onRetry,
          ),
          if (onContact != null)
            _contact(kind: TrialButtonKind.quiet, onTap: onContact!),
        ],
      );
}

Widget _contact({
  required TrialButtonKind kind,
  required VoidCallback onTap,
  Color? tone,
}) =>
    TrialButton(
      key: const Key('class-trial-contact'),
      label: 'Falar pelo WhatsApp',
      kind: kind,
      tone: tone,
      icon: PalcoGlyph.chat,
      onTap: onTap,
    );

class _MessageBody extends StatelessWidget {
  const _MessageBody({
    super.key,
    required this.title,
    required this.buttons,
    this.text,
    this.top,
    this.notice,
  });

  final String title;
  final String? text;
  final Widget? top;
  final Widget? notice;
  final List<Widget> buttons;

  static const double _inset = 12;
  static const double _aboveTitle = 20;
  static const double _aboveButtons = 28;
  static const double _betweenButtons = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final bottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      TrialSheetLook.minBottom,
    );
    final top = this.top;
    final text = this.text;
    final notice = this.notice;
    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(
        TrialSheetLook.gutter,
        top == null ? 0 : _inset,
        TrialSheetLook.gutter,
        bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) ...[
            notice,
            const SizedBox(height: _aboveTitle),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TrialSheetLook.textInset - TrialSheetLook.gutter,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (top != null) ...[
                  top,
                  const SizedBox(height: _aboveTitle),
                ],
                Semantics(
                  liveRegion: true,
                  child: Text(
                    title,
                    style: SumulaType.sora(
                      20,
                      line: 27,
                      weight: FontWeight.w700,
                      spacing: -0.6,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (text != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    text,
                    style: SumulaType.sora(
                      14,
                      line: 21,
                      spacing: -0.2,
                      color: PalcoLook.support(colors),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (buttons.isNotEmpty) const SizedBox(height: _aboveButtons),
          for (final (i, button) in buttons.indexed) ...[
            if (i > 0) const SizedBox(height: _betweenButtons),
            button,
          ],
        ],
      ),
    );
  }
}

/// Os dias da janela em riscos, a segunda-feira mais alta: até onde se olhou.
class _WindowTicks extends StatelessWidget {
  const _WindowTicks({required this.today});

  final String today;

  static const double _width = 4;
  static const double _tall = 28;
  static const double _short = 16;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final style = SumulaType.sora(12, line: 18, color: PalcoLook.quiet(colors));
    return ExcludeSemantics(
      child: Column(
        children: [
          SizedBox(
            height: _tall,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final date in trialWindowDates(today))
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.onSurface.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(_width),
                    ),
                    child: SizedBox(
                      width: _width,
                      height: arenaClassDateKeyWeekday(date) == DateTime.monday
                          ? _tall
                          : _short,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text('Hoje', style: style)),
              Flexible(child: Text(trialWindowEndLabel(today), style: style)),
            ],
          ),
        ],
      ),
    );
  }
}
