import 'package:flutter/material.dart';

import '../../../domain/focus/focus_campaign_ended.dart';
import '../../../domain/focus/focus_live_board.dart';
import '../../../domain/focus/focus_now_state.dart';
import '../../../domain/focus/focus_views_logic.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import 'focus_called_pass.dart';
import 'focus_duo.dart';
import 'focus_live_pass.dart';
import 'focus_next_pass.dart';
import 'focus_quiet_pass.dart';

/// O bloco principal da seção "Agora": um passe por [FocusNowState].
///
/// Não tem o botão principal: ele é da casca (`FocusPrimaryAction`), sempre no
/// mesmo lugar da tela, e muda com o estado.
class FocusNowHero extends StatelessWidget {
  const FocusNowHero({
    super.key,
    required this.state,
    required this.view,
    required this.card,
    required this.kicker,
    required this.shortKicker,
    required this.fillHeight,
    required this.onOpenMatch,
    this.liveBoard,
    this.calledAt,
    this.walkAwayLabel,
    this.leadIn,
    this.partnerName,
    this.dayEyebrow = 'Hora',
    this.timeValue = 'A definir',
    this.stakeEyebrow = 'Fase',
    this.stakeValue = '—',
    this.campaign,
    this.isDoubleElimination = false,
    this.onShare,
  });

  final FocusNowState state;
  final NextMatchView? view;
  final TournamentMatchCardViewModel? card;

  /// "JOGO 14 · GRUPO B · RODADA 3".
  final String kicker;

  /// "JOGO 14 · GRUPO B": na chamada, que divide a linha com a hora.
  final String shortKicker;

  /// Altura do passe da chamada e do ao vivo, que enchem a tela até a pílula.
  final double fillHeight;

  final FocusLiveBoard? liveBoard;
  final String? calledAt;
  final String? walkAwayLabel;
  final String? leadIn;

  /// Rei/Rainha da Praia: quem joga ao lado NESTE jogo. Na dupla fixa fica
  /// `null`, porque o atleta já sabe quem é.
  final String? partnerName;

  final String dayEyebrow;
  final String timeValue;
  final String stakeEyebrow;
  final String stakeValue;

  /// Só no estado [FocusNowState.eliminated].
  final FocusCampaignSummary? campaign;
  final bool isDoubleElimination;

  final VoidCallback onOpenMatch;

  /// Compartilhar dentro do passe, enquanto a pílula é "Como chegar".
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final v = view;
    switch (state) {
      case FocusNowState.called:
        final rivalIsA = v?.sideB.isMe ?? false;
        final rival = rivalIsA ? v?.sideA : v?.sideB;
        final team = rivalIsA ? card?.teamA : card?.teamB;
        return FocusCalledPass(
          view: v,
          kicker: shortKicker,
          opponentLabel: rival == null
              ? null
              : focusDuoLabel(team?.players ?? const [], fallback: rival.name),
          calledAt: calledAt,
          walkAwayLabel: walkAwayLabel,
          minHeight: fillHeight,
          partnerName: partnerName,
        );
      case FocusNowState.live:
        if (v == null) return const SizedBox.shrink();
        return FocusLivePass(
          view: v,
          card: card,
          board: liveBoard,
          kicker: kicker,
          minHeight: fillHeight,
          partnerName: partnerName,
          leadIn: leadIn,
          onOpenMatch: onOpenMatch,
        );
      case FocusNowState.next:
        if (v == null) return const SizedBox.shrink();
        return FocusNextPass(
          view: v,
          card: card,
          kicker: kicker,
          dayEyebrow: dayEyebrow,
          timeValue: timeValue,
          stakeEyebrow: stakeEyebrow,
          stakeValue: stakeValue,
          partnerName: partnerName,
          leadIn: leadIn,
          onOpenMatch: onOpenMatch,
          onShare: onShare,
        );
      case FocusNowState.pendingKnockout:
        return const FocusPendingPass();
      case FocusNowState.eliminated:
        return FocusEliminatedPass(
          campaign: campaign ?? const FocusCampaignSummary(wins: 0, losses: 0),
          isDoubleElimination: isDoubleElimination,
        );
      case FocusNowState.idle:
        return const FocusQuietPass(
          title: 'Seu dia acabou por aqui',
          child: FocusPassText(
            'Você não tem mais partidas pendentes neste torneio.',
          ),
        );
    }
  }
}
