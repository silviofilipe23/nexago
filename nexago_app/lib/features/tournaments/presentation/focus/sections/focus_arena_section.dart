import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_arena_logic.dart';
import '../../../domain/focus/focus_now_state.dart';
import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_detail_tabs_logic.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../../../domain/tournament_live_stream.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../../../domain/tournament_matches_logic.dart';
import '../../widgets/live_stream/tournament_live_stream_player.dart';
import '../focus_bottom_clearance.dart';
import '../focus_court_action.dart';
import '../focus_primary_action.dart';
import '../focus_section.dart';
import '../widgets/focus_arena_carousel.dart';
import '../widgets/focus_arena_live_card.dart';
import '../widgets/focus_arena_parts.dart';
import '../widgets/focus_arena_queue_strip.dart';
import '../widgets/focus_glyph.dart';

/// Seção "Arena": o que está acontecendo no torneio INTEIRO, não só na
/// categoria do atleta.
///
/// É a única seção do Focus que não se recorta por categoria — e por isso a
/// única que continua útil para quem já foi eliminado ou ainda não entrou em
/// quadra. O atleta vem aqui para acompanhar a categoria do parceiro, o jogo do
/// amigo, ou só para saber quanto falta para a arena chegar nele.
///
/// As quadras ao vivo e a fila ficam na mesma rolagem: o carrossel ocupa um
/// cartão de altura, então ninguém precisa escolher qual das duas listas ver.
class FocusArenaSection extends ConsumerStatefulWidget {
  const FocusArenaSection({
    super.key,
    required this.tournament,
    required this.athleteTeamIds,
  });

  final TournamentDetail tournament;
  final Set<String> athleteTeamIds;

  @override
  ConsumerState<FocusArenaSection> createState() => _FocusArenaSectionState();
}

class _FocusArenaSectionState extends ConsumerState<FocusArenaSection> {
  final _scroll = ScrollController();

  /// O vídeo está aberto. Uma vez aberto, só o atleta ou o fim da live fecham:
  /// quem assiste à quadra vazia não pode perder o player porque o próximo jogo
  /// começou e a partida ganhou cartão.
  bool _playerOpen = false;

  /// O atleta fechou o vídeo. Vale enquanto a seção viver: o intervalo entre dois
  /// jogos da quadra transmitida não reabre o que ele fechou.
  bool _closedByTap = false;

  /// Aberto pelo "Assistir": aí o vídeo já entra tocando (mudo).
  bool _openedByTap = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _openMatch(String matchId) {
    final id = matchId.trim();
    if (id.isEmpty) return;
    context.pushNamed(
      AppRouteNames.athleteMatchDetail,
      pathParameters: {'matchId': id},
      queryParameters: {AppRoutes.matchDetailFromTournamentQuery: '1'},
    );
  }

