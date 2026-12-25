import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../../professor_mode/presentation/lesson_plans/athlete_lesson_plan_pages.dart'
    show openAthleteLessonPlan;
import '../../domain/athlete_training.dart';
import '../../domain/class_presence.dart';
import '../../domain/training_origin_links.dart';
import 'class_presence_widgets.dart';
import 'training_origin_widgets.dart';

/// Base do painel de Meus treinos: superfície, título de seção, seletor de
/// vínculos e o bloco do próximo treino. Os blocos do mosaico ficam em
/// `training_hub_tiles.dart`.

/// Texto secundário sobre as superfícies do painel. No claro o fundo é mais
/// escuro que o canvas, então o tom precisa de mais tinta para ler bem.
Color trainingPanelMuted(AppThemeColors colors) =>
    colors.onSurface.withValues(alpha: colors.isDark ? 0.62 : 0.74);

/// Quanto o texto está ampliado (1 = tamanho do desenho).
double trainingPanelTextScale(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14;

/// Superfície do painel: raio 24, sem borda. Com [semanticLabel], o leitor de
/// tela lê o bloco inteiro como um item só; [semanticActions] oferece ali o que
/// o toque longo abre.
class TrainingPanelTile extends StatelessWidget {
  const TrainingPanelTile({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.semanticActions,
    this.explicitChildren = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final Map<CustomSemanticsAction, VoidCallback>? semanticActions;

  /// Com [semanticLabel]: os botões de dentro continuam itens próprios do
  /// leitor de tela (quem usa exclui o resto do texto).
  final bool explicitChildren;

  @override
  Widget build(BuildContext context) {
    final tile = Material(
      color: color ?? context.themeColors.surfaceRaised,
      borderRadius: AppRadii.xlAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        excludeFromSemantics: semanticLabel != null,
        child: Padding(padding: padding, child: child),
      ),
    );
    if (semanticLabel == null) return tile;
    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel,
      onTap: onTap,
      customSemanticsActions: semanticActions,
      explicitChildNodes: explicitChildren,
      excludeSemantics: !explicitChildren,
      child: tile,
    );
  }
}

/// Dois blocos lado a lado, da altura do mais alto; [below] fica embaixo do
/// da direita e [belowLeft], do da esquerda. Com [stackable], viram uma coluna
/// quando o texto deixaria de caber na meia largura (tela estreita com fonte
/// grande).
class TrainingPanelPair extends StatelessWidget {
  const TrainingPanelPair(
    this.left,
    this.right, {
    super.key,
    this.below,
    this.belowLeft,
    this.stackable = true,
  });

  final Widget left;
  final Widget right;
  final Widget? below;
  final Widget? belowLeft;
  final bool stackable;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(width: 10, height: 10);
    Widget column(Widget top, Widget? bottom) => bottom == null
        ? top
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Expanded(child: top), gap, bottom],
          );
    return LayoutBuilder(
      builder: (context, box) {
        final half = (box.maxWidth - 10) / 2;
        if (stackable && half < 118 * trainingPanelTextScale(context)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              gap,
              right,
              if (belowLeft != null) ...[gap, belowLeft!],
              if (below != null) ...[gap, below!],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: column(left, belowLeft)),
              gap,
              Expanded(child: column(right, below)),
            ],
          ),
        );
      },
    );
  }
}

