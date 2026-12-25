import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/system_ui_overlay_style.dart';
import '../domain/predictions/ranking/prediction_ranking_providers.dart';
import '../domain/predictions/tournament_predictions_providers.dart';
import 'focus/widgets/focus_photo_background.dart';
import 'widgets/predictions/predictions_picks_section.dart';
import 'widgets/predictions_ranking/ranking_body_parts.dart';
import 'widgets/predictions_ranking/ranking_palette.dart';
import 'widgets/predictions_ranking/ranking_section.dart';
import 'widgets/predictions_ranking/ranking_section_share.dart';
import 'widgets/predictions_ranking/ranking_top_bar.dart';
import 'widgets/tournament_detail/tournament_detail_subpage_scaffold.dart';

/// Tela "Palpites": qualquer atleta autenticado palpita quem vence cada
/// partida `Scheduled` do torneio (e o campeão, via a partida final) e
/// acompanha o ranking de quem mais acerta.
class TournamentPredictionsPage extends ConsumerStatefulWidget {
  const TournamentPredictionsPage({
    super.key,
    required this.tournamentId,
    this.embedded = false,
    this.bottomPadding = 0,
  });

  /// Chão do Ranking nas laterais do recorte, com o aparelho deitado.
  @visibleForTesting
  static const Key rankingSideFillKey = ValueKey('ranking-side-fill');

  final String tournamentId;

  /// `true` quando renderizada como seção do Modo Focus: a casca já tem foto
  /// de fundo, cabeçalho com a área segura e saída.
  final bool embedded;

  /// Folga no fim da rolagem, para quando a casca que embute esta tela tem uma
  /// nav flutuando POR CIMA do corpo — é o caso do Modo Focus, que usa
  /// `extendBody: true`. Sem ela a ação do Ranking e o fim da lista terminam
  /// atrás do vidro. Na rota própria vale 0.
  final double bottomPadding;

  @override
  ConsumerState<TournamentPredictionsPage> createState() =>
      _TournamentPredictionsPageState();
}

