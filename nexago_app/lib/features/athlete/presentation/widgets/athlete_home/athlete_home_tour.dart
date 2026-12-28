import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../../../../core/observability/analytics_log.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../data/athlete_home_tour_store.dart';
import '../../../domain/athlete_profile_providers.dart';
import '../../../domain/athlete_shell_providers.dart';

/// O que o tour da Início destaca, na ordem em que aparece.
enum AthleteHomeTourTarget {
  account,
  notifications,
  tournaments,
  ranking,
  blog,
  focus,
  navBar,
}

class AthleteHomeTourStep {
  const AthleteHomeTourStep({
    required this.target,
    required this.title,
    required this.body,
    this.tab = 0,
    this.navSlot,
    this.holePadding = 8,
    this.holeRadius = 16,
    this.bodyWithoutTarget,
    this.since = 1,
  });

  final AthleteHomeTourTarget target;
  final String title;
  final String body;

  /// Texto para quando o alvo não está na tela. Com ele, o passo aparece
  /// mesmo assim — sem recorte, só a explicação; sem ele, o passo é pulado.
  final String? bodyWithoutTarget;

  /// Versão do tour em que o passo entrou: quem já viu uma versão anterior
  /// vê só os passos mais novos que ela.
  final int since;

  bool get showsWithoutTarget => bodyWithoutTarget != null;

  /// Aba da casca do atleta onde o alvo mora. O tour troca para ela antes do
  /// passo: mostrar o card do Ranking com o atleta na Início não ensinaria
  /// onde ele fica.
  final int tab;

  /// Com alvo [AthleteHomeTourTarget.navBar], destaca só a fatia desta aba
  /// da barra (as abas dividem a cápsula em partes iguais).
  final int? navSlot;

  final double holePadding;
  final double holeRadius;
}

/// Os passos: os atletas não achavam o menu da conta no avatar, nem sabiam
/// onde alugar quadra, achar torneios ou ver o ranking. Torneios e ranking
/// levam até o Hub; a quadra fica no botão Jogar da barra — o passo aponta a
/// barra sem abrir a aba, que pode estar no mapa (outra view nativa junto da
/// barra nativa, e o iOS compõe mal o que é Flutter por cima das duas; ver
/// `nexaPopupRouteDepth`).
const athleteHomeTourSteps = [
  AthleteHomeTourStep(
    target: AthleteHomeTourTarget.account,
    title: 'Sua conta fica aqui',
    body: 'Toque na sua foto para abrir o perfil, as configurações e trocar '
        'de papel. Ela fica no topo da Início.',
    holeRadius: 999,
  ),
  AthleteHomeTourStep(
    target: AthleteHomeTourTarget.notifications,
    title: 'Avisos e convites',
    body: 'Convites de dupla, confirmações de reserva e novidades dos seus '
        'torneios chegam no sino.',
  ),
  AthleteHomeTourStep(
    target: AthleteHomeTourTarget.navBar,
    navSlot: athleteShellJogarTabIndex,
    title: 'Tudo pra jogar',
    body: 'Toque em Jogar para reservar quadra, entrar num clubinho, chamar '
        'alguém pro jogo e achar torneios.',
    holePadding: -4,
    holeRadius: 999,
  ),
  AthleteHomeTourStep(
    target: AthleteHomeTourTarget.tournaments,
    title: 'Torneios e ligas',
    body: 'No Hub ficam os torneios com inscrição aberta e as ligas. É por '
        'aqui que você se inscreve com a sua dupla.',
    tab: athleteShellCompeteTabIndex,
    holePadding: 4,
    holeRadius: 20,
  ),
  AthleteHomeTourStep(
    target: AthleteHomeTourTarget.ranking,
    title: 'Ranking',
    body: 'Veja sua posição e a pontuação da temporada, por esporte e '
        'categoria.',
    tab: athleteShellCompeteTabIndex,
    holePadding: 4,
    holeRadius: 20,
  ),
  AthleteHomeTourStep(
    target: AthleteHomeTourTarget.blog,
    title: 'Blog do nexaGO',
    body: 'Notícias, dicas de treino e regras do jogo. Salve os posts para '
        'ler depois e mande sua dúvida nos comentários.',
    bodyWithoutTarget: 'No Hub tem o Blog do nexaGO: notícias, dicas de '
        'treino e regras do jogo. Salve os posts para ler depois e mande sua '
        'dúvida nos comentários.',
    tab: athleteShellCompeteTabIndex,
    since: 5,
    holePadding: 4,
    holeRadius: 20,
  ),
  // O card do Focus só existe no dia do torneio, e o tour quase nunca cai
  // nesse dia: sem o card, o passo explica onde ele vai aparecer.
  AthleteHomeTourStep(
    target: AthleteHomeTourTarget.focus,
    title: 'Modo Focus no dia do torneio',
    body: 'Quanto falta para a sua partida, a quadra e o adversário. Deslize '
        'para entrar: o app fica só com o seu dia e avisa quando a mesa '
        'chamar.',
    bodyWithoutTarget: 'No dia em que você joga, aparece um card no topo da '
        'Início com quanto falta para a sua partida, a quadra e o adversário. '
        'Deslize nele para entrar no Modo Focus: o app fica só com o seu dia '
        'e avisa quando a mesa chamar.',
    since: 4,
    holePadding: 4,
    holeRadius: 24,
  ),
  AthleteHomeTourStep(
    target: AthleteHomeTourTarget.navBar,
    title: 'Navegue pelas abas',
    body: 'Início, Agenda, Reservar, Hub e mais: toque numa aba para trocar '
        'de seção.',
    holePadding: 0,
    holeRadius: 32,
  ),
];