  void _toggleWatch() {
    setState(() {
      _playerOpen = !_playerOpen;
      _openedByTap = _playerOpen;
      _closedByTap = !_playerOpen;
    });
    if (!_playerOpen || !_scroll.hasClients) return;
    // O vídeo entra acima do cartão tocado.
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: AppMotion.slow, curve: AppMotion.curve);
    }
  }

  /// Nome da categoria pela oferta do torneio. Categoria fora das ofertas
  /// (torneio legado) devolve vazio, e o rótulo de contexto some sozinho.
  String _categoryNameOf(String categoryId) {
    final id = categoryId.trim();
    if (id.isEmpty) return '';
    for (final offer in widget.tournament.categoryOffers) {
      if (offer.id.trim() == id) return offer.name;
    }
    return '';
  }

  FocusArenaQueueText _queueTextOf(
    TournamentMatchCardViewModel card, {
    required String phase,
  }) {
    final match = card.match;
    // Dupla curta não se parte: com pouco espaço a quebra cai no "×". As longas,
    // ou com a fonte do sistema grande, quebram onde couber.
    final keepsTogether = MediaQuery.textScalerOf(context).scale(10) <= 11;
    String? side(bool isA) {
      final name = focusArenaSideLines(
        match,
        isA ? card.teamA : card.teamB,
        isA: isA,
      )?.join(' ').replaceAll('\u00A0', ' ');
      return name != null && keepsTogether && name.length <= 12
          ? name.replaceAll(' ', '\u00A0')
          : name;
    }

    var a = side(true);
    var b = side(false);
    // No Rei/Rainha da Praia a dupla muda a cada rodada: "Você" esconderia com
    // quem o atleta joga.
    if (!match.isKingOfBeach) {
      switch (matchSideOfAnyTeam(match, widget.athleteTeamIds)) {
        case 'A':
          a = 'Você';
        case 'B':
          (a, b) = ('Você', a);
      }
    }
    // Com uma inscrição só, a fita do atleta não precisa dizer a categoria.
    final ownOnlyCategory =
        widget.athleteTeamIds.length == 1 &&
        matchInvolvesAnyTeam(match, widget.athleteTeamIds);
    return focusArenaQueueTextOf(
      match,
      sideA: a,
      sideB: b,
      categoryName: ownOnlyCategory && !match.isKingOfCourt
          ? ''
          : _categoryNameOf(match.categoryId),
      phase: phase,
      isMine: matchInvolvesAnyTeam(match, widget.athleteTeamIds),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cardsAsync = ref.watch(
      tournamentMatchCardsProvider(widget.tournament.id),
    );

    return FocusPrimaryActionPublisher(
      section: FocusSection.arena,
      action: focusCourtActionOf(
        tournament: widget.tournament,
        cards: cardsAsync.valueOrNull ?? const [],
        athleteTeamIds: widget.athleteTeamIds,
      ),
      child: cardsAsync.when(
        loading: () => const Center(
          child: Padding(
            padding: EdgeInsets.only(top: 60),
            child: CircularProgressIndicator(color: AppColors.brand),
          ),
        ),
        error: (error, stackTrace) => const Padding(
          padding: EdgeInsets.all(AppSpacing.xxl),
          child: Center(
            child: _Note(
              'Não foi possível carregar o que está acontecendo na arena.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: _body,
      ),
    );
  }

  Widget _body(List<TournamentMatchCardViewModel> cards) {
    final byId = {for (final c in cards) c.match.id: c};
    final all = [for (final c in cards) c.match];
    final now = DateTime.now();
    final stream = widget.tournament.liveStream;

    final live = focusArenaLiveOrder(
      liveTournamentMatches(all),
      stream: stream,
      myTeamIds: widget.athleteTeamIds,
    );
    final upcoming = upcomingTournamentMatches(
      all,
      now,
      tournamentRunningToday: tournamentIsEventToday(widget.tournament, now),
    );
    // A fita laranja é a MESMA partida da pílula: chamado fora de ordem, o
    // atleta não pode ler uma quadra na fita e outra no botão. Só com a dele já
    // em jogo (fora da fila) a fita passa para a seguinte.
    final next = pickAthleteFocusNextMatch(all, widget.athleteTeamIds);
    final myNextId = upcoming.any((m) => m.id == next?.id)
        ? next?.id
        : upcoming
              .where((m) => matchInvolvesAnyTeam(m, widget.athleteTeamIds))
              .firstOrNull
              ?.id;

    String phaseOf(TournamentMatch m) => focusArenaPhaseLabel(
      m,
      categoryMatches: [
        for (final o in all)
          if (o.categoryId == m.categoryId) o,
      ],
    );

    // Sem cartão que leve à live (quadra entre jogos, ou live do torneio
    // inteiro), o player abre sozinho: senão a transmissão ficaria sem entrada.
    final hasCameraCard = live.any((m) => focusArenaIsOnCamera(stream, m));
    if (stream == null) {
      _playerOpen = false;
      _openedByTap = false;
    } else if (!hasCameraCard && !_closedByTap) {
      _playerOpen = true;
    }

    final courts = [
      for (final (i, match) in live.indexed)
        FocusArenaLiveCard(
          key: ValueKey('focus-arena-live-${match.id}'),
          card: byId[match.id]!,
          // A seção é do torneio inteiro: a categoria é o que distingue um jogo
          // do outro.
          categoryName: _categoryNameOf(match.categoryId),
          phase: phaseOf(match),
          position: live.length > 1 ? (i + 1, live.length) : null,
          athleteTeamIds: widget.athleteTeamIds,
          onCamera: focusArenaIsOnCamera(stream, match),
          watching: _playerOpen,
          onWatch: _toggleWatch,
          onTap: () => _openMatch(match.id),
        ),
    ];

    // Dentro de uma casca que já limite a largura, a folga aqui é zero.
    return NexaReadableInset(
      builder: (context, inset) => ListView(
        controller: _scroll,
        // Sem corte reto no topo: quem apaga o que sobe é o degradê do cabeçalho.
        clipBehavior: Clip.none,
        padding: EdgeInsets.fromLTRB(
          inset,
          0,
          inset,
          focusBottomClearance(context),
        ),
        children: [
          _Inset(
            child: Semantics(
              header: true,
              child: Text(
                focusArenaTitle(live, streaming: stream != null),
                style: AppTypography.displayL.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (stream != null && _playerOpen)
            Padding(
              key: const Key('focus-arena-stream'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                0,
                AppSpacing.screenH,
                AppSpacing.sm,
              ),
              child: _KeepAlive(
                child: TournamentLiveStreamPlayer(
                  stream: stream,
                  caption: _captionOf(stream, all),
                  autoplay: _openedByTap,
                ),
              ),
            )
          else if (stream != null && !hasCameraCard)
            Padding(
              key: const Key('focus-arena-reopen'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                0,
                AppSpacing.screenH,
                AppSpacing.lg,
              ),
              child: FocusArenaButton(
                glyph: FocusGlyph.play,
                label: 'Assistir transmissão',
                semanticLabel: 'Assistir transmissão',
                color: AppColors.live,
                foreground: AppColors.canvas,
                expand: true,
                big: true,
                onTap: _toggleWatch,
              ),
            ),
          if (live.isEmpty && upcoming.isEmpty)
            const _Inset(
              child: _Note(
                'Nada em quadra e nada na fila por enquanto. Assim que a mesa '
                'liberar os jogos, eles aparecem aqui.',
              ),
            )
          else ...[
            if (live.isEmpty)
              const _Inset(
                child: _Note('Nenhuma partida em quadra neste momento.'),
              )
            else
              FocusArenaCarousel(
                // O bloco do vídeo entra e sai acima dele: sem chave fixa o
                // carrossel seria refeito e voltaria ao primeiro cartão.
                key: const Key('focus-arena-carousel'),
                heightOf: (cardWidth) => FocusArenaLiveCard.heightOf(
                  context,
                  width: cardWidth,
                  cards: courts,
                ),
                children: courts,
              ),
            _Inset(
              child: Padding(
                padding: EdgeInsets.only(
                  // Os pontos do carrossel já afastam o título.
                  top: live.length > 1 ? AppSpacing.md : AppSpacing.xxl,
                  bottom: AppSpacing.sm,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    'A seguir',
                    style: AppTypography.soraRegular(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      height: 28 / 18,
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            if (upcoming.isEmpty)
              const _Inset(child: _Note('Nenhuma partida na fila para hoje.'))
            else
              for (final match in upcoming)
                Padding(
                  key: ValueKey('focus-arena-next-${match.id}'),
                  padding: EdgeInsets.fromLTRB(
                    match.id == myNextId ? AppSpacing.md : AppSpacing.screenH,
                    0,
                    match.id == myNextId ? AppSpacing.md : AppSpacing.screenH,
                    AppSpacing.sm,
                  ),
                  child: FocusArenaQueueStrip(
                    match: match,
                    text: _queueTextOf(byId[match.id]!, phase: phaseOf(match)),
                    isMine: matchInvolvesAnyTeam(match, widget.athleteTeamIds),
                    highlighted: match.id == myNextId,
                    onTap: () => _openMatch(match.id),
                  ),
                ),
          ],
        ],
      ),
    );
  }

  static String _captionOf(
    TournamentLiveStream stream,
    List<TournamentMatch> all,
  ) => stream.courtLabel(
    all.map((m) => (courtId: m.courtId, courtName: m.courtName)),
  );
}

/// Segura o player montado fora da tela: descartado pela lista, ele voltaria
/// recomeçando a live, muda. Fechar o vídeo tira o widget e a WebView junto.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
    child: child,
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.textAlign});

  final String text;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: textAlign,
    style: AppTypography.bodyM.copyWith(color: AppColors.onSurfaceMuted),
  );
}
