import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaTextScale, SumulaType;
import '../../athlete_training/application/athlete_training_providers.dart';
import '../../athlete_training/presentation/athlete_training_find_professor_page.dart'
    show openProfessorProfile;
import '../../messages/presentation/widgets/roda_composer.dart'
    show RodaMeasure;
import '../../professor_mode/presentation/widgets/professor_students_widgets.dart'
    show ProfessorRetryCard;
import '../application/class_directory_providers.dart';
import '../domain/class_directory.dart';
import '../domain/class_directory_logic.dart';
import 'widgets/imersiva/class_card.dart';
import 'widgets/imersiva/class_chip.dart';
import 'widgets/imersiva/class_filter_bar.dart';
import 'widgets/imersiva/class_filters_sheet.dart';
import 'widgets/imersiva/class_header.dart';
import 'widgets/imersiva/class_header_metrics.dart';
import 'widgets/imersiva/class_look.dart';
import 'widgets/imersiva/class_stage_photo.dart';

/// Abre o item do diretório: arena (H4), CT (H5) ou o perfil do professor
/// que já existe (T11).
void openClassProvider(BuildContext context, ClassProvider item) {
  switch (item.kind) {
    case ClassProviderKind.arena:
      context.pushNamed(
        AppRouteNames.classDirectoryArena,
        pathParameters: {'arenaId': item.id},
      );
    case ClassProviderKind.center:
      context.pushNamed(
        AppRouteNames.classDirectoryCenter,
        pathParameters: {'centerId': item.id},
      );
    case ClassProviderKind.professor:
      openProfessorProfile(context, item.id);
  }
}

/// Abaixo disto a tela é baixa: celular deitado.
const double _shortMaxHeight = 480;

/// H2 · Aulas e treinos — arenas com turma, centros de treinamento e
/// professores independentes numa lista só, do mais perto ao mais longe.
///
/// Desenho "Imersiva", irmão da aba Jogar: a foto das aulas no topo, com o
/// título sobre ela; ao rolar, o título sobe para uma barra de vidro e os
/// filtros ficam presos embaixo dela.
class ClassDirectoryPage extends ConsumerStatefulWidget {
  const ClassDirectoryPage({super.key});

  @override
  ConsumerState<ClassDirectoryPage> createState() => _ClassDirectoryPageState();
}