/// Marca um widget como alvo do tour. Sem `GlobalKey` de propósito: a casca
/// do atleta pode aparecer duas vezes na pilha, e chave global repetida
/// derruba a árvore. Aqui o último alvo montado vence.
class AthleteHomeTourAnchor extends StatefulWidget {
  const AthleteHomeTourAnchor({
    super.key,
    required this.target,
    required this.child,
    this.coveredInsets,
  });

  final AthleteHomeTourTarget target;
  final Widget child;

  /// Quanto a tela do alvo cobre da própria lista, a partir das bordas (faixa
  /// fixa no topo, doca embaixo). Com ele, [reveal] deixa o alvo inteiro no
  /// vão que sobra; sem ele, vale a folga padrão da barra.
  final EdgeInsets? coveredInsets;

  /// Retângulo do alvo em coordenadas globais; `null` quando ele não está
  /// montado ou ainda não passou pelo layout.
  static Rect? rectOf(AthleteHomeTourTarget target) {
    final box = _anchors[target]?.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Fatia [slot] de [count] partes iguais de [bar]: na horizontal na barra
  /// inferior, na vertical na barra lateral do tablet (mais alta que larga).
  static Rect slotOf(Rect bar, int slot, int count) {
    if (bar.height > bar.width) {
      final height = bar.height / count;
      return Rect.fromLTWH(
          bar.left, bar.top + height * slot, bar.width, height);
    }
    final width = bar.width / count;
    return Rect.fromLTWH(bar.left + width * slot, bar.top, width, bar.height);
  }

  /// Rola a lista do alvo até ele aparecer, se estiver fora da tela (o Hub
  /// pode ter ficado rolado da última visita).
  static void reveal(AthleteHomeTourTarget target) {
    final anchor = _anchors[target];
    final rect = rectOf(target);
    if (anchor == null || rect == null) return;
    final context = anchor.context;
    final screen = MediaQuery.sizeOf(context);
    final covered = anchor.widget.coveredInsets;
    if (covered != null) {
      _revealWithin(
        context,
        rect,
        top: covered.top,
        bottom: screen.height - covered.bottom,
      );
      return;
    }
    final insets = MediaQuery.paddingOf(context);
    // Folga embaixo pra barra flutuante.
    final visible =
        rect.top >= insets.top && rect.bottom <= screen.height - 120;
    if (visible) return;
    Scrollable.ensureVisible(context, alignment: 0.1);
  }

  /// Rola só o necessário para [rect] caber entre [top] e [bottom]; maior que
  /// o vão, encosta no topo.
  static void _revealWithin(
    BuildContext context,
    Rect rect, {
    required double top,
    required double bottom,
  }) {
    final double delta;
    if (rect.top < top || rect.height > bottom - top) {
      delta = rect.top - top;
    } else if (rect.bottom > bottom) {
      delta = rect.bottom - bottom;
    } else {
      return;
    }
    final position = Scrollable.maybeOf(context)?.position;
    position?.jumpTo(
      (position.pixels + delta)
          .clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  static final _anchors =
      <AthleteHomeTourTarget, _AthleteHomeTourAnchorState>{};

  @override
  State<AthleteHomeTourAnchor> createState() => _AthleteHomeTourAnchorState();
}

class _AthleteHomeTourAnchorState extends State<AthleteHomeTourAnchor> {
  @override
  void initState() {
    super.initState();
    AthleteHomeTourAnchor._anchors[widget.target] = this;
  }

  @override
  void didUpdateWidget(AthleteHomeTourAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target == widget.target) return;
    _unregister(oldWidget.target);
    AthleteHomeTourAnchor._anchors[widget.target] = this;
  }

  @override
  void dispose() {
    _unregister(widget.target);
    super.dispose();
  }

  void _unregister(AthleteHomeTourTarget target) {
    if (identical(AthleteHomeTourAnchor._anchors[target], this)) {
      AthleteHomeTourAnchor._anchors.remove(target);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Abre o tour por cima da tela, numa camada do `Overlay` raiz — de
/// propósito NÃO é uma rota: qualquer rota por cima apaga a barra nativa do
/// iOS (o plugin some com ela quando a rota da casca deixa de ser a atual) e
/// a casca troca para a cápsula Flutter. O tour precisa mostrar a barra de
/// verdade, a mesma que o atleta vai usar.
///
/// [onShowTab] troca a aba da casca para os passos que moram em outra aba;
/// sem ele, esses passos ficam de fora. [navSlotCount] é quantas abas a barra
/// tem, para recortar a fatia de uma delas.
///
/// [onStep] avisa cada passo que aparece (1 = abriu) e [onFinish], uma vez,
/// como o tour terminou — é por eles que a casca registra o analytics.
Future<void> showAthleteHomeTour(
  BuildContext context, {
  List<AthleteHomeTourStep> steps = athleteHomeTourSteps,
  ValueChanged<int>? onShowTab,
  int navSlotCount = 5,
  AthleteHomeTourStepCallback? onStep,
  AthleteHomeTourFinishCallback? onFinish,
}) {
  // Só os passos com alvo montado (a `IndexedStack` da casca monta todas as
  // abas): o contador "1 de 6" não pode pular número.
  final visible = steps
      .where((s) => s.tab == 0 || onShowTab != null)
      .where(
        (s) =>
            s.showsWithoutTarget ||
            AthleteHomeTourAnchor.rectOf(s.target) != null,
      )
      .toList(growable: false);
  if (visible.isEmpty) return Future.value();

  final done = Completer<void>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => AthleteHomeTourOverlay(
      steps: visible,
      onShowTab: onShowTab,
      navSlotCount: navSlotCount,
      onStep: onStep,
      onFinish: onFinish,
      onClose: () {
        entry.remove();
        entry.dispose();
        done.complete();
      },
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
  return done.future;
}

/// Como o tour terminou: no Entendi do último passo, no Pular ou no voltar
/// do Android.
enum AthleteHomeTourResult { completed, skipped, back }

/// Passo [step] (1 = o primeiro) de [total] apareceu, destacando [target].
typedef AthleteHomeTourStepCallback = void Function(
  int step,
  int total,
  AthleteHomeTourTarget target,
);

/// O tour terminou com [result] no passo [step] de [total].
typedef AthleteHomeTourFinishCallback = void Function(
  AthleteHomeTourResult result,
  int step,
  int total,
);

class AthleteHomeTourOverlay extends StatefulWidget {
  const AthleteHomeTourOverlay({
    super.key,
    required this.steps,
    required this.onClose,
    this.onShowTab,
    this.navSlotCount = 5,
    this.onStep,
    this.onFinish,
  });

  final List<AthleteHomeTourStep> steps;

  /// Chamado uma vez, depois do fade de saída.
  final VoidCallback onClose;
  final ValueChanged<int>? onShowTab;
  final int navSlotCount;
  final AthleteHomeTourStepCallback? onStep;
  final AthleteHomeTourFinishCallback? onFinish;

  @override
  State<AthleteHomeTourOverlay> createState() => _AthleteHomeTourOverlayState();
}

class _AthleteHomeTourOverlayState extends State<AthleteHomeTourOverlay> {
  var _index = 0;
  var _tab = 0;
  var _visible = false;
  var _closing = false;

  @override
  void initState() {
    super.initState();
    _prepare(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
  }

  bool get _isLast => _index >= widget.steps.length - 1;

  /// Troca de aba e rola até o alvo antes de desenhar o recorte.
  void _prepare(int index) {
    final step = widget.steps[index];
    widget.onStep?.call(index + 1, widget.steps.length, step.target);
    final showTab = widget.onShowTab;
    if (step.tab != _tab && showTab != null) {
      _tab = step.tab;
      if (index == 0) {
        // Do initState: trocar a aba agora mexeria no provider da casca no
        // meio do build. Acontece quando o único passo novo mora no Hub.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showTab(step.tab);
        });
      } else {
        showTab(step.tab);
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AthleteHomeTourAnchor.reveal(step.target);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    });
  }

  void _next() {
    if (_isLast) {
      _close(AthleteHomeTourResult.completed);
      return;
    }
    setState(() => _index++);
    _prepare(_index);
  }

  void _close(AthleteHomeTourResult result) {
    if (_closing) return;
    widget.onFinish?.call(result, _index + 1, widget.steps.length);
    setState(() {
      _closing = true;
      _visible = false;
    });
    if (MediaQuery.disableAnimationsOf(context)) widget.onClose();
  }

  Rect? _targetRect(AthleteHomeTourStep step) {
    final rect = AthleteHomeTourAnchor.rectOf(step.target);
    final slot = step.navSlot;
    if (rect == null || slot == null) return rect;
    return AthleteHomeTourAnchor.slotOf(rect, slot, widget.navSlotCount);
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_index];
    final size = MediaQuery.sizeOf(context);
    final target = _targetRect(step);
    // Sem alvo, o recorte se fecha num ponto e no lugar dele fica o selo do
    // passo, com o cartão logo abaixo.
    final standalone = target == null && step.showsWithoutTarget;
    if (target == null && !standalone) {
      // Alvo fora da tela (aba sem sino, por exemplo): pula o passo.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _next();
      });
      return const SizedBox.shrink();
    }

    final padding = MediaQuery.paddingOf(context);
    final hole = standalone
        ? Rect.fromCenter(
            center: Offset(size.width / 2, size.height * 0.28),
            width: 0,
            height: 0,
          )
        : target!.inflate(step.holePadding);
    final cardBelow = hole.center.dy < size.height / 2;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.base;

    Widget tour = Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: TweenAnimationBuilder<Rect?>(
                tween: RectTween(end: hole),
                duration: duration,
                curve: AppMotion.emphasized,
                builder: (_, rect, _) => CustomPaint(
                  painter: _ScrimPainter(
                    hole: rect ?? hole,
                    radius: step.holeRadius,
                  ),
                ),
              ),
            ),
          ),
          if (standalone)
            Positioned(
              left: hole.center.dx - 28,
              top: hole.center.dy - 56,
              child: const _StandaloneBadge(),
            ),
          AnimatedPositioned(
            duration: duration,
            curve: AppMotion.emphasized,
            left: AppSpacing.screenH,
            right: AppSpacing.screenH,
            top: cardBelow ? hole.bottom + AppSpacing.lg : null,
            bottom: cardBelow ? null : size.height - hole.top + AppSpacing.lg,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: (cardBelow
                        ? size.height - hole.bottom - padding.bottom
                        : hole.top - padding.top) -
                    AppSpacing.lg * 2,
              ),
              child: _TourCard(
                key: ValueKey(_index),
                step: step,
                body: standalone ? step.bodyWithoutTarget! : step.body,
                position: _index + 1,
                total: widget.steps.length,
                isLast: _isLast,
                onNext: _next,
                onSkip: () => _close(AthleteHomeTourResult.skipped),
              ),
            ),
          ),
        ],
      ),
    );

    tour = AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: duration,
      curve: AppMotion.curve,
      onEnd: () {
        if (_closing) widget.onClose();
      },
      // Sem rota, nada esconde a tela de baixo do leitor de tela.
      child: BlockSemantics(child: tour),
    );

    // Sem rota, o voltar do Android passaria direto para a casca (e sairia
    // do app): aqui ele fecha o tour.
    if (Router.maybeOf(context) != null) {
      tour = BackButtonListener(
        onBackButtonPressed: () async {
          _close(AthleteHomeTourResult.back);
          return true;
        },
        child: tour,
      );
    }
    return tour;
  }
}

