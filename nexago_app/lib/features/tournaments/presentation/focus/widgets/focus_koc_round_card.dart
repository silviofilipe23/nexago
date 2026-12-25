import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/focus/focus_court_label.dart';
import '../../../domain/koc/koc_round_state.dart';
import '../../../domain/tournament_match.dart';
import 'focus_pass.dart';

/// O passe da rodada King of the Court no Focus do atleta.
///
/// Substitui o herói de duelo quando a próxima partida é uma rodada — e não é
/// só estética: o herói mostra "você × adversário" e a rodada não tem
/// adversário, tem ELENCO. O que o atleta precisa ler aqui é onde jogar, quando,
/// contra quem (todos) e quantos pontos cada dupla tem.
///
/// Somente leitura. Quem registra rally é a mesa.
class FocusKocRoundCard extends StatefulWidget {
  const FocusKocRoundCard({
    super.key,
    required this.match,
    required this.round,
    required this.myTeamIds,
    required this.nameOf,
    required this.phaseLabel,
  });

  final TournamentMatch match;

  /// Estado ao vivo; nulo quando a rodada ainda não começou.
  final KocRoundState? round;

  final Set<String> myTeamIds;

  /// Nome curto da dupla por `teamId`.
  final String Function(String teamId) nameOf;

  /// "CLASSIFICATÓRIA" / "SEMIFINAL" / "FINAL".
  final String phaseLabel;

  @override
  State<FocusKocRoundCard> createState() => _FocusKocRoundCardState();
}

class _FocusKocRoundCardState extends State<FocusKocRoundCard> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // O relógio vem do servidor (`endsAtMs`); aqui só redesenha a contagem.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final round = widget.round;
    final live = round?.clock != null && widget.match.isInProgress;
    final court = focusCourtShortLabelOf(widget.match.effectiveCourtLabel);
    final time = widget.match.scheduleTime;
    final where = [
      if (court != null) 'Quadra $court',
      if (time != null) _timeLabel(time),
    ];

    return FocusPass(
      semanticLabel: 'Sua rodada',
      stub: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FocusPassLabel('KING OF THE COURT', color: AppColors.canvas),
          const SizedBox(height: AppSpacing.xs),
          Text(
            widget.phaseLabel,
            style: AppTypography.displayL.copyWith(color: AppColors.canvas),
          ),
          if (live)
            Semantics(
              label: 'Tempo restante',
              child: FocusBigNumber(
                round!.clock!.remainingLabel(DateTime.now()),
                height: 88,
                style: AppTypography.mono(
                  fontSize: 88,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -4,
                  height: 1,
                  color: AppColors.canvas,
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            where.isEmpty ? 'Horário a confirmar' : where.join(' · '),
            style: AppTypography.soraRegular(
              fontSize: 18,
              color: AppColors.canvas,
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (round == null || round.teamIds.isEmpty)
            const _WaitingRoster()
          else ...[
            _Table(
              round: round,
              myTeamIds: widget.myTeamIds,
              nameOf: widget.nameOf,
              showPoints: round.hasStarted,
            ),
            if (live) ...[
              const SizedBox(height: 14),
              _ThroneStrip(round: round, nameOf: widget.nameOf),
            ],
          ],
          const SizedBox(height: 14),
          Text(
            // A regra que o atleta mais erra: destronar não dá ponto.
            'Só quem está no trono pontua. Quem destrona assume o trono e '
            'começa a somar no rally seguinte.',
            style: AppTypography.bodyS.copyWith(
              color: AppColors.onSurfaceMuted,
            ),
          ),
        ],
      ),
    );
  }

  static String _timeLabel(DateTime when) {
    final local = when.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

/// Fase seguinte antes de a anterior fechar: o elenco ainda não existe.
class _WaitingRoster extends StatelessWidget {
  const _WaitingRoster();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Elenco definido quando a fase anterior terminar.',
      style: AppTypography.soraRegular(
        fontSize: 13,
        color: AppColors.onSurfaceMuted,
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({
    required this.round,
    required this.myTeamIds,
    required this.nameOf,
    required this.showPoints,
  });

  final KocRoundState round;
  final Set<String> myTeamIds;
  final String Function(String teamId) nameOf;
  final bool showPoints;

  @override
  Widget build(BuildContext context) {
    // Antes de começar, a ordem é a de entrada (quem abre no trono). Depois,
    // a tabela.
    final order = showPoints ? round.liveOrder : round.teamIds;
    final cut = round.qualifiersPerRound;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < order.length; i++)
          _Row(
            position: i + 1,
            label: nameOf(order[i]),
            points: showPoints ? round.pointsOf(order[i]) : null,
            isMine: myTeamIds.contains(order[i]),
            qualifies: showPoints && i < cut,
            isKing: round.kingTeamId == order[i],
          ),
        if (showPoints && round.hasQualifyingTie) ...[
          const SizedBox(height: 8),
          Text(
            'Empate na vaga — bola de ouro decide.',
            style: AppTypography.soraRegular(
              fontSize: 12,
              color: AppColors.pending,
            ),
          ),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.position,
    required this.label,
    required this.points,
    required this.isMine,
    required this.qualifies,
    required this.isKing,
  });

  final int position;
  final String label;
  final int? points;
  final bool isMine;
  final bool qualifies;
  final bool isKing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: isMine
            ? AppColors.brand.withValues(alpha: 0.12)
            : Colors.transparent,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              points == null ? '$position' : '$positionº',
              style: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: qualifies ? FontWeight.w800 : FontWeight.w400,
                color: qualifies ? AppColors.brand : AppColors.onSurfaceMuted,
              ),
            ),
          ),
          if (isKing)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: Text('👑', style: TextStyle(fontSize: 13)),
            ),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 14,
                fontWeight: isMine ? FontWeight.w800 : FontWeight.w400,
                color: AppColors.onSurface,
              ),
            ),
          ),
          if (points != null)
            Text(
              '$points',
              style: AppTypography.soraRegular(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.onSurface,
              ),
            ),
        ],
      ),
    );
  }
}

/// Quem está na quadra agora — o que o atleta na fila mais quer saber.
class _ThroneStrip extends StatelessWidget {
  const _ThroneStrip({required this.round, required this.nameOf});

  final KocRoundState round;
  final String Function(String teamId) nameOf;

  @override
  Widget build(BuildContext context) {
    if (round.kingTeamId.isEmpty || round.challengerTeamId.isEmpty) {
      return const SizedBox.shrink();
    }
    return Text(
      'Na quadra: 👑 ${nameOf(round.kingTeamId)} '
      'vs ${nameOf(round.challengerTeamId)}'
      '${round.queue.isEmpty ? '' : '  ·  fila: ${round.queue.map(nameOf).join(', ')}'}',
      style: AppTypography.soraRegular(
        fontSize: 12,
        color: AppColors.onSurfaceMuted,
      ),
    );
  }
}
