import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/live_activity/next_match_live_activity_service.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/system_ui_overlay_style.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../data/tournament_announcements_repository.dart';
import '../../data/tournament_inscriptions_repository.dart';
import '../../domain/focus/focus_boot_logic.dart';
import '../../domain/focus/focus_providers.dart';
import '../../domain/tournament_detail_logic.dart';
import '../../domain/tournament_detail_model.dart';
import '../../domain/tournament_detail_tabs_logic.dart';
import '../../domain/tournament_discovery_models.dart';
import '../../domain/tournament_discovery_providers.dart';
import '../../domain/tournament_match.dart';
import '../../domain/tournament_matches_logic.dart';
import '../tournament_predictions_page.dart';
import 'focus_bottom_clearance.dart';
import 'focus_primary_action.dart';
import 'focus_section.dart';
import 'sections/focus_agora_section.dart';
import 'sections/focus_arena_section.dart';
import 'sections/focus_chave_section.dart';
import 'sections/focus_fases_section.dart';
import 'sections/focus_grupo_section.dart';
import 'widgets/focus_boot_loader.dart';
import 'widgets/focus_dock.dart';
import 'widgets/focus_header.dart';

/// Casca do Modo Focus, no visual "Passe": fundo preto em todas as seções, o
/// [FocusHeader] com a barra do dia, o corpo e o [FocusDock] com a pílula da
/// ação principal.
///
/// A AÇÃO PRINCIPAL tem um lugar só na tela, a pílula branca sobre o dock, e
/// quem a preenche é a seção corrente. A casca não conhece ação nenhuma: cada
/// seção envolve o conteúdo num [FocusPrimaryActionPublisher] com a
/// [FocusPrimaryAction] do estado dela (ou `null`, e a pílula some). Hoje só o
/// Agora publica. Grupo, Chave e Arena vão publicar "Quadra N", o atalho para a
/// quadra da próxima partida; o exemplo está no publicador. O conteúdo de toda
/// seção termina em [focusBottomClearance], que já conta a pílula.
///
/// SEMPRE ESCURO, qualquer que seja o tema do app: as seções ainda leem
/// `context.themeColors`, então a casca troca o tema da subárvore em vez de
/// pedir que cada uma saiba disso.
///
/// UMA rota com [IndexedStack], não as quatro aninhadas do portal: lá uma seção
/// sem rota irmã ejeta o atleta para o painel sem erro no console. O
/// `IndexedStack` ainda preserva scroll e estado de cada seção na troca.
///
/// A imersão é a própria rota: o app não envolve telas de atleta em
/// `StatefulShellRoute`, então aqui não há bottom-nav do app para esconder. O
/// que a casca faz é tirar o caminho de volta ao hub — a única saída é o ×.
class FocusShellPage extends ConsumerStatefulWidget {
  const FocusShellPage({
    super.key,
    required this.tournamentId,
    this.initialSection = FocusSection.agora,
  });

  final String tournamentId;
  final FocusSection initialSection;

  @override
  ConsumerState<FocusShellPage> createState() => _FocusShellPageState();
}

class _FocusShellPageState extends ConsumerState<FocusShellPage> {
  /// Piso de exibição da soleira. `tournamentDetailProvider` guarda cache, então
  /// reabrir o Focus resolve em milissegundos e o loader piscaria por um quadro
  /// — pior do que não ter loader nenhum.
  static const Duration _bootMinimumHold = Duration(milliseconds: 600);

  /// Teto. Um stream que nunca emite (offline, sem cache) não pode prender o
  /// atleta: passado o prazo a casca entra e cada seção mostra o próprio
  /// estado.
  static const Duration _bootDeadline = Duration(seconds: 6);

  late FocusSection _section = widget.initialSection;

  bool _minimumHoldElapsed = false;
  bool _deadlineElapsed = false;
  Timer? _holdTimer;
  Timer? _deadlineTimer;

  /// `AppTheme.dark` monta o tema a cada leitura; a casca reconstrói demais para
  /// pagar isso.
  static final ThemeData _dark = AppTheme.dark;

  final _actions = FocusPrimaryActionController();

  /// A Live Activity da próxima partida é pedida uma vez por abertura do Focus.
  bool _liveActivityRequested = false;