/// Título de seção do painel, com a ação à direita ("Agenda completa").
class TrainingPanelTitle extends StatelessWidget {
  const TrainingPanelTitle(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final muted = trainingPanelMuted(colors);
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        // Com fonte grande a ação desce, em vez de partir o título.
        child: Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: ProfessorLinksStyle.display(
                      20,
                      weight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (action != null)
                  Semantics(
                    button: true,
                    child: InkWell(
                      onTap: onAction,
                      borderRadius: AppRadii.mdAll,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                action!,
                                style: AppTypography.ui(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: muted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Botão em pílula do painel: cresce com o texto em vez de cortar.
class TrainingPanelPill extends StatelessWidget {
  const TrainingPanelPill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.minHeight = 44,
    this.horizontalPadding = 14,
    this.fontSize = 14,
    this.fontWeight = FontWeight.w600,
    this.icon,
    this.loading = false,
    this.semanticLabel,
  });

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;
  final double minHeight;
  final double horizontalPadding;
  final double fontSize;
  final FontWeight fontWeight;
  final IconData? icon;
  final bool loading;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: semanticLabel ?? label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(minHeight / 2),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 8,
            ),
            child: loading
                ? SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: foreground,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 22, color: foreground),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: AppTypography.ui(
                            fontSize: fontSize,
                            fontWeight: fontWeight,
                            color: foreground,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Marca do vínculo no painel: iniciais num anel da cor da origem (círculo
/// para o professor, quadrado arredondado para arena e centro).
class TrainingLinkRing extends StatelessWidget {
  const TrainingLinkRing({
    super.key,
    required this.link,
    this.size = 44,
    this.filled = false,
    this.tinted = false,
  });

  final TrainingOriginLink link;
  final double size;

  /// Fundo cheio na cor da origem (vínculo escolhido no seletor).
  final bool filled;

  /// Fundo com um véu da cor da origem.
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final color = trainingOriginColor(link.origin);
    final tone = trainingOriginTone(link.origin, colors);
    final round = link.origin == TrainingOrigin.private;
    return AnimatedContainer(
      duration: AppMotion.base,
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: tinted ? 0.16 : 0),
        borderRadius: BorderRadius.circular(round ? size / 2 : size * 0.32),
        border: Border.all(color: filled ? color : tone, width: 2),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          trainingLinkInitials(link),
          style: ProfessorLinksStyle.display(
            size * 0.32,
            color: filled ? ProfessorLinksStyle.onBrand : tone,
          ),
        ),
      ),
    );
  }
}

/// Seletor de vínculos: "Todos" e uma marca por vínculo. Com muitos, rola na
/// horizontal. Tocar no escolhido volta para "Todos".
class TrainingLinkSelector extends StatelessWidget {
  const TrainingLinkSelector({
    super.key,
    required this.links,
    required this.selected,
    required this.onChanged,
  });

