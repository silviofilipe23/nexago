import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../tournaments/domain/focus/focus_views_logic.dart';
import '../../../../tournaments/domain/tournament_match_card_view_model.dart';
import '../../../../tournaments/presentation/widgets/nexa_duo_avatars.dart';
import '../../../domain/athlete_home_focus_card_logic.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import '../../../domain/home_pile/home_pile_focus.dart';
import 'home_pile_body_focus_ring.dart';
import 'home_pile_body_layout.dart';
import 'home_pile_body_photo.dart';
import 'home_pile_body_plan.dart';
import 'home_pile_body_style.dart';

/// O dia de torneio: a hora do próximo jogo (ou a chamada da mesa) na maior
/// letra da pilha, e a borda que enche na última hora.
HomePileBodyPlan homePileFocusPlan(
  HomePileFocusCard card,
  HomePileBodyContext body,
) {
  final focus = card.focus;
  final ink = HomePileInk.onPhoto(
    focus.isCalled ? AppColors.live : AppColors.brand,
  );
  final teams = _teamsSlot(focus, ink);
  return HomePileBodyPlan(
    ink: ink,
    backdrop: HomePilePhoto(
      asset: HomePilePhotoAsset.focus,
      surface: body.palette.surface,
      base: focus.isCalled
          ? const Color(0xFF240907)
          : HomePilePhoto.defaultBase,
      solidFrom: 0.8,
      dim: 0.34,
    ),
    outline: HomePileFocusRing(focus: focus),
    slots: [
      body.line(
        focus.tournamentName,
        21,
        ink.text,
        weight: FontWeight.w700,
        drop: 2,
      ),
      ...focus.mode == HomeFocusCardMode.countdown
          ? _countdownSlots(card, body, ink)
          : _messageSlots(focus, body, ink),
      ?teams,
    ],
  );
}

List<HomePileSlot> _countdownSlots(
  HomePileFocusCard card,
  HomePileBodyContext body,
  HomePileInk ink,
) => [
  body.line('Sua próxima partida', 15, ink.muted, gap: 14, drop: 3),
  body.number(
    card.timeLabel,
    color: ink.text,
    height: 106,
    minHeight: 46,
    maxHeight: 124,
    weight: FontWeight.w800,
  ),
  HomePileSlot(
    height: body.metrics.line(18),
    drop: 4,
    child: HomePileSplitLine(
      leading: HomePileLine(
        card.focus.courtLabel,
        style: homePileText(18, ink.text, weight: FontWeight.w700),
      ),
      trailing: HomePileCountdown(
        labelOf: (now) =>
            countdownLabelOf(card.focus.match?.scheduleTime, now) ?? '',
        style: homePileText(
          18,
          ink.accent,
          weight: FontWeight.w700,
          line: 18 * 1.2,
        ),
      ),
    ),
  ),
];

List<HomePileSlot> _messageSlots(
  HomePileFocus focus,
  HomePileBodyContext body,
  HomePileInk ink,
) {
  final (lead, title) = homePileFocusMessage(focus);
  return [
    body.line(lead, 17, ink.accent, weight: FontWeight.w700, gap: 12, drop: 3),
    body.title(
      title,
      color: ink.text,
      height: 116,
      minHeight: 36,
      maxHeight: 132,
      maxSize: 56,
      gap: 2,
    ),
  ];
}

/// O que dizer quando não há contagem: a linha de apoio e o recado grande.
(String, String) homePileFocusMessage(HomePileFocus focus) {
  final court = focus.courtLabel;
  return switch (focus.mode) {
    HomeFocusCardMode.called => (
      'A mesa chamou ${_mySideLabel(focus)}',
      court.isEmpty ? 'Vá para a quadra' : 'Vá para a $court',
    ),
    HomeFocusCardMode.live => (
      court.isEmpty ? 'Sua partida' : 'Sua partida, $court',
      'Rolando agora',
    ),
    HomeFocusCardMode.waiting => (
      'O Focus avisa quando a mesa chamar',
      'Sem partida marcada agora',
    ),
    HomeFocusCardMode.countdown || HomeFocusCardMode.unscheduled => (
      court.isEmpty ? 'Sua próxima partida' : 'Sua próxima partida, $court',
      'Aguardando a mesa',
    ),
  };
}

String _mySideLabel(HomePileFocus focus) {
  final players = focus.myTeam?.players.length ?? 0;
  return players > 2 ? 'sua equipe' : 'sua dupla';
}

HomePileSlot? _teamsSlot(HomePileFocus focus, HomePileInk ink) {
  final (mine, theirs) = (focus.myTeam, focus.opponent);
  if (mine == null || theirs == null) return null;
  return HomePileSlot(
    height: 42,
    gap: 10,
    drop: 1,
    child: _Teams(mine: mine, theirs: theirs, ink: ink),
  );
}

class _Teams extends StatelessWidget {
  const _Teams({required this.mine, required this.theirs, required this.ink});

  final TournamentMatchCardTeamViewModel mine;
  final TournamentMatchCardTeamViewModel theirs;
  final HomePileInk ink;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(child: _side(mine, isMine: true)),
      Text('vs', style: homePileText(13, ink.muted)),
      Expanded(child: _side(theirs, isMine: false)),
    ],
  );

  Widget _side(TournamentMatchCardTeamViewModel team, {required bool isMine}) {
    final avatars = team.players.isEmpty
        ? null
        : NexaDuoAvatars(players: team.players, size: 34);
    final name = Flexible(
      child: Text(
        team.displayName,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: isMine ? TextAlign.left : TextAlign.right,
        style: homePileText(
          14,
          ink.text,
          weight: FontWeight.w700,
          line: 14 * 1.16,
        ),
      ),
    );
    return Row(
      mainAxisAlignment: isMine
          ? MainAxisAlignment.start
          : MainAxisAlignment.end,
      spacing: 8,
      children: isMine ? [?avatars, name] : [name, ?avatars],
    );
  }
}