/// O que fica no lugar do recorte quando o passo não tem alvo na tela.
class _StandaloneBadge extends StatelessWidget {
  const _StandaloneBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('athlete-home-tour-standalone'),
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: AppColors.brand,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.brand.withValues(alpha: 0.35),
            blurRadius: 24,
          ),
        ],
      ),
      child: const Icon(
        Icons.local_fire_department_rounded,
        color: Colors.white,
        size: 30,
      ),
    );
  }
}

class _TourCard extends StatelessWidget {
  const _TourCard({
    super.key,
    required this.step,
    required this.body,
    required this.position,
    required this.total,
    required this.isLast,
    required this.onNext,
    required this.onSkip,
  });

  final AthleteHomeTourStep step;
  final String body;
  final int position;
  final int total;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: AppRadii.lgAll,
          border: Border.all(color: colors.surfaceRaised),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                // Passo único = quem já viu o tour e só tem a novidade.
                total == 1 ? 'NOVIDADE' : '$position DE $total',
                style: AppTypography.eyebrow.copyWith(color: AppColors.brand),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                step.title,
                style: AppTypography.titleM.copyWith(color: colors.onSurface),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                body,
                style: AppTypography.bodyM.copyWith(
                  color: colors.onSurfaceMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  if (!isLast)
                    TextButton(
                      key: const Key('athlete-home-tour-skip'),
                      onPressed: onSkip,
                      child: Text(
                        'Pular',
                        style: AppTypography.labelL.copyWith(
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                    ),
                  const Spacer(),
                  FilledButton(
                    key: const Key('athlete-home-tour-next'),
                    onPressed: onNext,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.brand,
                      foregroundColor: AppColors.black,
                      minimumSize: const Size(96, 44),
                    ),
                    child: Text(
                      isLast ? 'Entendi' : 'Próximo',
                      style: AppTypography.labelL.copyWith(
                        color: AppColors.black,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Película escura com o recorte do alvo e um anel da marca em volta.
class _ScrimPainter extends CustomPainter {
  const _ScrimPainter({required this.hole, required this.radius});

  final Rect hole;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      hole,
      Radius.circular(radius.clamp(0, hole.shortestSide / 2)),
    );
    final scrim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(rrect);
    canvas.drawPath(
      scrim,
      Paint()..color = AppColors.black.withValues(alpha: 0.74),
    );
    // Recorte fechado (passo sem alvo): nada de anel desenhado num ponto.
    if (hole.shortestSide < 1) return;
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.brand,
    );
  }

  @override
  bool shouldRepaint(_ScrimPainter old) =>
      old.hole != hole || old.radius != radius;
}

/// Abre o tour uma vez por conta — e de novo, só com os passos que entraram
/// depois, quando a versão sobe —, na Início, com a casca do atleta à vista —
/// mesmo desenho do `AppNewsStoriesAnnouncer`: por cima de uma inscrição, um
/// convite ou os stories, espera eles saírem.
///
/// "Viu" é gravado antes de abrir: fechar o app no meio não traz o tour de
/// volta.
class AthleteHomeTourAnnouncer extends ConsumerStatefulWidget {
  const AthleteHomeTourAnnouncer({super.key, required this.child});

  final Widget child;

  /// Folga para o hero assentar e para os stories das novidades, que abrem
  /// no mesmo momento, pegarem a vez primeiro.
  static const settleDelay = Duration(milliseconds: 900);

  @override
  ConsumerState<AthleteHomeTourAnnouncer> createState() =>
      _AthleteHomeTourAnnouncerState();
}

class _AthleteHomeTourAnnouncerState
    extends ConsumerState<AthleteHomeTourAnnouncer> {
  bool _opening = false;
  bool _done = false;

  bool _canOpen() =>
      mounted &&
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      ref.read(athleteShellTabIndexProvider) == 0 &&
      AthleteHomeTourAnchor.rectOf(AthleteHomeTourTarget.account) != null;

  void _maybeOpen(String uid) {
    if (_opening || _done) return;
    _opening = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final store = ref.read(athleteHomeTourStoreProvider);
      if (!mounted) return;
      final seenVersion = await store.seenVersion(uid);
      final steps = athleteHomeTourSteps
          .where((s) => s.since > seenVersion)
          .toList(growable: false);
      if (steps.isEmpty) {
        _done = true;
        return;
      }
      await Future<void>.delayed(AthleteHomeTourAnnouncer.settleDelay);
      if (!_canOpen()) {
        _opening = false;
        return;
      }
      await store.markSeen(uid);
      _done = true;
      if (!mounted) return;
      final tab = ref.read(athleteShellTabIndexProvider.notifier);
      await showAthleteHomeTour(
        context,
        steps: steps,
        onShowTab: (i) => tab.state = i,
        onStep: (step, total, target) => logAnalytics(
          ref,
          (a) => a.logHomeTourStep(
            step: step,
            total: total,
            target: target.name,
          ),
        ),
        onFinish: (result, step, total) => logAnalytics(
          ref,
          (a) => a.logHomeTourFinished(
            result: switch (result) {
              AthleteHomeTourResult.completed => 'concluiu',
              AthleteHomeTourResult.skipped => 'pulou',
              AthleteHomeTourResult.back => 'voltar',
            },
            step: step,
            total: total,
            version: AthleteHomeTourStore.version,
          ),
        ),
      );
      // Pulando no meio do Hub, o atleta volta para onde estava.
      if (mounted) tab.state = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authProvider).valueOrNull?.uid;
    // Perfil carregado = onboarding feito; antes disso a Início nem aparece.
    final hasProfile = ref.watch(athleteProfileProvider).valueOrNull != null;
    final onHome = ref.watch(athleteShellTabIndexProvider) == 0;
    // Assina a rota corrente: quando a rota de cima sai, este build roda de
    // novo e é a segunda chance do tour.
    final shellIsCurrent = ModalRoute.isCurrentOf(context) ?? false;
    if (uid != null && hasProfile && onHome && shellIsCurrent) {
      _maybeOpen(uid);
    }
    return widget.child;
  }
}