  final List<TrainingOriginLink> links;
  final TrainingOriginLink? selected;
  final ValueChanged<TrainingOriginLink?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final width = 80 * trainingPanelTextScale(context).clamp(1.0, 1.6);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        // As marcas somem na borda da tela, não na margem do conteúdo.
        clipBehavior: Clip.none,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SelectorItem(
                key: const Key('training-hub-filter-all'),
                width: width,
                mark: _AllMark(selected: selected == null),
                name: 'Todos',
                caption: 'VÍNCULOS',
                captionColor: trainingPanelMuted(colors),
                selected: selected == null,
                semanticLabel: 'Todos os vínculos',
                onTap: () => onChanged(null),
              ),
              for (final l in links)
                _SelectorItem(
                  key: Key('training-hub-filter-${l.origin.name}-${l.id}'),
                  width: width,
                  mark: TrainingLinkRing(
                    link: l,
                    size: 56,
                    tinted: true,
                    filled: l == selected,
                  ),
                  name: trainingLinkShortName(l),
                  caption: trainingOriginLabel(l.origin).toUpperCase(),
                  captionColor: trainingOriginTone(l.origin, colors),
                  noticeColor: l.notice == null
                      ? null
                      : trainingLinkNoticeColor(l.noticeTone),
                  selected: l == selected,
                  semanticLabel: [
                    trainingOriginLabel(l.origin),
                    l.name,
                    ?l.notice,
                  ].join(', '),
                  onTap: () => onChanged(l == selected ? null : l),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectorItem extends StatelessWidget {
  const _SelectorItem({
    super.key,
    required this.width,
    required this.mark,
    required this.name,
    required this.caption,
    required this.captionColor,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
    this.noticeColor,
  });

  final double width;
  final Widget mark;
  final String name;
  final String caption;
  final Color captionColor;
  final Color? noticeColor;
  final bool selected;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              // Espaço do ponto de aviso, que sai do canto da marca.
              const SizedBox(height: 7),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  mark,
                  if (noticeColor != null)
                    Positioned(
                      top: -7,
                      right: -7,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: noticeColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.canvas, width: 3),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.ui(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  color: selected
                      ? colors.onSurface
                      : trainingPanelMuted(colors),
                ),
              ),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ProfessorLinksStyle.mono(
                  10,
                  color: captionColor,
                ).copyWith(letterSpacing: 0.4, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Todos": as quatro formas dos vínculos num círculo.
class _AllMark extends StatelessWidget {
  const _AllMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    Widget dot(Color color, {bool round = false, bool hollow = false}) =>
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: hollow ? null : color,
            border: hollow ? Border.all(color: color, width: 1.75) : null,
            borderRadius: BorderRadius.circular(round || hollow ? 4 : 2.5),
          ),
        );
    return AnimatedContainer(
      duration: AppMotion.base,
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: selected
            ? Color.alphaBlend(
                colors.onSurface.withValues(alpha: 0.10),
                colors.surfaceSheet,
              )
            : colors.surfaceRaised,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? colors.onSurface
              : colors.onSurface.withValues(alpha: 0.32),
          width: 2,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              dot(trainingOriginColor(TrainingOrigin.private), round: true),
              const SizedBox(width: 3),
              dot(trainingOriginColor(TrainingOrigin.arena)),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              dot(trainingOriginColor(TrainingOrigin.center)),
              const SizedBox(width: 3),
              dot(colors.onSurfaceMuted, hollow: true),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bloco do próximo treino: fundo cheio na cor da origem enquanto há o que
/// fazer; respondida a presença, vira superfície do tema com o resultado.
class TrainingHeroCard extends StatelessWidget {
  const TrainingHeroCard({
    super.key,
    required this.training,
    required this.todayKey,
    required this.onDetails,
    this.plan,
  });

  final TrainingSession training;
  final String todayKey;
  final LessonPlanView? plan;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) =>
      TrainingPresenceBuilder(training: training, builder: _card);

  Widget _card(
    BuildContext context,
    TrainingPresenceStatus? status,
    VoidCallback? onPresence,
    bool busy,
  ) {
    final colors = context.themeColors;
    final t = training;
    final answered = switch (status) {
      TrainingPresenceStatus.going ||
      TrainingPresenceStatus.checkedIn ||
      TrainingPresenceStatus.notGoing => true,
      _ => false,
    };
    final fg = answered ? colors.onSurface : ProfessorLinksStyle.onBrand;
    final soft = fg.withValues(alpha: answered ? 0.10 : 0.12);
    final focus = plan?.myFocus;
    final view = plan;
    final hasPlan = view != null && view.planVisible;
    final place = [
      if (t.isCenter && !t.arenaName.contains(t.centerName)) t.centerName,
      t.placeLabel,
      if (!t.isPrivate || t.placeLabel.isEmpty) t.professorName,
    ].where((s) => s.trim().isNotEmpty).join(' · ');
    final details = TrainingPanelPill(
      key: const Key('training-next-primary'),
      label: 'Detalhes',
      background: status == null ? ProfessorLinksStyle.onBrand : soft,
      foreground: status == null ? AppColors.onSurface : fg,
      minHeight: status == null ? 52 : 44,
      fontSize: status == null ? 17 : 14,
      fontWeight: status == null ? FontWeight.w700 : FontWeight.w600,
      onTap: onDetails,
    );
    final planPill = hasPlan
        ? TrainingPanelPill(
            key: const Key('training-next-plan'),
            label: 'Ver plano da aula',
            background: soft,
            foreground: fg,
            onTap: () => openAthleteLessonPlan(context, view.id),
          )
        : null;

    return AnimatedContainer(
      key: const Key('training-next-card'),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.base,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      decoration: BoxDecoration(
        color: answered ? colors.surfaceRaised : trainingOriginColor(t.origin),
        borderRadius: AppRadii.xlAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HeroWhen(
                  training: t,
                  todayKey: todayKey,
                  color: fg,
                  timeColor: answered
                      ? trainingOriginTone(t.origin, colors)
                      : fg,
                  statusLabel: status == null ? _stateLabel(t) : null,
                ),
                const SizedBox(height: 12),
                Text(
                  trainingHeadline(t),
                  style: ProfessorLinksStyle.display(
                    20,
                    weight: FontWeight.w700,
                    color: fg,
                  ).copyWith(height: 1.3),
                ),
                if (place.isNotEmpty)
                  Text(
                    place,
                    style: AppTypography.ui(
                      fontSize: 15,
                      height: 1.4,
                      color: fg,
                    ),
                  ),
              ],
            ),
          ),
          if (focus != null) ...[
            const SizedBox(height: 10),
            Divider(height: 1, thickness: 1, color: fg.withValues(alpha: 0.2)),
            const SizedBox(height: 9),
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SEU FOCO',
                    style: ProfessorLinksStyle.mono(
                      11,
                      color: fg,
                    ).copyWith(letterSpacing: 0.6, height: 1.36),
                  ),
                  Text(
                    focus,
                    style: AppTypography.ui(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      height: 1.38,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (status == TrainingPresenceStatus.notGoing) ...[
            Text(
              'Você avisou que não vai',
              textAlign: TextAlign.center,
              style: AppTypography.ui(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colors.live,
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (status == null)
            details
          else
            _presencePill(context, status, onPresence, busy),
          if (status != null || planPill != null) const SizedBox(height: 8),
          if (status != null && planPill != null)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 8),
                  Expanded(child: planPill),
                ],
              ),
            )
          else if (status != null)
            details
          else
            ?planPill,
        ],
      ),
    );
  }

