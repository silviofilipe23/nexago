import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_sheet_labels.dart';
import 'agenda_sheet_tone.dart';

const _topGap = 17.0;
const _middleGap = 5.0;
const _bottomGap = 10.0;
const _tileSize = 36.0;
const _chevronSize = 18.0;

const _labelSize = 13.0;
const _labelLine = 18.0;
const _titleSize = 15.0;
const _titleLine = 19.0;
const _hintSize = 12.5;
const _hintLine = 17.0;

/// Altura do que a folha fechada precisa mostrar (alça, "Depois" e a linha),
/// com a fonte do aparelho. A página soma a folga da barra de abas.
double agendaSheetPeekContentHeight(TextScaler scaler) {
  double line(double size, double height) => scaler.scale(size) * height / size;
  final text = line(_titleSize, _titleLine) + line(_hintSize, _hintLine);
  return _topGap +
      math.max(_chevronSize, line(_labelSize, _labelLine)) +
      _middleGap +
      math.max(_tileSize, text) +
      _bottomGap;
}

/// A folha fechada: "Depois" e o compromisso seguinte ao passe da frente.
class AgendaSheetPeek extends StatelessWidget {
  const AgendaSheetPeek({
    super.key,
    required this.item,
    required this.now,
    required this.upcomingCount,
    required this.isNewAccount,
  });

  final AthleteAgendaItem? item;
  final DateTime now;
  final int upcomingCount;

  /// Nenhum compromisso, nem no Histórico.
  final bool isNewAccount;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final labelStyle = AppTypography.soraRegular(
      fontSize: _labelSize,
      letterSpacing: -0.25,
      height: _labelLine / _labelSize,
      color: tones.secondary,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, _topGap, 20, _bottomGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Depois', style: labelStyle)),
              Text(
                upcomingCount == 0
                    ? 'Agenda inteira'
                    : 'Todos os $upcomingCount',
                style: labelStyle,
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_up_rounded,
                size: _chevronSize,
                color: tones.secondary,
              ),
            ],
          ),
          const SizedBox(height: _middleGap),
          _PeekRow(content: _content(context, tones), tones: tones),
        ],
      ),
    );
  }

  _PeekContent _content(BuildContext context, AgendaSheetTones tones) {
    final item = this.item;
    if (item == null) {
      final (title, hint) = upcomingCount > 0
          ? ('Nada depois deste', 'Veja tudo e o histórico')
          : (
              isNewAccount ? 'Nada marcado ainda' : 'Nada marcado',
              'O que você marcar entra aqui, por dia',
            );
      return (
        tile: AgendaSheetIconTile(
          icon: Icons.event_outlined,
          size: _tileSize,
          color: tones.secondary,
          background: tones.hairline,
        ),
        title: title,
        hint: hint,
        state: null,
        stateColor: tones.secondary,
      );
    }
    final action = agendaSheetRowAction(
      item,
      tab: AthleteAgendaTimeTab.upcoming,
      now: now,
    );
    final status = agendaSheetStatus(item, now: now);
    return (
      tile: AgendaSheetKindTile(kind: item.kind, size: _tileSize),
      title: item.title,
      hint: agendaSheetPeekHint(item, now: now),
      state: action?.label ?? status?.label,
      stateColor: action != null
          ? context.themeColors.brandText
          : tones.status(status?.tone ?? AgendaSheetTone.muted, item.kind),
    );
  }
}

typedef _PeekContent = ({
  Widget tile,
  String title,
  String hint,
  String? state,
  Color stateColor,
});

class _PeekRow extends StatelessWidget {
  const _PeekRow({required this.content, required this.tones});

  final _PeekContent content;
  final AgendaSheetTones tones;

  @override
  Widget build(BuildContext context) {
    final state = content.state;
    return Row(
      children: [
        content.tile,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                content.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: _titleSize,
                  letterSpacing: -0.4,
                  height: _titleLine / _titleSize,
                  color: tones.ink,
                ),
              ),
              Text(
                content.hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: _hintSize,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.25,
                  height: _hintLine / _hintSize,
                  color: tones.secondary,
                ),
              ),
            ],
          ),
        ),
        if (state != null) ...[
          const SizedBox(width: 10),
          Text(
            state,
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: _hintSize,
              letterSpacing: -0.2,
              color: content.stateColor,
            ),
          ),
        ],
      ],
    );
  }
}

/// O que o leitor de tela diz da folha fechada.
String agendaSheetPeekSpoken(AthleteAgendaItem? item, {required DateTime now}) {
  const open = 'Abrir a agenda inteira';
  if (item == null) return open;
  final action = agendaSheetRowAction(
    item,
    tab: AthleteAgendaTimeTab.upcoming,
    now: now,
  );
  final status = action?.label ?? agendaSheetStatus(item, now: now)?.label;
  return '$open. Depois: '
      '${agendaSheetSpokenRow(item, now: now, status: status)}';
}