class _TournamentPredictionsPageState
    extends ConsumerState<TournamentPredictionsPage> {
  /// Respiro entre a barra e o primeiro rótulo de "Meus palpites".
  static const double _picksTopGap = 18;

  PredictionsSection _section = PredictionsSection.picks;
  bool _sharing = false;

  /// Há palpite gravado que o Ranking ainda não viu.
  bool _savedSinceRanking = false;

  void _select(PredictionsSection section) {
    if (section == _section) return;
    setState(() => _section = section);
    if (section == PredictionsSection.ranking) _refreshMyEntry();
  }

  void _onSaved() {
    _savedSinceRanking = true;
    // A gravação pode terminar com o Ranking já aberto.
    if (_section == PredictionsSection.ranking) _refreshMyEntry();
  }

  /// O ranking já é refeito a cada gravação; o meu palpite só aqui, com "Meus
  /// palpites" fora da vista (ver `PredictionsPicksSection`).
  void _refreshMyEntry() {
    if (!_savedSinceRanking) return;
    _savedSinceRanking = false;
    ref.invalidate(myTournamentPredictionEntryProvider(widget.tournamentId));
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final outcome = await shareTournamentPredictionRanking(
        context,
        ref,
        widget.tournamentId,
      );
      if (!mounted) return;
      switch (outcome) {
        case RankingShareOutcome.shared:
          break;
        case RankingShareOutcome.empty:
          _showSnack('Ainda não há ranking para compartilhar.');
        case RankingShareOutcome.noImage:
          _showSnack('Não foi possível gerar a imagem.');
      }
    } catch (error) {
      if (!mounted) return;
      _showSnack(
        friendlyErrorMessage(
          error,
          action: 'Não foi possível compartilhar',
          logReason: 'torneio:compartilhar-palpites',
        ),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _content(context, safeTop: 0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // A foto é escura nos dois temas.
      value: systemUiOverlayForBrightness(Brightness.dark),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const FocusPalpitesScreenBackground(),
            _content(context, safeTop: MediaQuery.viewPaddingOf(context).top),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, {required double safeTop}) {
    final barBottom = RankingTopBar.heightFor(safeTop);
    final showsRanking = _section == PredictionsSection.ranking;
    // A foto de fundo é escura nos dois temas: com o tema claro, os nomes dos
    // cartões e a barra sairiam escuros sobre ela.
    return Theme(
      data: AppTheme.dark,
      child: _sections(context, safeTop, barBottom, showsRanking),
    );
  }

  Widget _sections(
    BuildContext context,
    double safeTop,
    double barBottom,
    bool showsRanking,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Montada mesmo fora da vista: guarda o rascunho e a rolagem.
        Visibility(
          visible: !showsRanking,
          maintainState: true,
          child: RankingReadingOrder(
            1,
            child: _SideSafeArea(
              child: PredictionsPicksSection(
                tournamentId: widget.tournamentId,
                topPadding: barBottom + _picksTopGap,
                bottomPadding: widget.bottomPadding,
                onSaved: _onSaved,
              ),
            ),
          ),
        ),
        if (showsRanking) ...[
          // Deitado, o Ranking desvia do recorte da câmera: sem este chão a
          // foto apareceria sem véu dos dois lados da folha.
          if (MediaQuery.paddingOf(context).horizontal > 0)
            const ColoredBox(
              key: TournamentPredictionsPage.rankingSideFillKey,
              color: RankingPalette.ground,
            ),
          RankingReadingOrder(
            1,
            child: _SideSafeArea(child: _ranking(context, barBottom)),
          ),
        ] else
          _BarScrim(height: barBottom + _picksTopGap, fadeIn: widget.embedded),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: RankingReadingOrder(
            0,
            // No tablet, a mesma coluna dos cartões.
            child: _SideSafeArea(
              child: NexaContentWidth(child: _topBar(context, safeTop)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _ranking(BuildContext context, double barBottom) => RankingSection(
    tournamentId: widget.tournamentId,
    topInset: barBottom,
    bottomInset: widget.embedded
        ? widget.bottomPadding
        : MediaQuery.viewPaddingOf(context).bottom,
    sharing: _sharing,
    onShare: () => unawaited(_share()),
    onGivePicks: () => _select(PredictionsSection.picks),
    fadeTop: widget.embedded,
  );

  Widget _topBar(BuildContext context, double safeTop) => RankingTopBar(
    section: _section,
    onSection: _select,
    onBack: widget.embedded ? null : () => tournamentDetailSubpageBack(context),
    onShare: () => unawaited(_share()),
    // Só observa com o Ranking à vista: "Meus palpites" não o carrega.
    canShare:
        _section == PredictionsSection.ranking &&
        ref.watch(
          predictionRankingViewProvider(
            widget.tournamentId,
          ).select((ranking) => ranking.hasValue),
        ),
    sharing: _sharing,
    safeTop: safeTop,
  );
}

/// Com o aparelho deitado, desvia o conteúdo do recorte da câmera. A foto e o
/// escuro atrás da barra ficam por fora e vão até a borda.
class _SideSafeArea extends StatelessWidget {
  const _SideSafeArea({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SafeArea(top: false, bottom: false, child: child);
}

/// Escurece o que passa por baixo da barra em "Meus palpites".
class _BarScrim extends StatelessWidget {
  const _BarScrim({required this.height, required this.fadeIn});

  static const double _strength = 0.88;
  static const double _solidUntil = 0.62;
  static const double _fadeInUntil = 0.36;

  final double height;

  /// No Focus há foto e cabeçalho logo acima: o escuro também nasce suave.
  final bool fadeIn;

  @override
  Widget build(BuildContext context) {
    final dark = RankingPalette.ground.withValues(alpha: _strength);
    final clear = RankingPalette.ground.withValues(alpha: 0);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: height,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [fadeIn ? clear : dark, dark, dark, clear],
              stops: const [0, _fadeInUntil, _solidUntil, 1],
            ),
          ),
        ),
      ),
    );
  }
}