  /// Estado que o aluno precisa saber quando não há presença pelo app
  /// ("AGUARDANDO", "FALTA AVISADA"). Aula só marcada não diz nada.
  static String? _stateLabel(TrainingSession t) {
    final label = trainingStateLabel(t);
    return label == 'AGENDADA' ? null : label;
  }

  Widget _presencePill(
    BuildContext context,
    TrainingPresenceStatus status,
    VoidCallback? onTap,
    bool busy,
  ) {
    final colors = context.themeColors;
    final (key, label, icon, hint) = switch (status) {
      TrainingPresenceStatus.awaiting => (
        'confirm',
        'Confirmar presença',
        null,
        null,
      ),
      TrainingPresenceStatus.checkIn => (
        'checkin',
        'Fazer check-in',
        null,
        null,
      ),
      TrainingPresenceStatus.notGoing => (
        'not-going',
        'Confirmar presença',
        null,
        'Mudei de ideia: confirmar presença',
      ),
      TrainingPresenceStatus.going => (
        'going',
        'Presença confirmada',
        Icons.check_rounded,
        'Presença confirmada. Toque para avisar que não vai',
      ),
      TrainingPresenceStatus.checkedIn => (
        'checked-in',
        'Presente',
        Icons.check_rounded,
        null,
      ),
    };
    final done = icon != null;
    return TrainingPanelPill(
      key: Key('training-presence-$key'),
      label: label,
      semanticLabel: hint,
      icon: icon,
      loading: busy,
      minHeight: 52,
      fontSize: 17,
      fontWeight: FontWeight.w700,
      background: done
          ? colors.win.withValues(alpha: colors.isDark ? 0.16 : 0.12)
          : status == TrainingPresenceStatus.notGoing
          ? colors.onSurface
          : ProfessorLinksStyle.onBrand,
      foreground: done
          ? colors.win
          : status == TrainingPresenceStatus.notGoing
          ? colors.canvas
          : AppColors.onSurface,
      onTap: onTap,
    );
  }
}

/// Dia, hora enorme e "até HH:MM · ORIGEM", com a quadra à direita quando
/// sobra espaço.
class _HeroWhen extends StatelessWidget {
  const _HeroWhen({
    required this.training,
    required this.todayKey,
    required this.color,
    required this.timeColor,
    this.statusLabel,
  });

  final TrainingSession training;
  final String todayKey;
  final Color color;
  final Color timeColor;
  final String? statusLabel;

  @override
  Widget build(BuildContext context) {
    final t = training;
    // Sem hora de fim na agenda, o fim da sessão é só uma estimativa.
    final hasEnd = t.classEntry?.endTime.isNotEmpty ?? true;
    final line = [
      if (hasEnd) 'até ${wallClockLabel(t.endAt)}',
      trainingOriginLabel(t.origin).toUpperCase(),
      if (t.isMakeup || t.isTrial) trainingTypeLabel(t).toUpperCase(),
      ?statusLabel,
    ].join(' · ');
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          trainingDayTitle(t.dateKey, todayKey),
          style: ProfessorLinksStyle.display(22, color: color),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            t.startTime,
            style: ProfessorLinksStyle.display(
              72,
              color: timeColor,
            ).copyWith(height: 1, letterSpacing: -3.6),
          ),
        ),
        Text(
          line,
          style: ProfessorLinksStyle.mono(
            13,
            color: color,
          ).copyWith(height: 1.38),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        final showCourt =
            box.maxWidth >= 290 && trainingPanelTextScale(context) <= 1.15;
        if (!showCourt) return text;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: text),
            const SizedBox(width: 8),
            ExcludeSemantics(
              child: CustomPaint(
                size: const Size(80, 114),
                painter: TrainingCourtPainter(color),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Quadra neutra (contorno e rede), só decorativa.
class TrainingCourtPainter extends CustomPainter {
  const TrainingCourtPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(8, 1, size.width - 8, size.height - 1),
        const Radius.circular(2),
      ),
      line
        ..color = color.withValues(alpha: 0.5)
        ..strokeWidth = 1.75,
    );
    final net = size.height / 2;
    canvas.drawLine(
      Offset(1.5, net),
      Offset(size.width - 1.5, net),
      line
        ..color = color
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(TrainingCourtPainter old) => old.color != color;
}
