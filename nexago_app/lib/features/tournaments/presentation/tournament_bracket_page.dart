import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_status_views.dart';
import '../data/tournament_inscriptions_repository.dart';
import '../domain/tournament_bracket_rounds.dart';
import '../domain/tournament_bracket_trail.dart';
import '../domain/tournament_category_key.dart';
import '../domain/tournament_detail_logic.dart';
import '../domain/tournament_detail_model.dart';
import '../domain/tournament_discovery_models.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_match_card_view_model.dart';
import '../domain/tournament_matches_logic.dart';
import 'widgets/bracket_page/bracket_page_content.dart';
import 'widgets/tournament_detail/tournament_detail_category_chips.dart';
import 'widgets/tournament_detail/tournament_detail_subpage_scaffold.dart';

/// "Chave e Jogos": a trilha do atleta para quem joga a categoria e a chave
/// completa para todo mundo.
///
/// A página só resolve dados (categoria, partidas, equipes do atleta) e
/// navegação; o que alterna entre as duas visões é o [BracketPageContent].
class TournamentBracketPage extends ConsumerStatefulWidget {
  const TournamentBracketPage({
    super.key,
    required this.tournamentId,
    this.now = DateTime.now,
  });

  final String tournamentId;

  /// Relógio injetável: contagem do próximo jogo e "hoje".
  final DateTime Function() now;

  @override
  ConsumerState<TournamentBracketPage> createState() =>
      _TournamentBracketPageState();
}

class _TournamentBracketPageState extends ConsumerState<TournamentBracketPage> {
  static const _title = 'Chave e Jogos';

  String? _categoryId;
  bool _initializedCategoryFromRoute = false;

  /// As equipes do atleta não chegaram a tempo: segue como espectador.
  bool _gaveUpOnTeams = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initializedCategoryFromRoute) return;
    _initializedCategoryFromRoute = true;
    final fromRoute =
        GoRouterState.of(context).uri.queryParameters['categoryId']?.trim();
    if (fromRoute != null && fromRoute.isNotEmpty) {
      _categoryId = fromRoute;
    }
  }

  void _openMatchDetail(String matchId) {
    final id = matchId.trim();
    if (id.isEmpty) return;
    context.pushNamed(
      AppRouteNames.athleteMatchDetail,
      pathParameters: {'matchId': id},
      queryParameters: {AppRoutes.matchDetailFromTournamentQuery: '1'},
    );
  }

  void _openInteractiveBracket(String categoryId) {
    context.pushNamed(
      AppRouteNames.tournamentDoubleEliminationBracket,
      pathParameters: {
        'tournamentId': widget.tournamentId,
        'categoryId': categoryId,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = tournamentDetailProvider(widget.tournamentId);

    return ref.watch(provider).when(
          skipError: true,
          loading: () => const TournamentDetailSubpageScaffold(
            title: _title,
            body: AppLoadingView(),
          ),
          error: (error, _) => TournamentDetailSubpageScaffold(
            title: _title,
            body: _BracketError(
              error: error,
              logReason: 'torneio:chave',
              onRetry: () => ref.invalidate(provider),
            ),
          ),
          data: (tournament) => TournamentDetailSubpageScaffold(
            title: _title,
            actions: [
              if (tournament != null)
                _PredictionsButton(tournamentId: widget.tournamentId),
            ],
            body: tournament == null
                ? const _ScrollableStatus(
                    child: AppEmptyView(
                      icon: Icons.search_off_rounded,
                      title: 'Torneio não encontrado.',
                      subtitle: 'Ele pode ter sido removido pelo organizador.',
                    ),
                  )
                : _buildTournament(tournament),
          ),
        );
  }

  Widget _buildTournament(TournamentDetail tournament) {
    final offers = tournament.categoryOffers;
    if (offers.isEmpty) {
      return const _ScrollableStatus(
        child: AppEmptyView(
          icon: Icons.grid_view_rounded,
          title: 'Sem categorias',
          subtitle: 'As categorias ainda não foram publicadas.',
        ),
      );
    }

    final offer = offerForCategoryKey(offers, _categoryId ?? '') ?? offers.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (offers.length > 1)
          TournamentDetailCategoryChips(
            offers: offers,
            selectedId: offer.id,
            onSelected: (id) => setState(() => _categoryId = id),
          ),
        Expanded(child: _buildCategory(offers, offer)),
      ],
    );
  }

  Widget _buildCategory(
    List<TournamentCategoryOffer> offers,
    TournamentCategoryOffer offer,
  ) {
    final cardsProvider = tournamentMatchCardsProvider(widget.tournamentId);
    final teamIds = ref.watch(
      tournamentUserTeamIdsByCategoryProvider(widget.tournamentId),
    );

    return ref.watch(cardsProvider).when(
          // Falha passageira não apaga a chave que já está na tela.
          skipError: true,
          loading: _CategoryLoading.new,
          error: (error, _) => _BracketError(
            error: error,
            logReason: 'torneio:chave:partidas',
            onRetry: () => ref.invalidate(cardsProvider),
          ),
          data: (cards) {
            // Sem saber quem é o atleta, a tela abriria na chave completa e
            // trocaria para a trilha debaixo do dedo dele um instante depois.
            // Mas a consulta lê todas as inscrições do torneio: com teto, quem
            // só assiste não fica preso nela. Se falhar, idem.
            if (!teamIds.hasValue && !teamIds.hasError && !_gaveUpOnTeams) {
              return _CategoryLoading(
                onTeamsTimeout: () => setState(() => _gaveUpOnTeams = true),
              );
            }
            return _buildContent(
              offer: offer,
              cards: [
                // Torneio legado grava o NOME da categoria na partida.
                for (final card in cards)
                  if (offerForCategoryKey(offers, card.match.categoryId)?.id ==
                      offer.id)
                    card,
              ],
              athleteTeamIds: athleteTeamIdsForHighlight(
                teamIds.valueOrNull ?? const {},
              ),
            );
          },
        );
  }

  Widget _buildContent({
    required TournamentCategoryOffer offer,
    required List<TournamentMatchCardViewModel> cards,
    required Set<String> athleteTeamIds,
  }) {
    final matches = [for (final card in cards) card.match];
    final rounds = buildBracketRounds(
      categoryMatches: matches,
      athleteTeamIds: athleteTeamIds,
      includeGroups: categoryHasGroupsPhase(offer),
    );
    if (rounds.isEmpty) {
      return _ScrollableStatus(
        child: matches.isEmpty
            ? const AppEmptyView(
                icon: Icons.account_tree_outlined,
                title: 'Chave ainda não publicada',
                subtitle: 'Quando o organizador gerar os jogos desta '
                    'categoria, eles aparecerão aqui.',
              )
            // Rei/Rainha da Praia, King of the Court: há jogos, mas ninguém
            // avança de um para outro. Prometer uma chave seria mentira.
            : const AppEmptyView(
                icon: Icons.account_tree_outlined,
                title: 'Esta categoria não tem chave',
                subtitle: 'Os jogos dela ficam na página da categoria, '
                    'no torneio.',
              ),
      );
    }

    final hasInteractiveBracket =
        isDoubleEliminationBracketFormat(offer.bracketFormat) &&
            rounds.phases.any((p) => p.kind != BracketRoundsPhaseKind.groups);
    return BracketPageContent(
      // Outra categoria é outra leitura: a visão e o foco recomeçam.
      key: ValueKey(offer.id),
      trail: buildBracketTrail(
        categoryMatches: matches,
        athleteTeamIds: athleteTeamIds,
      ),
      rounds: rounds,
      cardsById: {for (final card in cards) card.match.id: card},
      athleteTeamIds: athleteTeamIds,
      now: widget.now,
      onOpenMatch: _openMatchDetail,
      onOpenInteractiveBracket: hasInteractiveBracket
          ? () => _openInteractiveBracket(offer.id)
          : null,
    );
  }
}

