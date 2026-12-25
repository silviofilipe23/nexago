import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/tournament_bracket_rounds.dart';
import '../../../domain/tournament_bracket_trail.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../bracket_rounds/bracket_rounds_view.dart';
import '../bracket_trail/bracket_trail_view.dart';
import 'bracket_page_segments.dart';

/// Uma categoria com chave publicada: "Minha trilha" e "Chave completa", com o
/// segmentado que alterna as duas quando o atleta joga aqui.
///
/// O estado vale para UMA categoria; a página troca a `key` ao mudar.
class BracketPageContent extends StatefulWidget {
  const BracketPageContent({
    super.key,
    required this.trail,
    required this.rounds,
    required this.cardsById,
    required this.athleteTeamIds,
    required this.onOpenMatch,
    this.onOpenInteractiveBracket,
    this.now = DateTime.now,
  });

  /// `null` para quem não joga a categoria: só a chave completa.
  final BracketTrail? trail;
  final BracketRounds rounds;
  final Map<String, TournamentMatchCardViewModel> cardsById;
  final Set<String> athleteTeamIds;
  final ValueChanged<String> onOpenMatch;
  final VoidCallback? onOpenInteractiveBracket;
  final DateTime Function() now;

  @override
  State<BracketPageContent> createState() => _BracketPageContentState();
}

class _BracketPageContentState extends State<BracketPageContent> {
  /// Decidido na abertura e, daí em diante, só pelo atleta: dado novo não
  /// troca a visão que ele está lendo.
  late BracketPageSegment _segment;

  String? _focusMatchId;

  /// Entra na `key` da chave completa: pedir de novo o MESMO jogo precisa
  /// levar a ele outra vez.
  int _visit = 0;

  @override
  void initState() {
    super.initState();
    // Aqui, e não num `late` com valor: sem trilha o build nem lê o segmento, e
    // ele só seria decidido quando a trilha aparecesse.
    _segment =
        widget.trail == null ? BracketPageSegment.rounds : BracketPageSegment.trail;
  }

  void _openRounds({String? focusMatchId}) {
    setState(() {
      _segment = BracketPageSegment.rounds;
      _focusMatchId = focusMatchId;
      _visit++;
    });
  }

  void _select(BracketPageSegment segment) {
    if (segment == BracketPageSegment.rounds) {
      _openRounds();
    } else {
      setState(() => _segment = segment);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trail = widget.trail;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (trail != null)
          NexaContentWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                0,
                AppSpacing.screenH,
                AppSpacing.xs,
              ),
              child: BracketPageSegments(
                selected: _segment,
                onChanged: _select,
              ),
            ),
          ),
        Expanded(
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppMotion.base,
            switchInCurve: AppMotion.curve,
            switchOutCurve: AppMotion.curve,
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [
                // Quem está saindo já não responde ao toque.
                for (final child in previous) IgnorePointer(child: child),
                if (current != null) current,
              ],
            ),
            child: trail != null && _segment == BracketPageSegment.trail
                ? _buildTrail(trail)
                : _buildRounds(),
          ),
        ),
      ],
    );
  }

  Widget _buildTrail(BracketTrail trail) {
    // Texto corrido: no tablet fica numa coluna de leitura.
    return NexaContentWidth(
      key: const ValueKey(BracketPageSegment.trail),
      child: BracketTrailView(
        trail: trail,
        cardsById: widget.cardsById,
        athleteTeamIds: widget.athleteTeamIds,
        onOpenMatch: widget.onOpenMatch,
        onOpenFullBracket: _openRounds,
        now: widget.now,
        bottomPadding: MediaQuery.paddingOf(context).bottom + AppSpacing.xxl,
      ),
    );
  }

  Widget _buildRounds() {
    // O título da fase é grande e colaria no segmentado; sem ele, a barra do
    // topo já dá o respiro.
    return Padding(
      key: ValueKey(_visit),
      padding: EdgeInsets.only(top: widget.trail == null ? 0 : AppSpacing.sm),
      // A safe area de baixo é tratada pela própria view.
      child: BracketRoundsView(
        rounds: widget.rounds,
        cardsById: widget.cardsById,
        athleteTeamIds: widget.athleteTeamIds,
        onOpenMatch: widget.onOpenMatch,
        initialFocusMatchId: _focusMatchId,
        now: widget.now,
        onOpenInteractiveBracket: widget.onOpenInteractiveBracket,
      ),
    );
  }
}
