import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../application/athlete_training_providers.dart';
import '../domain/public_professor.dart';
import 'widgets/find_professor_deck.dart';
import 'widgets/find_professor_dock.dart';
import 'widgets/find_professor_states.dart';
import 'widgets/find_professor_style.dart';
import 'widgets/find_professor_trail.dart';
import 'widgets/professor_contact_request.dart';

/// Abre o perfil do professor (T11).
void openProfessorProfile(BuildContext context, String professorUid) {
  context.pushNamed(
    AppRouteNames.athleteTrainingProfessorProfile,
    pathParameters: {'professorUid': professorUid},
  );
}

/// T13 · Encontrar professor — a vitrine (professores que aparecem no perfil
/// das arenas) como um baralho: um professor por vez, do mais perto ao mais
/// longe quando há GPS. Embaixo, a trilha da ordem e a doca de modalidade e
/// busca por nome/arena/cidade.
class AthleteTrainingFindProfessorPage extends ConsumerStatefulWidget {
  const AthleteTrainingFindProfessorPage({super.key});

  @override
  ConsumerState<AthleteTrainingFindProfessorPage> createState() =>
      _AthleteTrainingFindProfessorPageState();
}

class _AthleteTrainingFindProfessorPageState
    extends ConsumerState<AthleteTrainingFindProfessorPage> {
  final _text = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _sport = '';
  bool _searching = false;
  int _index = 0;

  /// Modalidades da primeira resposta: não somem ao filtrar.
  List<String> _modalities = const [];

  /// Pedidos feitos nesta tela: a busca não diz a quem já se pediu contato.
  final Set<String> _requested = {};
  String? _sendingUid;
  bool _sheetOpen = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _onText(String value) {
    _debounce?.cancel();
    _debounce =
        Timer(const Duration(milliseconds: 400), () => _setQuery(value));
  }

  void _setQuery(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (!mounted || query == _query) return;
    setState(() {
      _query = query;
      _index = 0;
    });
  }

  void _setSport(String sport) {
    if (sport == _sport) return;
    HapticFeedback.selectionClick();
    setState(() {
      _sport = sport;
      _index = 0;
    });
  }

  /// A busca procura em todas as modalidades: o filtro some da doca.
  void _openSearch() {
    setState(() {
      _searching = true;
      if (_sport.isNotEmpty) {
        _sport = '';
        _index = 0;
      }
    });
  }

  void _clear() {
    _debounce?.cancel();
    _text.clear();
    setState(() {
      _searching = false;
      if (_query.isNotEmpty || _sport.isNotEmpty) _index = 0;
      _query = '';
      _sport = '';
    });
  }

  void _goTo(int index) {
    if (index == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = index);
  }

  Future<void> _contact(PublicProfessor p) async {
    FocusScope.of(context).unfocus();
    setState(() => _sheetOpen = true);
    final message = await showProfessorContactSheet(context, p);
    if (!mounted) return;
    setState(() {
      _sheetOpen = false;
      if (message != null) _sendingUid = p.professorUid;
    });
    if (message == null) return;
    final requested = await sendProfessorContactRequest(
      context,
      ref,
      professorUid: p.professorUid,
      name: p.name,
      message: message,
      announce: false,
    );
    if (!mounted) return;
    setState(() {
      _sendingUid = null;
      if (requested) _requested.add(p.professorUid);
    });
  }

  @override
  Widget build(BuildContext context) {
    // A ordem muda quando a localização chega: volta para a primeira carta.
    ref.listen(athleteSearchOriginProvider, (before, now) {
      if (before != now) setState(() => _index = 0);
    });
    final origin = ref.watch(athleteSearchOriginProvider);
    final query = (
      sport: _sport,
      text: _query,
      lat: origin?.lat,
      lng: origin?.lng,
    );
    // Sem a localização ainda, espera.
    final async = origin == null
        ? const AsyncValue<ProfessorSearchResult>.loading()
        : ref.watch(professorSearchProvider(query));
    final result = async.valueOrNull;
    if (result != null && _modalities.isEmpty && result.modalities.isNotEmpty) {
      _modalities = result.modalities;
    }
    final items = result?.items ?? const <PublicProfessor>[];
    final index = items.isEmpty ? 0 : math.min(_index, items.length - 1);

    final status = result != null
        ? 'Sem resultado'
        : async.isLoading
            ? 'Buscando…'
            : null;

    // Com o teclado da busca aberto a doca sobe e a trilha dá lugar à carta.
    final keyboard = _searching && !_sheetOpen
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    final still = MediaQuery.disableAnimationsOf(context);
    final trail = items.isEmpty || keyboard > 0
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _Column(
              margin: 0,
              child: FindProfessorTrail(
                professors: items,
                index: index,
                requested: _requested,
                onSelect: _goTo,
                hint: origin?.lat == null
                    ? 'Libere a localização na aba Reservar para '
                        'ver os mais perto de você primeiro.'
                    : null,
              ),
            ),
          );

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      resizeToAvoidBottomInset: false,
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: FindProfessorMetrics.maxTextScale,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const SizedBox(height: 7),
              _Column(
                child: _Header(
                  index: index,
                  count: items.length,
                  status: status,
                  onGo: _goTo,
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: AnimatedScale(
                  scale: _sheetOpen && !still ? 0.95 : 1,
                  duration: AppMotion.slow,
                  curve: AppMotion.curve,
                  child: _deck(async, query, index),
                ),
              ),
              if (still)
                trail
              else
                AnimatedSize(
                  duration: AppMotion.base,
                  alignment: Alignment.topCenter,
                  child: trail,
                ),
              const SizedBox(height: 10),
              _Column(
                child: FindProfessorDock(
                  modalities: _modalities,
                  sport: _sport,
                  loading: result == null && async.isLoading,
                  searching: _searching,
                  controller: _text,
                  onSport: _setSport,
                  onOpenSearch: _openSearch,
                  onCloseSearch: _clear,
                  onText: _onText,
                  onSubmit: _setQuery,
                ),
              ),
              SizedBox(
                  height: math.max(keyboard + 10, math.max(safeBottom, 16))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _deck(
    AsyncValue<ProfessorSearchResult> async,
    ProfessorSearchQuery query,
    int index,
  ) {
    final result = async.valueOrNull;
    if (result == null && async.hasError && !async.isLoading) {
      return FindProfessorDeckFrame(
        wide: true,
        child: FindProfessorMessageCard(
          title: 'Não foi possível buscar professores.',
          actionKey: const Key('find-professor-retry'),
          actionLabel: 'Tentar de novo',
          onAction: () => ref.invalidate(professorSearchProvider(query)),
        ),
      );
    }
    if (result == null) {
      return const FindProfessorDeckFrame(child: FindProfessorCardSkeleton());
    }
    if (result.items.isEmpty) {
      return FindProfessorDeckFrame(
        wide: true,
        child: FindProfessorMessageCard(
          key: const Key('find-professor-empty'),
          title: 'Nenhum professor encontrado.',
          body: 'Tente outro nome ou outra modalidade.',
          actionKey: const Key('find-professor-clear'),
          actionLabel:
              _query.isNotEmpty ? 'Limpar busca' : 'Ver todas as modalidades',
          onAction: _query.isEmpty && _sport.isEmpty ? null : _clear,
        ),
      );
    }
    return FindProfessorDeck(
      key: ValueKey(query),
      professors: result.items,
      index: index,
      requested: _requested,
      sendingUid: _sendingUid,
      onIndexChanged: _goTo,
      onOpen: (p) => openProfessorProfile(context, p.professorUid),
      onContact: _contact,
    );
  }
}

/// Coluna do cabeçalho e da doca: margem do celular, centralizada no tablet.
class _Column extends StatelessWidget {
  const _Column({
    required this.child,
    this.margin = FindProfessorMetrics.margin,
  });

  final Widget child;
  final double margin;

  @override
  Widget build(BuildContext context) {
    return NexaContentWidth(
      maxWidth: FindProfessorMetrics.maxColumnWidth,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: margin),
        child: child,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.index,
    required this.count,
    required this.status,
    required this.onGo,
  });

  final int index;
  final int count;

  /// No lugar do contador quando não há cartas.
  final String? status;
  final ValueChanged<int> onGo;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        FindProfessorRoundButton(
          key: const Key('find-professor-back'),
          icon: Icons.arrow_back_rounded,
          label: 'Voltar',
          background: colors.deckCard,
          onPressed: () =>
              popOrGo(context, AppRoutes.athleteTrainingProfessors),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Semantics(
                  header: true,
                  child: Text(
                    'Encontrar professor',
                    softWrap: false,
                    style: AppTypography.soraRegular(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      height: 21 / 17,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
              if (count > 0 || status != null) ...[
                const SizedBox(height: 2),
                Semantics(
                  liveRegion: true,
                  child: Text.rich(
                    key: const Key('find-professor-counter'),
                    count == 0
                        ? TextSpan(text: status)
                        : TextSpan(
                            children: [
                              TextSpan(
                                text: '${index + 1}',
                                style: TextStyle(color: colors.onSurface),
                              ),
                              TextSpan(text: ' de $count'),
                            ],
                          ),
                    maxLines: 1,
                    style: AppTypography.mono(
                      fontSize: 13,
                      height: 17 / 13,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        FindProfessorRoundButton(
          key: const Key('find-professor-previous'),
          icon: Icons.chevron_left_rounded,
          label: 'Professor anterior',
          iconSize: 32,
          onPressed: index > 0 ? () => onGo(index - 1) : null,
        ),
        FindProfessorRoundButton(
          key: const Key('find-professor-next'),
          icon: Icons.chevron_right_rounded,
          label: 'Próximo professor',
          iconSize: 32,
          onPressed: index < count - 1 ? () => onGo(index + 1) : null,
        ),
      ],
    );
  }
}