/// Carregamento da categoria. [onTeamsTimeout] entra quando as partidas já
/// chegaram e só faltam as equipes do atleta: aí a espera passa a ter prazo.
///
/// Um widget só para as duas etapas, senão o indicador recomeçaria a entrada
/// no meio do caminho.
class _CategoryLoading extends StatefulWidget {
  const _CategoryLoading({this.onTeamsTimeout});

  final VoidCallback? onTeamsTimeout;

  @override
  State<_CategoryLoading> createState() => _CategoryLoadingState();
}

class _CategoryLoadingState extends State<_CategoryLoading> {
  static const _teamsLimit = Duration(milliseconds: 1500);

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startIfNeeded();
  }

  @override
  void didUpdateWidget(_CategoryLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    _startIfNeeded();
  }

  void _startIfNeeded() {
    if (widget.onTeamsTimeout == null) return;
    _timer ??= Timer(_teamsLimit, () => widget.onTeamsTimeout?.call());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const AppLoadingView();
}

class _BracketError extends StatelessWidget {
  const _BracketError({
    required this.error,
    required this.logReason,
    required this.onRetry,
  });

  final Object error;
  final String logReason;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _ScrollableStatus(
      child: AppErrorView(
        title: 'Algo deu errado',
        message: friendlyErrorMessage(
          error,
          action: 'Não foi possível carregar a chave',
          logReason: logReason,
        ),
        onRetry: onRetry,
      ),
    );
  }
}

/// Mensagem centralizada que rola quando não cabe (texto ampliado, celular
/// deitado) em vez de estourar.
class _ScrollableStatus extends StatelessWidget {
  const _ScrollableStatus({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: EdgeInsets.only(bottom: bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - bottom).clamp(
              0,
              double.infinity,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Atalho no app bar da chave pra tela "Palpites" (feature #5 — torcida
/// palpita quem vence cada partida agendada e o campeão).
class _PredictionsButton extends StatelessWidget {
  const _PredictionsButton({required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.themeColors.surfaceRaised,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => context.pushNamed(
          AppRouteNames.tournamentPredictions,
          pathParameters: {'tournamentId': tournamentId},
        ),
        borderRadius: BorderRadius.circular(12),
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.emoji_events_outlined, size: 22),
        ),
      ),
    );
  }
}
