import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_sheet_labels.dart';
import 'agenda_sheet_tone.dart';

const _rowMinHeight = 62.0;
const _timeFontSize = 14.0;

/// Abaixo desta largura, ou com a fonte do celular aumentada, o estado e o
/// botão descem para a linha de baixo: ao lado eles comeriam o título.
const _stackedMaxWidth = 350.0;
const _stackedMinTextScale = 1.05;

/// Uma linha da agenda inteira: horário, tipo, título, subtítulo e, à
/// direita, o estado ou um botão.
class AgendaSheetRow extends StatelessWidget {
  const AgendaSheetRow({
    super.key,
    required this.item,
    required this.tab,
    required this.now,
    required this.onTap,
    required this.onAction,
  });

  final AthleteAgendaItem item;
  final AthleteAgendaTimeTab tab;
  final DateTime now;
  final VoidCallback onTap;
  final ValueChanged<AgendaPassActionKind> onAction;

  @override
  Widget build(BuildContext context) {
    final action = agendaSheetRowAction(item, tab: tab, now: now);
    final status = action == null ? agendaSheetStatus(item, now: now) : null;
    final scale =
        MediaQuery.textScalerOf(context).scale(_timeFontSize) / _timeFontSize;
    final stacked =
        scale > _stackedMinTextScale ||
        MediaQuery.sizeOf(context).width < _stackedMaxWidth;
    final button = action == null
        ? null
        : _RowActionButton(
            label: action.label,
            isPrimary: action.kind == AgendaPassActionKind.pay,
            semanticLabel: '${action.label}, ${item.title}',
            onPressed: () => onAction(action.kind),
          );

    return Semantics(
      container: true,
      button: true,
      label: agendaSheetSpokenRow(item, now: now, status: status?.label),
      onTapHint: tab == AthleteAgendaTimeTab.upcoming
          ? 'Trazer para a frente'
          : 'Abrir detalhe',
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _rowMinHeight),
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: button != null && !stacked ? 14 : 20,
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: _TimeColumn(item: item, tab: tab),
                ),
                const SizedBox(width: 12),
                AgendaSheetKindTile(
                  kind: item.kind,
                  size: 38,
                  isMuted: item.isCanceled,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _RowText(
                    item: item,
                    // Com o botão ao lado, só cabe o tipo e a hora.
                    subtitle: agendaSheetSubtitle(
                      item,
                      tab: tab,
                      short:
                          button != null &&
                          !stacked &&
                          tab == AthleteAgendaTimeTab.past,
                    ),
                    status: status,
                    stacked: stacked,
                    button: stacked ? button : null,
                  ),
                ),
                if (button != null && !stacked) ...[
                  const SizedBox(width: 8),
                  button,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeColumn extends StatelessWidget {
  const _TimeColumn({required this.item, required this.tab});

  final AthleteAgendaItem item;
  final AthleteAgendaTimeTab tab;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final time = agendaSheetTimeColumn(item, tab: tab);
    // Cinco dígitos da mono (0,6 em cada) e uma folga, para "19:00" não
    // quebrar com a fonte aumentada.
    final fitted =
        MediaQuery.textScalerOf(context).scale(_timeFontSize) * 3 + 2;
    return SizedBox(
      width: fitted > 42 ? fitted : 42,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            time.top,
            maxLines: 1,
            softWrap: false,
            style: AppTypography.mono(
              fontSize: _timeFontSize,
              letterSpacing: -0.3,
              height: 18 / 14,
              color: tones.ink,
            ),
          ),
          if (time.bottom.isNotEmpty)
            Text(
              time.bottom,
              maxLines: 1,
              softWrap: false,
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 15 / 12,
                color: tones.secondary,
              ),
            ),
        ],
      ),
    );
  }
}

class _RowText extends StatelessWidget {
  const _RowText({
    required this.item,
    required this.subtitle,
    required this.status,
    required this.stacked,
    required this.button,
  });

  final AthleteAgendaItem item;
  final String subtitle;
  final AgendaSheetStatus? status;
  final bool stacked;

  /// Só no arranjo empilhado; ao lado, o botão fica fora do texto.
  final Widget? button;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final status = this.status;
    final subtitleText = Text(
      subtitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _supportStyle(tones.secondary, FontWeight.w500),
    );
    final statusText = status == null
        ? null
        : Text(
            status.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _supportStyle(
              tones.status(status.tone, item.kind),
              FontWeight.w700,
            ),
          );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: stacked ? 8 : 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Text(
              item.title,
              maxLines: stacked ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTypography.soraRegular(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    height: 20 / 15,
                    color: item.isCanceled ? tones.secondary : tones.ink,
                  ).copyWith(
                    decoration: item.isCanceled
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: tones.secondary,
                  ),
            ),
          ),
          ExcludeSemantics(
            child: stacked || statusText == null
                ? subtitleText
                : Row(
                    children: [
                      Expanded(child: subtitleText),
                      const SizedBox(width: 10),
                      statusText,
                    ],
                  ),
          ),
          if (stacked && statusText != null)
            ExcludeSemantics(child: statusText),
          ?button,
        ],
      ),
    );
  }

  TextStyle _supportStyle(Color color, FontWeight weight) =>
      AppTypography.soraRegular(
        fontSize: 12.5,
        fontWeight: weight,
        letterSpacing: -0.25,
        height: 17 / 12.5,
        color: color,
      );
}

/// Pílula de 34 de altura num alvo de 44. A de pagar é a laranja da marca; a
/// de lançar placar é discreta, porque o Histórico pode ter várias.
class _RowActionButton extends StatelessWidget {
  const _RowActionButton({
    required this.label,
    required this.isPrimary,
    required this.semanticLabel,
    required this.onPressed,
  });

  final String label;
  final bool isPrimary;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onPressed,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Ink(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: isPrimary ? AppColors.brand : tones.raised,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                child: ExcludeSemantics(
                  child: Text(
                    label,
                    maxLines: 1,
                    style: AppTypography.soraRegular(
                      fontSize: 13.5,
                      letterSpacing: -0.35,
                      height: 18 / 13.5,
                      color: isPrimary ? AppColors.black : tones.ink,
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