class _ClassDirectoryPageState extends ConsumerState<ClassDirectoryPage>
    with SingleTickerProviderStateMixin {
  final ScrollController _scroll = ScrollController();

  /// A lista nova entra subindo de leve quando um filtro muda.
  late final AnimationController _swap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late final Animation<double> _swapCurve =
      CurvedAnimation(parent: _swap, curve: ClassLook.curve);

  /// Topo encolhido da última montagem, para a lista nova começar logo abaixo.
  double _collapse = 0;

  /// Altura da nota com a linha de resultados: a contagem passa para a barra
  /// quando elas somem.
  double _introHeight = 0;

  @override
  void dispose() {
    _swap.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onFiltersChanged() {
    if (_scroll.hasClients && _scroll.offset > _collapse) {
      _scroll.jumpTo(_collapse);
    }
    if (!MediaQuery.disableAnimationsOf(context)) _swap.forward(from: 0);
  }

  Future<void> _openFilters(List<ClassProvider> all) async {
    final result = await showClassFiltersSheet(
      context,
      initial: ref.read(classDirectoryFiltersProvider),
      all: all,
    );
    if (result != null && mounted) {
      ref.read(classDirectoryFiltersProvider.notifier).state = result;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final origin = ref.watch(athleteSearchOriginProvider);
    // Sem a localização ainda, espera: a ordem muda quando ela chega.
    final async = origin == null
        ? const AsyncValue<List<ClassProvider>>.loading()
        : ref.watch(classDirectoryProvider);
    final filters = ref.watch(classDirectoryFiltersProvider);
    ref.listen(classDirectoryFiltersProvider, (_, _) => _onFiltersChanged());
    final level = ref.watch(athleteClassLevelProvider);
    final all = async.valueOrNull;
    final list = all == null ? null : filterDirectory(all, filters);
    final sports = all == null ? const <String>[] : _sportsOf(all);
    final hasLocation = origin?.lat != null;
    final count = list == null
        ? null
        : '${list.length} ${list.length == 1 ? 'resultado' : 'resultados'}';

    return Scaffold(
      backgroundColor: colors.canvas,
      // Desenhado e aprovado nos tamanhos finais: fora da redução de 90%.
      body: SumulaTextScale(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final padding = MediaQuery.paddingOf(context);
            final inset = NexaContentWidth.insetFor(
              constraints.maxWidth - padding.horizontal,
            );
            final metrics = ClassHeaderMetrics(
              safeTop: padding.top,
              scaler: MediaQuery.textScalerOf(context).clamp(
                maxScaleFactor: ClassHeaderMetrics.maxTextScale,
              ),
              margins: EdgeInsets.only(
                left: padding.left + inset,
                right: padding.right + inset,
              ),
              chipRows: sports.length > 1 ? 2 : 1,
              short: constraints.maxHeight < _shortMaxHeight,
            );
            _collapse = metrics.collapse;
            final gutters = metrics.margins +
                const EdgeInsets.symmetric(horizontal: ClassLook.gutter);

            return Stack(
              fit: StackFit.expand,
              children: [
                ClassStagePhoto(controller: _scroll, metrics: metrics),
                RefreshIndicator(
                  color: AppColors.brand,
                  edgeOffset: metrics.pinnedTop,
                  onRefresh: () => ref.refresh(classDirectoryProvider.future),
                  child: CustomScrollView(
                    key: const Key('class-directory-list'),
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      ClassFilterBar(
                        metrics: metrics,
                        kind: filters.kind,
                        onKind: (kind) => _setFilters(
                          (f) => f.copyWith(kind: () => kind),
                        ),
                        sports: sports.length > 1
                            ? _sportChips(sports, filters)
                            : const [],
                        quick: _quickChips(
                          filters,
                          level: level?.code,
                          all: all ?? const [],
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: RodaMeasure(
                          onHeight: (h) => setState(() => _introHeight = h),
                          child: Padding(
                            padding: metrics.margins +
                                const EdgeInsets.fromLTRB(
                                  ClassLook.textInset,
                                  8,
                                  ClassLook.textInset,
                                  0,
                                ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _Note(
                                  key: const Key('class-directory-note'),
                                  level: level?.label,
                                  hasLocation: hasLocation,
                                ),
                                const SizedBox(height: 14),
                                if (count != null)
                                  _ResultsLine(
                                    count: count,
                                    byDistance: hasLocation,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (list == null)
                        SliverPadding(
                          padding: gutters,
                          sliver: SliverToBoxAdapter(
                            child: async.hasError
                                ? ProfessorRetryCard(
                                    message:
                                        'Não foi possível carregar as aulas.',
                                    onRetry: () =>
                                        ref.invalidate(classDirectoryProvider),
                                  )
                                : const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 48),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: AppColors.brand,
                                      ),
                                    ),
                                  ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: gutters.copyWith(top: 10),
                          sliver: SliverFadeTransition(
                            opacity: Tween<double>(begin: 0.2, end: 1)
                                .animate(_swapCurve),
                            sliver: list.isEmpty
                                ? SliverToBoxAdapter(
                                    child: _rising(
                                      ClassEmptyCard(
                                        all!.isEmpty
                                            ? 'Ainda não há arenas, CTs ou '
                                                'professores com aulas abertas '
                                                'por aqui.'
                                            : 'Nada encontrado com esses '
                                                'filtros.',
                                        key: const Key('class-directory-empty'),
                                      ),
                                    ),
                                  )
                                : SliverList.separated(
                                    itemCount: list.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 12),
                                    itemBuilder: (context, i) => _rising(
                                      _card(list[i], filters, level?.code),
                                    ),
                                  ),
                          ),
                        ),
                      _BottomRoom(
                        collapse: metrics.collapse,
                        min: 40 + MediaQuery.viewPaddingOf(context).bottom,
                      ),
                    ],
                  ),
                ),
                ClassHeader(
                  controller: _scroll,
                  metrics: metrics,
                  title: 'Aulas e treinos',
                  subtitle: _subtitle(origin?.city ?? '', all),
                  count: count,
                  countFrom: metrics.collapse + _introHeight,
                  onBack: () => popOrGo(context, AppRoutes.discover),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _setFilters(DirectoryFilters Function(DirectoryFilters f) change) {
    final notifier = ref.read(classDirectoryFiltersProvider.notifier);
    notifier.state = change(notifier.state);
  }

  List<Widget> _sportChips(List<String> sports, DirectoryFilters filters) => [
        for (final s in sports)
          ClassChip(
            key: Key('class-directory-sport-$s'),
            label: s,
            selected: filters.sport == s,
            onTap: () => _setFilters(
              (f) => f.copyWith(sport: () => f.sport == s ? null : s),
            ),
          ),
      ];

  List<Widget> _quickChips(
    DirectoryFilters filters, {
    required String? level,
    required List<ClassProvider> all,
  }) {
    final on = filters.sheetCount;
    bool isMyLevel(DirectoryFilters f) =>
        f.levels.length == 1 && f.levels.contains(level);
    return [
      ClassChip(
        key: const Key('class-directory-filters'),
        label: 'Filtros',
        semanticLabel:
            on == 0 ? null : 'Filtros, $on ${on == 1 ? 'ligado' : 'ligados'}',
        leading: ClassSlidersIcon.new,
        count: on,
        selected: on > 0,
        tinted: true,
        padding: 12,
        onTap: () => _openFilters(all),
      ),
      ClassChip(
        key: const Key('class-directory-opening'),
        label: 'Com vaga / horário',
        selected: filters.withOpening,
        tinted: true,
        padding: 13,
        onTap: () =>
            _setFilters((f) => f.copyWith(withOpening: !f.withOpening)),
      ),
      ClassChip(
        key: const Key('class-directory-free-trial'),
        label: 'Experimental grátis',
        selected: filters.freeTrial,
        tinted: true,
        padding: 13,
        onTap: () => _setFilters((f) => f.copyWith(freeTrial: !f.freeTrial)),
      ),
      if (level != null)
        ClassChip(
          key: const Key('class-directory-my-level'),
          label: 'Meu nível',
          selected: isMyLevel(filters),
          tinted: true,
          padding: 13,
          onTap: () => _setFilters(
            (f) => f.copyWith(levels: isMyLevel(f) ? const {} : {level}),
          ),
        ),
    ];
  }

  Widget _card(ClassProvider item, DirectoryFilters filters, String? level) =>
      item.kind == ClassProviderKind.professor
          ? ClassProfessorCard(
              item: item,
              onTap: () => openClassProvider(context, item),
            )
          : ClassPlaceCard(
              item: item,
              slot: directoryCardSlot(item, filters),
              athleteLevel: level,
              onTap: () => openClassProvider(context, item),
            );

  Widget _rising(Widget child) => AnimatedBuilder(
        animation: _swapCurve,
        child: child,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 8 * (1 - _swapCurve.value)),
          child: child,
        ),
      );

  static String _subtitle(String city, List<ClassProvider>? all) {
    final parts = <String>[
      if (city.isNotEmpty) city.toUpperCase(),
      if (all != null) ...[
        () {
          final places =
              all.where((i) => i.kind != ClassProviderKind.professor).length;
          return '$places ${places == 1 ? 'LOCAL' : 'LOCAIS'}';
        }(),
        () {
          final profs =
              all.where((i) => i.kind == ClassProviderKind.professor).length;
          return '$profs ${profs == 1 ? 'PROFESSOR' : 'PROFESSORES'}';
        }(),
      ],
    ];
    return parts.isEmpty ? 'PERTO DE VOCÊ' : parts.join(' · ');
  }

  /// Esportes de todos os itens, na ordem em que aparecem mais.
  static List<String> _sportsOf(List<ClassProvider> all) {
    final count = <String, int>{};
    for (final i in all) {
      for (final s in i.sports) {
        count[s] = (count[s] ?? 0) + 1;
      }
    }
    return count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
  }
}

/// Como a lista está ordenada e, com nível no perfil, o que fica em destaque.
class _Note extends StatelessWidget {
  const _Note({super.key, required this.level, required this.hasLocation});

  final String? level;
  final bool hasLocation;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final blue = ClassOriginTone.of(ClassProviderKind.professor, colors).ink;
    final text = switch (level) {
      final level? => TextSpan(
          children: [
            const TextSpan(text: 'Turmas para o seu nível ('),
            TextSpan(
              text: level,
              style: TextStyle(fontWeight: FontWeight.w700, color: blue),
            ),
            TextSpan(
              text: ') aparecem em destaque nos cards'
                  '${hasLocation ? ', do mais perto ao mais longe' : ''}.',
            ),
          ],
        ),
      null => TextSpan(
          text: hasLocation
              ? 'Do mais perto ao mais longe de você.'
              : 'Libere a localização na aba Reservar para ver os mais perto '
                  'de você primeiro.',
        ),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // No meio da primeira linha, qualquer que seja a fonte do sistema.
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(12) * 1.5,
          child: Icon(Icons.info_outline_rounded, size: 16, color: blue),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            text,
            style: SumulaType.sora(12, line: 18, color: ClassLook.soft(colors)),
          ),
        ),
      ],
    );
  }
}

/// "7 resultados" e a ordem da lista.
class _ResultsLine extends StatelessWidget {
  const _ResultsLine({required this.count, required this.byDistance});

  final String count;
  final bool byDistance;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final quiet = ClassLook.quiet(colors);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            liveRegion: true,
            header: true,
            child: Text(
              count,
              key: const Key('class-directory-count'),
              style: SumulaType.sora(
                18,
                line: 26,
                weight: FontWeight.w800,
                spacing: -0.5,
                color: colors.onSurface,
              ),
            ),
          ),
        ),
        if (byDistance) ...[
          Icon(Icons.near_me_rounded, size: 14, color: quiet),
          const SizedBox(width: 5),
        ],
        Text(
          byDistance ? 'Mais perto' : 'Por nome',
          style: SumulaType.sora(
            12.5,
            line: 18,
            weight: FontWeight.w600,
            color: quiet,
          ),
        ),
      ],
    );
  }
}

/// Folga do fim da lista. Com poucos resultados ela cresce até a tela poder
/// rolar os filtros ao topo: a barra não foge do dedo ao trocar de filtro.
class _BottomRoom extends StatelessWidget {
  const _BottomRoom({required this.collapse, required this.min});

  final double collapse;
  final double min;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
        builder: (context, constraints) {
          final missing = constraints.viewportMainAxisExtent +
              collapse -
              constraints.precedingScrollExtent;
          return SliverToBoxAdapter(
            child: SizedBox(height: missing > min ? missing : min),
          );
        },
      );
}