  @override
  void initState() {
    super.initState();
    // Abrir o Focus no dia do torneio liga o card na tela bloqueada e na
    // Dynamic Island (iOS). O servidor decide se há partida hoje.
    ref.listenManual<AsyncValue<Map<String, String>>>(
      tournamentUserTeamIdsByCategoryProvider(widget.tournamentId),
      (_, next) => _startNextMatchLiveActivity(next.valueOrNull),
      fireImmediately: true,
    );
    _holdTimer = Timer(_bootMinimumHold, () {
      if (mounted) setState(() => _minimumHoldElapsed = true);
    });
    _deadlineTimer = Timer(_bootDeadline, () {
      if (mounted) setState(() => _deadlineElapsed = true);
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _deadlineTimer?.cancel();
    _actions.dispose();
    super.dispose();
  }

  void _startNextMatchLiveActivity(Map<String, String>? teamIdsByCategory) {
    if (_liveActivityRequested || teamIdsByCategory == null) return;
    final teamIds = athleteTeamIdsForHighlight(teamIdsByCategory);
    if (teamIds.isEmpty) return;
    _liveActivityRequested = true;
    unawaited(
      ref
          .read(nextMatchLiveActivityServiceProvider)
          .startForFocus(tournamentId: widget.tournamentId, teamIds: teamIds),
    );
  }

  /// Sair devolve o atleta à HOME, não ao detalhe do torneio: no dia de jogo a
  /// home é a base da navegação dele.
  void _exit() => context.go(AppRoutes.home);

  /// "Assentou" é chegou OU falhou. Um stream que a regra do Firestore negou
  /// nunca traria dado, e esperar por ele deixaria o passo girando para sempre.
  static bool _settled(AsyncValue<Object?> value) =>
      value.hasValue || value.hasError;

  /// Folha "Ver categoria": quem joga mais de uma escolhe qual o Focus mostra.
  /// A da próxima partida é marcada e escolhê-la volta à escolha automática —
  /// assim o Focus segue a próxima partida de novo quando ela mudar.
  Future<void> _chooseCategory(
    BuildContext context,
    List<TournamentCategoryOffer> categories,
    String? currentId,
  ) async {
    final automatic = ref.read(
      focusAutoCategoryIdProvider(widget.tournamentId),
    );
    final picked = await showProfessorLinksSheet<String>(
      context,
      builder: (sheetContext) => ProfessorLinksSheetBody(
        title: 'Ver categoria',
        subtitle:
            'O grupo, a chave e as partidas do Focus seguem a '
            'categoria escolhida.',
        children: [
          for (final category in categories)
            ProfessorLinksSheetRow(
              key: ValueKey('focus-category-${category.id}'),
              icon: category.id == currentId
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              title: category.name,
              subtitle: category.id == automatic
                  ? 'Da sua próxima partida'
                  : 'Você também está inscrito',
              onTap: () => Navigator.of(sheetContext).pop(category.id),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    ref.read(focusCategoryChoiceProvider(widget.tournamentId).notifier).state =
        picked == automatic ? null : picked;
  }

  static ({bool groupsComplete, bool hasKnockout}) _categoryStage(
    List<TournamentMatch> matches,
    String? categoryId,
  ) => (
    groupsComplete: categoryGroupStageComplete([
      for (final m in matches)
        if (m.categoryId == categoryId) m,
    ]),
    hasKnockout:
        categoryId != null &&
        bracketMatchesForCategory(matches, categoryId).isNotEmpty,
  );

  TournamentCategoryOffer? _offer(TournamentDetail? tournament, String? id) {
    if (tournament == null || id == null) return null;
    for (final offer in tournament.categoryOffers) {
      if (offer.id == id) return offer;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // As mesmas famílias que as seções observam — o Riverpod compartilha a
    // assinatura, então observar aqui não abre um segundo listener no Firestore.
    final detailAsync = ref.watch(
      tournamentDetailProvider(widget.tournamentId),
    );
    final teamIdsAsync = ref.watch(
      tournamentUserTeamIdsByCategoryProvider(widget.tournamentId),
    );

    // `select` porque a casca só precisa saber SE o passo assentou. Observar o
    // valor faria a casca inteira — cabeçalho, nav e as três seções do
    // `IndexedStack` — reconstruir a cada ponto marcado no torneio.
    final nextMatchSettled = ref.watch(
      tournamentMatchCardsProvider(widget.tournamentId).select(_settled),
    );
    final announcementsSettled = ref.watch(
      tournamentAnnouncementsProvider(widget.tournamentId).select(_settled),
    );

    final tournament = detailAsync.valueOrNull;
    final categoryId = ref.watch(focusCategoryIdProvider(widget.tournamentId));
    final teamIdsByCategory =
        teamIdsAsync.valueOrNull ?? const <String, String>{};
    final athleteTeamIds = athleteTeamIdsForHighlight(teamIdsByCategory);

    final progress = FocusBootProgress({
      if (nextMatchSettled) FocusBootStep.nextMatch,
      if (tournament != null && _settled(teamIdsAsync)) FocusBootStep.journey,
      if (announcementsSettled) FocusBootStep.announcements,
    });
    final showBoot = shouldShowFocusBoot(
      hasTournament: tournament != null,
      progress: progress,
      minimumHoldElapsed: _minimumHoldElapsed,
      deadlineElapsed: _deadlineElapsed,
    );

    // O detalhe assentou sem torneio: id errado, torneio removido ou regra
    // negada. Sem isto a soleira ficaria girando para sempre.
    final unavailable = tournament == null && _settled(detailAsync);

    final offer = _offer(tournament, categoryId);
    final registeredCategories = ref.watch(
      focusRegisteredCategoriesProvider(widget.tournamentId),
    );
    final isDouble =
        offer != null && isDoubleEliminationBracketFormat(offer.bracketFormat);
    // Das partidas a casca só usa o que decide as abas; `select` pelo mesmo
    // motivo dos passos da soleira.
    final (:groupsComplete, :hasKnockout) = ref.watch(
      tournamentMatchCardsProvider(widget.tournamentId).select(
        (cards) => _categoryStage([
          for (final c in cards.valueOrNull ?? const []) c.match,
        ], categoryId),
      ),
    );
    final sections = visibleFocusSections(
      isDoubleElimination: isDouble,
      groupsComplete: groupsComplete,
      hasKnockoutBracket: hasKnockout,
      isKingOfBeach: offer?.isKingOfBeach ?? false,
    );

    // A seção corrente pode sair da lista quando o formato resolve (ex.: entrou
    // por deep link em `grupo` e a categoria é dupla eliminação). Cai na
    // primeira, em vez de mostrar uma aba que a nav não tem.
    final current = sections.contains(_section) ? _section : sections.first;

    final canSwitchCategory = registeredCategories.length >= 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(Brightness.dark),
      child: Theme(
        data: _dark.copyWith(platform: Theme.of(context).platform),
        child: FocusPrimaryActionScope(
          controller: _actions,
          // O contexto de dentro do tema: a folha "Ver categoria" abre escura.
          child: Builder(
            builder: (context) => Scaffold(
              backgroundColor: AppColors.canvas,
              extendBody: true,
              // O `Scaffold` zera o `viewPadding` de baixo do corpo quando há
              // barra inferior, e `focusBottomClearance` precisa dele: sem
              // isto a folga sai menor que a pílula em aparelho com home
              // indicator.
              body: Builder(
                builder: (inner) => MediaQuery(
                  data: MediaQuery.of(
                    inner,
                  ).copyWith(viewPadding: MediaQuery.viewPaddingOf(context)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(
                          top: FocusHeader.heightOf(context),
                        ),
                        child: switch ((unavailable, showBoot, tournament)) {
                          (true, _, _) => const _TournamentUnavailable(),
                          (_, _, null) || (_, true, _) => FocusBootLoader(
                            progress: progress,
                            tournamentName: tournament?.name,
                          ),
                          (_, _, final TournamentDetail loaded) => IndexedStack(
                            index: sections.indexOf(current),
                            sizing: StackFit.expand,
                            children: [
                              for (final section in sections)
                                // As seções escondidas continuam montadas; sem isto
                                // o halo do Agora pediria quadros na Arena.
                                TickerMode(
                                  enabled: section == current,
                                  child: _sectionBody(
                                    context,
                                    section,
                                    loaded,
                                    categoryId,
                                    athleteTeamIds,
                                  ),
                                ),
                            ],
                          ),
                        },
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        right: 0,
                        child: FocusHeader(
                          tournament: tournament,
                          tournamentId: widget.tournamentId,
                          athleteTeamIds: athleteTeamIds,
                          categoryName: offer?.name,
                          onExit: _exit,
                          onCategoryTap: canSwitchCategory
                              ? () => _chooseCategory(
                                  context,
                                  registeredCategories,
                                  categoryId,
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              bottomNavigationBar: FocusDock(
                sections: sections,
                current: current,
                onSelect: (section) => setState(() => _section = section),
                actions: _actions,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionBody(
    BuildContext context,
    FocusSection section,
    TournamentDetail tournament,
    String? categoryId,
    Set<String> athleteTeamIds,
  ) {
    // O Agora já se afasta do cabeçalho; as outras começam coladas no topo e
    // ficariam sob o degradê dele.
    if (section != FocusSection.agora) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: _plainSectionBody(
          context,
          section,
          tournament,
          categoryId,
          athleteTeamIds,
        ),
      );
    }
    return FocusAgoraSection(
      tournament: tournament,
      categoryId: categoryId,
      athleteTeamIds: athleteTeamIds,
    );
  }

  Widget _plainSectionBody(
    BuildContext context,
    FocusSection section,
    TournamentDetail tournament,
    String? categoryId,
    Set<String> athleteTeamIds,
  ) {
    return switch (section) {
      FocusSection.agora => const SizedBox.shrink(),
      FocusSection.grupo =>
        categoryId == null
            ? const _NoCategory()
            : FocusGrupoSection(
                tournament: tournament,
                categoryId: categoryId,
                athleteTeamIds: athleteTeamIds,
              ),
      FocusSection.chave =>
        categoryId == null
            ? const _NoCategory()
            : FocusChaveSection(tournament: tournament, categoryId: categoryId),
      FocusSection.fases =>
        categoryId == null
            ? const _NoCategory()
            : FocusFasesSection(
                tournament: tournament,
                categoryId: categoryId,
                athleteTeamIds: athleteTeamIds,
              ),
      // Sem guarda de categoria: a Arena olha o torneio inteiro, e é o que
      // sobra para quem foi eliminado ou ainda não entrou em quadra.
      FocusSection.arena => FocusArenaSection(
        tournament: tournament,
        athleteTeamIds: athleteTeamIds,
      ),
      // Também sem guarda de categoria: os palpites são do torneio INTEIRO, a
      // mesma lista da rota `/torneios/:id/palpites`. `embedded` tira o
      // scaffold próprio da tela — a casca já tem cabeçalho e nav.
      FocusSection.palpites => TournamentPredictionsPage(
        tournamentId: tournament.id,
        embedded: true,
        bottomPadding: focusBottomClearance(context),
      ),
    };
  }
}

/// O torneio assentou sem dado: id errado, removido ou regra negada.
///
/// A saída é o × do cabeçalho, que continua na tela durante todo o Focus — por
/// isso a cópia aponta para ele em vez de prometer um botão de tentar de novo
/// que a casca não tem.
class _TournamentUnavailable extends StatelessWidget {
  const _TournamentUnavailable();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Center(
        child: Text(
          'Não foi possível carregar este torneio. Toque no × para voltar e '
          'tentar de novo.',
          textAlign: TextAlign.center,
          style: AppTypography.bodyM.copyWith(color: AppColors.onSurfaceMuted),
        ),
      ),
    );
  }
}

/// Sem categoria resolvida não dá para desenhar grupo nem chave: as duas
/// derivam de `poolId`/`round` DENTRO de uma categoria.
class _NoCategory extends StatelessWidget {
  const _NoCategory();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Text(
        'Assim que você tiver partida numa categoria, o grupo e a chave dela '
        'aparecem aqui.',
        textAlign: TextAlign.center,
        style: AppTypography.bodyM.copyWith(color: AppColors.onSurfaceMuted),
      ),
    );
  }
}
