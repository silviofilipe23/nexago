import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_countdown_face.dart';
import '../../../domain/focus/focus_court_label.dart';
import '../../../domain/focus/focus_views_logic.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../focus_palette.dart';
import 'focus_duo.dart';
import 'focus_glyph.dart';
import 'focus_pass.dart';

/// O passe laranja: a próxima partida do atleta.
class FocusNextPass extends StatelessWidget {
  const FocusNextPass({
    super.key,
    required this.view,
    required this.card,
    required this.kicker,
    required this.dayEyebrow,
    required this.timeValue,
    required this.stakeEyebrow,
    required this.stakeValue,
    required this.onOpenMatch,
    this.partnerName,
    this.leadIn,
    this.onShare,
  });

  final NextMatchView view;
  final TournamentMatchCardViewModel? card;

  /// "JOGO 14 · GRUPO B · RODADA 3".
  final String kicker;

  /// "Hora", ou o dia quando a partida não é hoje.
  final String dayEyebrow;
  final String timeValue;

  /// "Vale / a vaga" quando o jogo decide o grupo; senão, a fase.
  final String stakeEyebrow;
  final String stakeValue;

  final VoidCallback onOpenMatch;
  final String? partnerName;
  final String? leadIn;

  /// Compartilhar como botão do passe, para quando a pílula está ocupada com
  /// "Como chegar". `null` esconde.
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final sideAIsMine = !view.sideB.isMe;
    final mine = sideAIsMine ? view.sideA : view.sideB;
    final rival = sideAIsMine ? view.sideB : view.sideA;
    final myTeam = sideAIsMine ? card?.teamA : card?.teamB;
    final rivalTeam = sideAIsMine ? card?.teamB : card?.teamA;

    return FocusPass(
      semanticLabel: 'Próxima partida',
      stub: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FocusPassLabel(kicker, color: AppColors.canvas, maxLines: 2),
          const SizedBox(height: AppSpacing.xs),
          FocusCountdown(scheduleTime: view.scheduleTime),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: FocusDuo(
                  players: myTeam?.players ?? const [],
                  name: mine.name,
                  isMe: mine.isMe,
                  partnerName: partnerName,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: ExcludeSemantics(
                  child: Text(
                    'vs',
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: AppColors.onSurfaceMuted,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: FocusDuo(
                  players: rivalTeam?.players ?? const [],
                  name: rival.name,
                  isMe: false,
                  alignEnd: true,
                ),
              ),
            ],
          ),
          if (leadIn case final text?) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              text,
              style: AppTypography.bodyS.copyWith(color: AppColors.onSurface),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Fact(
                  label: 'Quadra',
                  value: focusCourtShortLabelOf(view.courtLabel) ?? '—',
                  spoken: view.courtLabel ?? 'Quadra a definir',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _Fact(
                  label: dayEyebrow,
                  value: timeValue,
                  align: CrossAxisAlignment.center,
                  mono: true,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _Fact(
                  label: stakeEyebrow,
                  value: stakeValue,
                  align: CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: view.checkedIn
                    ? FocusPassButton(
                        label: 'CHECK-IN LIBERADO',
                        semanticLabel: 'Check-in liberado. Ver partida',
                        mono: true,
                        color: FocusPalette.winSurface,
                        foreground: AppColors.win,
                        leading: const Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: AppColors.win,
                        ),
                        onTap: onOpenMatch,
                      )
                    : FocusPassButton(label: 'Ver partida', onTap: onOpenMatch),
              ),
              if (onShare case final share?) ...[
                const SizedBox(width: AppSpacing.sm),
                _ShareButton(onTap: share),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// O número gigante do canhoto, que anda sozinho a cada segundo.
class FocusCountdown extends StatefulWidget {
  const FocusCountdown({super.key, required this.scheduleTime});

  final DateTime? scheduleTime;

  @override
  State<FocusCountdown> createState() => _FocusCountdownState();
}

class _FocusCountdownState extends State<FocusCountdown> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(FocusCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scheduleTime != widget.scheduleTime) _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    _ticker?.cancel();
    _ticker = widget.scheduleTime == null
        ? null
        : Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) setState(() {});
          });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final face = focusCountdownFaceOf(widget.scheduleTime, now);
    // O relógio muda a cada segundo e faria o leitor de tela repetir sem parar:
    // a fala muda de minuto em minuto.
    final spoken = countdownLabelOf(widget.scheduleTime, now);

    return Semantics(
      label: [?spoken, face.caption].join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FocusBigNumber(
            face.value,
            height: 108,
            style: face.isNumeric
                ? AppTypography.mono(
                    fontSize: 108,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -5,
                    height: 1,
                    color: AppColors.canvas,
                  )
                : AppTypography.soraRegular(
                    fontSize: 60,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -2,
                    height: 1,
                    color: AppColors.canvas,
                  ),
          ),
          const SizedBox(height: 2),
          Text(
            face.caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 18,
              height: 24 / 18,
              color: AppColors.canvas,
            ),
          ),
        ],
      ),
    );
  }
}

/// "QUADRA / 3".
class _Fact extends StatelessWidget {
  const _Fact({
    required this.label,
    required this.value,
    this.align = CrossAxisAlignment.start,
    this.mono = false,
    this.spoken,
  });

  final String label;
  final String value;
  final CrossAxisAlignment align;
  final bool mono;
  final String? spoken;

  @override
  Widget build(BuildContext context) {
    final style = mono
        ? AppTypography.mono(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            height: 1.3,
            color: AppColors.onSurface,
          )
        : AppTypography.soraRegular(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            height: 1.3,
            color: AppColors.onSurface,
          );
    final alignment = switch (align) {
      CrossAxisAlignment.end => Alignment.centerRight,
      CrossAxisAlignment.center => Alignment.center,
      _ => Alignment.centerLeft,
    };

    return Semantics(
      label: spoken ?? '$label: $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: align,
        children: [
          FocusPassLabel(label.toUpperCase()),
          const SizedBox(height: 2),
          // "Quartas de final" não cabe num terço do passe a 20 px: encolhe em
          // vez de cortar.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: alignment,
            child: Text(value, maxLines: 1, style: style),
          ),
        ],
      ),
    );
  }
}

class _ShareButton extends StatelessWidget {
  const _ShareButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Compartilhar',
      child: Material(
        color: AppColors.surfaceSheet,
        borderRadius: AppRadii.mdAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('focus-share-match'),
          onTap: onTap,
          child: const SizedBox.square(
            dimension: 48,
            child: Center(
              child: FocusGlyphIcon(
                FocusGlyph.share,
                color: AppColors.onSurface,
                size: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
