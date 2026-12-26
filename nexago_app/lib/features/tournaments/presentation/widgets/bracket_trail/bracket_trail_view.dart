import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/tournament_bracket_trail.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import 'trail_full_bracket_button.dart';
import 'trail_hero.dart';
import 'trail_labels.dart';
import 'trail_outcome.dart';
import 'trail_shared.dart';
import 'trail_timeline.dart';

/// "Minha trilha": a abertura da "Chave e Jogos" para quem está inscrito.
///
/// Responde na ordem em que o atleta pergunta: quando e onde eu jogo, contra
/// quem, e o que falta até a final. Tudo chega pelo construtor.
class BracketTrailView extends StatefulWidget {
  const BracketTrailView({
    super.key,
    required this.trail,
    required this.cardsById,
    required this.athleteTeamIds,
    required this.onOpenMatch,
    required this.onOpenFullBracket,
    this.now,
    this.bottomPadding = 32,
  });

  final BracketTrail trail;

  /// Cards da categoria por `match.id`.
  final Map<String, TournamentMatchCardViewModel> cardsById;
  final Set<String> athleteTeamIds;

  /// Abre o detalhe da partida.
  final ValueChanged<String> onOpenMatch;

  /// Vai para a chave completa, com o jogo em foco quando houver.
  final void Function({String? focusMatchId}) onOpenFullBracket;

  /// Relógio injetável para teste.
  final DateTime Function()? now;
  final double bottomPadding;

  @override
  State<BracketTrailView> createState() => _BracketTrailViewState();
}

class _BracketTrailViewState extends State<BracketTrailView>
    with WidgetsBindingObserver {
  Timer? _tick;

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didUpdateWidget(BracketTrailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Em segundo plano o timer congela: ao voltar, a contagem estaria velha.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  /// Um timer só até o texto da contagem mudar. O `RebuildAt` do kit dispara
  /// uma vez para um instante fixo; aqui o instante seguinte depende do
  /// "agora", então cada disparo agenda o próximo.
  void _schedule() {
    _tick?.cancel();
    _tick = null;
    final match = widget.trail.current?.match;
    if (match == null) return;
    final now = _now();
    final next = TrailClock.nextChange(match, now);
    if (next == null) return;
    _tick = Timer(next.difference(now), _refresh);
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    _schedule();
  }

  @override
  Widget build(BuildContext context) {
    final trail = widget.trail;
    final current = trail.current;
    final data = TrailData(
      trail: trail,
      cardsById: widget.cardsById,
      athleteTeamIds: widget.athleteTeamIds,
      now: _now(),
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.md,
        AppSpacing.screenH,
        widget.bottomPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (current != null)
            TrailHero(
              data: data,
              step: current,
              onOpenMatch: widget.onOpenMatch,
            )
          else
            TrailOutcomeHero(data: data, onOpenMatch: widget.onOpenMatch),
          const SizedBox(height: AppSpacing.sectionGap),
          Semantics(
            header: true,
            child: TrailEyebrow(
              left: 'Meu caminho',
              leftColor: context.themeColors.onSurfaceMuted,
            ),
          ),
          const SizedBox(height: 14),
          TrailTimeline(
            data: data,
            onOpenMatch: widget.onOpenMatch,
            onOpenFullBracket: widget.onOpenFullBracket,
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          TrailFullBracketButton(
            data: data,
            onTap: () => widget.onOpenFullBracket(),
          ),
        ],
      ),
    );
  }
}
