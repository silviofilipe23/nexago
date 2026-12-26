import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/formatting/app_currency_format.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/time/nexago_event_timezone.dart';
import '../../../arena/domain/aulas/arena_class_logic.dart';
import '../../../athlete/domain/agenda/class_charge_entry.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../professor_mode/domain/professor_evaluations.dart';
import '../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../application/athlete_training_providers.dart';
import '../../domain/athlete_training.dart';
import '../../domain/class_presence.dart';
import '../../domain/class_review.dart';
import '../../domain/homework_progress.dart';
import '../../domain/training_origin_links.dart';
import '../../domain/training_plans.dart';
import '../athlete_training_homework_page.dart'
    show openTrainingHomework, saveHomeworkSets;
import 'class_review_widgets.dart' show openClassReview;
import 'training_hub_panel_widgets.dart';
import 'training_origin_widgets.dart';

/// Blocos do painel de Meus treinos: números, avaliar aula, crédito,
/// próximos dias, do professor, planos e vínculos.

TextStyle _strong(AppThemeColors c, [double size = 14]) => AppTypography.ui(
  fontSize: size,
  fontWeight: FontWeight.w600,
  height: 1.3,
  color: c.onSurface,
);

TextStyle _muted(AppThemeColors c, [double size = 13]) => AppTypography.ui(
  fontSize: size,
  height: 1.38,
  color: trainingPanelMuted(c),
);

/// Número do bloco: encolhe para caber na largura, nunca corta.
class _BigNumber extends StatelessWidget {
  const _BigNumber(this.text, {this.size = 44, this.color, this.prefix});

  final String text;
  final double size;
  final Color? color;

  /// "R$" pequeno antes do valor.
  final String? prefix;

  @override
  Widget build(BuildContext context) {
    final style = ProfessorLinksStyle.display(
      size,
      color: color ?? context.themeColors.onSurface,
    ).copyWith(height: 1.12);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          children: [
            if (prefix != null)
              TextSpan(
                text: '$prefix ',
                style: style.copyWith(fontSize: 20, letterSpacing: -0.4),
              ),
            TextSpan(text: text),
          ],
        ),
        // Sem quebra: a altura intrínseca sairia de uma linha só com o "R$".
        softWrap: false,
        style: style,
      ),
    );
  }
}

/// `260` → "260"; `373.33` → "373,33" (o "R$" vai separado, menor).
String _reais(double value) =>
    (value == value.roundToDouble() ? formatBRLWhole(value) : formatBRL(value))
        .replaceAll(RegExp(r'[^0-9.,\-]'), '');

// ── números do mês ───────────────────────────────────────────────────────

/// Treinos seguidos, com a chama.
class TrainingStreakTile extends StatelessWidget {
  const TrainingStreakTile({super.key, required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final label = streak == 1 ? 'treino seguido' : 'treinos seguidos';
    return TrainingPanelTile(
      semanticLabel: '$streak $label',
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '$streak',
                      style: ProfessorLinksStyle.display(
                        88,
                        color: colors.onSurface,
                      ).copyWith(height: 0.95, letterSpacing: -4.4),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              CustomPaint(
                size: const Size(56, 69),
                painter: _FlamePainter(
                  outer: colors.onSurface,
                  inner: colors.onSurfaceMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(label, style: _strong(colors)),
        ],
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  const _FlamePainter({required this.outer, required this.inner});

  final Color outer;
  final Color inner;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 62, size.height / 76);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(33, 4)
        ..relativeCubicTo(3, 14, 23, 23, 23, 43)
        ..relativeArcToPoint(
          const Offset(-50, 0),
          radius: const Radius.circular(25),
        )
        ..relativeCubicTo(0, -10, 5, -17, 11, -22)
        ..relativeCubicTo(1, 7, 4, 10, 8, 11)
        ..relativeCubicTo(3, -11, 1, -22, 8, -32)
        ..close(),
      pen..color = outer,
    );
    canvas.drawPath(
      Path()
        ..moveTo(31, 71)
        ..relativeCubicTo(-8, 0, -12, -5, -12, -11)
        ..relativeCubicTo(0, -7, 8, -10, 11, -18)
        ..relativeCubicTo(6, 6, 13, 11, 13, 18)
        ..relativeCubicTo(0, 6, -4, 11, -12, 11)
        ..close(),
      pen..color = inner,
    );
  }

  @override
  bool shouldRepaint(_FlamePainter old) =>
      old.outer != outer || old.inner != inner;
}

/// Presença do mês no anel; sem chamada no mês, "—" e o anel vazio.
class TrainingPresenceTile extends StatelessWidget {
  const TrainingPresenceTile({super.key, required this.percent});

  final int? percent;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final p = percent;
    return TrainingPanelTile(
      semanticLabel: p == null
          ? 'Presença no mês: ainda sem chamada'
          : '$p% de presença no mês',
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox.square(
            dimension: 96,
            child: CustomPaint(
              painter: _RingPainter(value: (p ?? 0) / 100, color: colors.win),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: p == null ? '—' : '$p'),
                        if (p != null)
                          const TextSpan(
                            text: '%',
                            style: TextStyle(fontSize: 16),
                          ),
                      ],
                    ),
                    style: ProfessorLinksStyle.display(
                      30,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'presença no mês',
            textAlign: TextAlign.center,
            style: _strong(colors),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.8;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, pen..color = color.withValues(alpha: 0.18));
    if (value <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * value.clamp(0, 1),
      false,
      pen..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color;
}

/// Treinos feitos no mês: um ponto por treino e o número exato.
class TrainingMonthTile extends StatelessWidget {
  const TrainingMonthTile({
    super.key,
    required this.attended,
    this.wide = false,
  });

  final int attended;

  /// Sozinho na linha: número à esquerda, pontos à direita.
  final bool wide;

  /// Teto dos pontos; o número continua exato.
  static const int maxDots = 12;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final label = attended == 1 ? 'treino no mês' : 'treinos no mês';
    final dots = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < math.min(attended, maxDots); i++)
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: colors.onSurface,
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
    final number = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _BigNumber('$attended'),
        Text(label, style: _strong(colors)),
      ],
    );
    return TrainingPanelTile(
      semanticLabel: '$attended $label',
      child: wide
          ? Row(
              children: [
                Expanded(child: number),
                const SizedBox(width: 16),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 184),
                    child: dots,
                  ),
                ),
              ],
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (attended > 0) ...[dots, const SizedBox(height: 14)],
                number,
              ],
            ),
    );
  }
}

/// Crédito de reposição: o bloco abre a escolha do horário.
class TrainingCreditTile extends StatelessWidget {
  const TrainingCreditTile({
    super.key,
    required this.credits,
    required this.onTap,
  });

  final List<ClassMakeupCredit> credits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final n = credits.length;
    final label = n == 1 ? 'crédito de reposição' : 'créditos de reposição';
    final until = 'válido até ${classDayMonthLabel(credits.first.expiresOn)}';
    return TrainingPanelTile(
      color: colors.surfaceSheet,
      semanticLabel: '$n $label, $until. Escolher horário',
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _BigNumber('$n')),
                    Icon(
                      Icons.replay_rounded,
                      size: 26,
                      color: trainingPanelMuted(colors),
                    ),
                  ],
                ),
                Text(label, style: _strong(colors)),
                Text(until, style: _muted(colors)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TrainingPanelPill(
            label: 'Escolher horário',
            background: colors.onSurface.withValues(alpha: 0.12),
            foreground: colors.onSurface,
            onTap: onTap,
          ),
        ],
      ),
    );
  }
}

/// "Como foi o treino de terça?": a estrela abre o formulário com a nota
/// marcada; o resto do bloco abre o convite, como antes.
class TrainingReviewTile extends StatelessWidget {
  const TrainingReviewTile({
    super.key,
    required this.pending,
    required this.todayKey,
  });

  final List<PendingReview> pending;
  final String todayKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final first = pending.first;
    final t = first.training;
    final more = pending.length - 1;
    final day = t.dateKey == todayKey
        ? 'hoje'
        : trainingWeekdayName(t.dateKey).toLowerCase();
    final date = t.dateKey.split('-');
    return TrainingPanelTile(
      key: const Key('training-hub-review-prompt'),
      onTap: () => context.pushNamed(AppRouteNames.athleteTrainingReviewStart),
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  day.isEmpty
                      ? 'Como foi o treino?'
                      : 'Como foi o treino de $day?',
                  style: ProfessorLinksStyle.display(
                    17,
                    weight: FontWeight.w700,
                    color: colors.onSurface,
                  ).copyWith(height: 1.3),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    trainingHeadline(t),
                    if (date.length == 3)
                      '${trainingWeekdayDay(t.dateKey).split(' ').first.toLowerCase()} '
                          '${date[2]}/${date[1]}',
                    if (more > 0) '+$more para avaliar',
                  ].join(' · '),
                  style: _muted(colors),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TrainingReviewStars(
            reviewKey: first.key,
            keyPrefix: 'training-hub-review-star',
            color: colors.onSurfaceMuted,
          ),
        ],
      ),
    );
  }
}

/// Cinco estrelas vazias: tocar abre o formulário já com a nota marcada (nada
/// é gravado aqui).
class TrainingReviewStars extends StatelessWidget {
  const TrainingReviewStars({
    super.key,
    required this.reviewKey,
    required this.keyPrefix,
    required this.color,
    this.size = 38,
    this.height = 48,
  });

  final String reviewKey;
  final String keyPrefix;
  final Color color;
  final double size;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var n = 1; n <= 5; n++)
          Expanded(
            child: Semantics(
              button: true,
              label: 'Dar nota $n de 5',
              child: InkResponse(
                key: Key('$keyPrefix-$n'),
                onTap: () => openClassReview(context, reviewKey, stars: n),
                radius: 28,
                child: SizedBox(
                  height: height,
                  child: Icon(
                    Icons.star_outline_rounded,
                    size: size,
                    color: color,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ── próximos dias ────────────────────────────────────────────────────────

/// Até três fichas na cor da origem, lado a lado. Sem largura para o texto
/// (tela estreita ou fonte grande), viram linhas empilhadas; uma só também.
class TrainingDayCards extends StatelessWidget {
  const TrainingDayCards({
    super.key,
    required this.trainings,
    required this.onOpen,
  });

  final List<TrainingSession> trainings;
  final ValueChanged<TrainingSession> onOpen;

  @override
  Widget build(BuildContext context) {
    Widget card(TrainingSession t, {required bool stacked}) => TrainingDayCard(
      key: Key('training-hub-row-${t.id}'),
      training: t,
      stacked: stacked,
      onTap: () => onOpen(t),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final n = trainings.length;
        final width = (box.maxWidth - 10 * (n - 1)) / n;
        if (n == 1 || width < 98 * trainingPanelTextScale(context)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, t) in trainings.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                card(t, stacked: true),
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, t) in trainings.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: card(t, stacked: false)),
              ],
            ],
          ),
        );
      },
    );
  }
}

class TrainingDayCard extends StatelessWidget {
  const TrainingDayCard({
    super.key,
    required this.training,
    required this.onTap,
    this.stacked = false,
  });

  final TrainingSession training;
  final VoidCallback onTap;

  /// Data à esquerda e texto à direita, na largura toda.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final t = training;
    final tone = trainingOriginTone(t.origin, colors);
    final weekday = trainingWeekdayDay(t.dateKey).split(' ').first;
    final day = '${DateTime.tryParse(t.dateKey)?.day ?? ''}';
    final title = trainingHeadline(t);
    final place = t.placeLabel.isNotEmpty ? t.placeLabel : t.centerName;
    final state = trainingStateLabel(t);
    // Aula só marcada (ou confirmada) não precisa dizer; o resto, sim.
    final flags = [
      if (state != 'AGENDADA' && state != 'CONFIRMADA') state,
      if (t.locationChanged) 'OUTRO LOCAL',
      if (t.isMakeup || t.isTrial) trainingTypeLabel(t).toUpperCase(),
    ];
    final when = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          weekday,
          style: ProfessorLinksStyle.mono(
            12,
            color: tone,
          ).copyWith(letterSpacing: 0.7),
        ),
        _BigNumber(day, size: 42, color: tone),
        const SizedBox(height: 4),
        Text(
          t.startTime,
          maxLines: 1,
          style: ProfessorLinksStyle.mono(15, color: colors.onSurface),
        ),
      ],
    );
    final what = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: _strong(colors, 13).copyWith(letterSpacing: -0.3),
        ),
        if (place.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            place,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: _muted(colors, 12).copyWith(letterSpacing: -0.3),
          ),
        ],
        for (final f in flags) ...[
          const SizedBox(height: 4),
          Text(f, style: ProfessorLinksStyle.mono(10, color: colors.pending)),
        ],
      ],
    );
    return TrainingPanelTile(
      color: Color.alphaBlend(
        trainingOriginColor(t.origin).withValues(alpha: 0.16),
        colors.canvas,
      ),
      semanticLabel: [
        '${trainingWeekdayName(t.dateKey)} $day, ${t.startTime}',
        title,
        if (place.isNotEmpty) place,
        trainingOriginLabel(t.origin),
        ...flags.map((f) => f.toLowerCase()),
      ].join(', '),
      onTap: onTap,
      padding: stacked
          ? const EdgeInsets.all(14)
          : const EdgeInsets.fromLTRB(12, 14, 6, 14),
      child: stacked
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(flex: 2, fit: FlexFit.tight, child: when),
                const SizedBox(width: 12),
                Flexible(flex: 5, fit: FlexFit.tight, child: what),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [when, const SizedBox(height: 8), what],
            ),
    );
  }
}

// ── do professor ─────────────────────────────────────────────────────────

/// Tarefa do professor. Dentro do prazo, as séries de hoje são marcadas aqui
/// mesmo e gravadas no mesmo progresso da tela da tarefa.
class TrainingHomeworkTile extends ConsumerStatefulWidget {
  const TrainingHomeworkTile({
    super.key,
    required this.view,
    required this.now,
  });

  /// Visão com tarefa (`feedback.homework` não nulo).
  final LessonPlanView view;
  final DateTime now;

  /// Com mais séries que isto o bloco só conta; marca-se na tela da tarefa.
  static const int maxInlineSets = 4;

  @override
  ConsumerState<TrainingHomeworkTile> createState() =>
      _TrainingHomeworkTileState();
}

class _TrainingHomeworkTileState extends ConsumerState<TrainingHomeworkTile> {
  /// Séries que estão sendo gravadas; `null` = vale o que está salvo.
  int? _saving;

  Future<void> _save(int setsDone, int sets) async {
    setState(() => _saving = setsDone);
    await saveHomeworkSets(
      context,
      ref,
      viewId: widget.view.id,
      setsDone: setsDone,
      sets: sets,
    );
    if (mounted) setState(() => _saving = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final view = widget.view;
    final homework = homeworkOf(view)!;
    final sets = homework.sets;
    final sentAt = view.feedback?.sentAt;
    final todayKey = nexagoEventDayKey(widget.now);
    final open = sentAt != null && homeworkOpenOn(sentAt, todayKey);
    final int done;
    if (open) {
      final progress =
          ref.watch(homeworkProgressProvider(view.id)).valueOrNull ??
          const HomeworkProgress();
      done =
          _saving ??
          progress
              .forRound(homeworkWindowDays(sentAt).first, homework.name)
              .days[todayKey] ??
          0;
    } else {
      done = 0;
    }
    final inline = open && sets <= TrainingHomeworkTile.maxInlineSets;
    final setsLabel = '$sets ${sets == 1 ? 'série' : 'séries'}';
    final detail = homework.detail.isEmpty
        ? '$setsLabel por dia'
        : homework.detail;
    return TrainingPanelTile(
      onTap: () => openTrainingHomework(context, view.id),
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Tarefa', style: _muted(colors))),
                      if (trainingFeedbackIsNew(view, widget.now))
                        const _NewTag(),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    homework.name,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: ProfessorLinksStyle.display(
                      20,
                      weight: FontWeight.w700,
                      color: colors.onSurface,
                    ).copyWith(height: 1.25),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    detail,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _muted(colors),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (inline)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < sets; i++) ...[
                  if (i > 0) const SizedBox(height: 6),
                  _SetRow(
                    key: Key('training-hub-homework-set-$i'),
                    index: i,
                    done: i < done,
                    onTap: _saving != null
                        ? null
                        : () => _save(homeworkSetsAfterTap(done, i), sets),
                  ),
                ],
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
              child: Text(
                open ? 'Hoje: $done de $setsLabel' : 'Ver tarefa',
                style: _strong(colors),
              ),
            ),
        ],
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    super.key,
    required this.index,
    required this.done,
    required this.onTap,
  });

  final int index;
  final bool done;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final fg = done ? ProfessorLinksStyle.onBrand : colors.onSurface;
    return Semantics(
      container: true,
      button: true,
      checked: done,
      label: 'Série ${index + 1}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: done ? AppColors.win : colors.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Série ${index + 1}',
                    style: _strong(colors).copyWith(color: fg),
                  ),
                ),
                Icon(
                  done ? Icons.check_rounded : Icons.circle_outlined,
                  size: 20,
                  color: done ? fg : trainingPanelMuted(colors),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NewTag extends StatelessWidget {
  const _NewTag();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.onSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        'NOVO',
        style: ProfessorLinksStyle.mono(
          10,
          color: colors.canvas,
        ).copyWith(letterSpacing: 0.6),
      ),
    );
  }
}

/// Feedback mais recente do professor.
class TrainingFeedbackTile extends StatelessWidget {
  const TrainingFeedbackTile({
    super.key,
    required this.view,
    required this.now,
    required this.onTap,
  });

  final LessonPlanView view;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sentAt = view.feedback?.sentAt;
    final isNew = trainingFeedbackIsNew(view, now);
    final who = [
      trainingFirstName(view.professorName),
      if (sentAt != null) lessonRelativeAgo(sentAt, now),
    ].join(' · ');
    return TrainingPanelTile(
      color: colors.surfaceSheet,
      semanticLabel: [
        isNew ? 'Feedback novo' : 'Feedback',
        view.lessonTitle,
        who,
      ].join(', '),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 36,
                height: 36,
                padding: const EdgeInsets.all(5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: trainingOriginColor(
                    view.kind == LessonPlanKind.privateLesson
                        ? TrainingOrigin.private
                        : TrainingOrigin.arena,
                  ),
                  shape: BoxShape.circle,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    arenaClassInitials(view.professorName),
                    style: ProfessorLinksStyle.display(
                      13,
                      color: ProfessorLinksStyle.onBrand,
                    ),
                  ),
                ),
              ),
              if (isNew) const _NewTag(),
            ],
          ),
          const SizedBox(height: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Feedback', style: _muted(colors)),
              Text(
                view.lessonTitle,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: _strong(colors, 16),
              ),
              const SizedBox(height: 2),
              Text(who, style: _muted(colors)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Avaliação mais recente: média e a variação para o mês anterior.
class TrainingEvaluationTile extends StatelessWidget {
  const TrainingEvaluationTile({
    super.key,
    required this.evaluation,
    required this.now,
    required this.onTap,
  });

  final ProfessorEvaluation evaluation;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final e = evaluation;
    final parts = evaluationPeriodLabel(e.period).split('/');
    final sameYear = nexagoEventDayKey(now).startsWith('${parts.last}-');
    final title =
        'Avaliação de ${parts.first.toLowerCase()}'
        '${sameYear || parts.length < 2 ? '' : ' de ${parts.last}'}';
    final score = evaluationScoreLabel(e.overall).replaceAll('.', ',');
    final delta = e.delta;
    final deltaLabel = delta == null
        ? null
        : evaluationDeltaLabel(delta).replaceAll('.', ',');
    final tone = delta == null || delta == 0
        ? trainingPanelMuted(colors)
        : delta > 0
        ? colors.win
        : colors.live;
    return TrainingPanelTile(
      semanticLabel: [
        title,
        'média $score',
        if (deltaLabel != null) '$deltaLabel em relação à anterior',
      ].join(', '),
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: _muted(colors)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: _BigNumber(score)),
              if (delta != null) ...[
                const SizedBox(width: 6),
                CustomPaint(
                  size: const Size(48, 36),
                  painter: _TrendPainter(direction: delta.sign, color: tone),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: Text('Média', style: _muted(colors))),
              if (deltaLabel != null)
                Text(
                  deltaLabel,
                  style: ProfessorLinksStyle.mono(13, color: tone),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Reta da avaliação anterior para a atual: sobe, desce ou fica.
class _TrendPainter extends CustomPainter {
  const _TrendPainter({required this.direction, required this.color});

  final double direction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    final rise = direction * (mid - 6);
    final end = Offset(size.width - 5, mid - rise);
    final pen = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(2, mid + rise), end, pen)
      ..drawCircle(end, 4.5, pen);
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.direction != direction || old.color != color;
}

// ── planos ───────────────────────────────────────────────────────────────

/// Mensalidades em aberto: a soma e a que vence primeiro ([charges] já vem
/// nessa ordem).
class TrainingChargeTile extends StatelessWidget {
  const TrainingChargeTile({
    super.key,
    required this.charges,
    required this.onTap,
  });

  final List<ClassChargeEntry> charges;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final first = charges.first;
    final one = charges.length == 1;
    final title = one
        ? '1 mensalidade em aberto'
        : '${charges.length} mensalidades em aberto';
    final value = _reais(charges.fold(0, (s, c) => s + c.amountReais));
    final what = '${first.arenaName} · ${first.description}';
    final due =
        '${one ? '' : 'a primeira '}'
        '${classChargeDueLabel(first).toLowerCase()}';
    return TrainingPanelTile(
      semanticLabel: '$title, R\$ $value, $what, $due. Pagar',
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _strong(colors)),
                const SizedBox(height: 4),
                _BigNumber(value, prefix: r'R$'),
                const SizedBox(height: 2),
                Text(what, style: _muted(colors)),
                Text(
                  due,
                  style: ProfessorLinksStyle.mono(
                    13,
                    color: charges.any((c) => c.overdue)
                        ? colors.live
                        : colors.pending,
                  ).copyWith(height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          TrainingPanelPill(
            label: 'Pagar',
            background: colors.onSurface,
            foreground: colors.canvas,
            minHeight: 48,
            horizontalPadding: 24,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            onTap: onTap,
          ),
        ],
      ),
    );
  }
}

/// Plano ativo no painel: pacote com marcadores ou mensalidade com o valor.
class TrainingPlanTile extends StatelessWidget {
  /// Matrícula na turma da arena.
  TrainingPlanTile.arena(ArenaTrainingPlan p, {super.key, required this.onTap})
    : origin = TrainingOrigin.arena,
      title = p.planName,
      usage = p.isPackage && p.credits != null && p.creditsLeft != null
          ? (used: p.credits! - p.creditsLeft!, total: p.credits!)
          : null,
      reais = p.kind == 'monthly' && p.priceReais > 0 ? p.priceReais : null,
      expiresOn = p.expiresOn,
      lines = [
        if (p.slots.isNotEmpty) 'Turma ${p.slots.first.className}',
        if (p.slots.isNotEmpty) arenaPlanScheduleLabel(p.slots),
        'Pago à ${p.arenaName}',
      ];

  /// Plano com o professor particular.
  TrainingPlanTile.professor(
    ProfessorTrainingPlan p, {
    super.key,
    required this.onTap,
  }) : origin = TrainingOrigin.private,
       title = p.planName ?? 'Particular ${trainingFirstName(p.professorName)}',
       usage = null,
       reais = p.recurringReais,
       expiresOn = null,
       lines = [
         if (p.recurringReais == null) trainingPlanKindLabel(p.kind),
         p.professorName,
         'Pago ao professor',
       ];

  final TrainingOrigin origin;
  final String title;
  final ({int used, int total})? usage;

  /// Valor por mês, quando o plano é mensal.
  final double? reais;
  final String? expiresOn;
  final List<String> lines;
  final VoidCallback onTap;

  /// Acima disto os marcadores ficariam finos demais: vira barra contínua.
  static const int _maxMarkers = 12;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final u = usage;
    final left = u == null ? 0 : u.total - u.used;
    final until = expiresOn == null
        ? null
        : 'até ${trainingPlanShortDate(expiresOn!)}';
    final strong = u != null
        ? '$left ${left == 1 ? 'restante' : 'restantes'}'
              '${until == null ? '' : '\n$until'}'
        : reais != null
        ? 'por mês'
        : until;
    final amount = u != null
        ? '${u.used} de ${u.total} aulas'
        : reais != null
        ? 'R\$ ${_reais(reais!)}'
        : null;
    return TrainingPanelTile(
      semanticLabel: [
        title,
        ?amount,
        if (strong != null) strong.replaceAll('\n', ' '),
        ...lines,
      ].join(', '),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (amount != null)
                Text(title, style: _muted(colors))
              else
                Text(
                  title,
                  style: ProfessorLinksStyle.display(
                    20,
                    weight: FontWeight.w700,
                    color: trainingOriginTone(origin, colors),
                  ).copyWith(height: 1.25),
                ),
              if (u != null) ...[
                const SizedBox(height: 2),
                _UsageNumber(used: u.used, total: u.total),
                const SizedBox(height: 10),
                _UsageMarkers(
                  used: u.used,
                  total: u.total,
                  continuous: u.total > _maxMarkers,
                  color: trainingOriginColor(origin),
                ),
                const SizedBox(height: 10),
              ] else if (reais != null) ...[
                const SizedBox(height: 2),
                _BigNumber(
                  _reais(reais!),
                  prefix: r'R$',
                  color: trainingOriginTone(origin, colors),
                ),
              ] else
                const SizedBox(height: 6),
              if (strong != null) Text(strong, style: _strong(colors)),
            ],
          ),
          const SizedBox(height: 8),
          Text(lines.join('\n'), style: _muted(colors)),
        ],
      ),
    );
  }
}

class _UsageNumber extends StatelessWidget {
  const _UsageNumber({required this.used, required this.total});

  final int used;
  final int total;

  @override
  Widget build(BuildContext context) {
    final style = ProfessorLinksStyle.display(
      44,
      color: context.themeColors.onSurface,
    ).copyWith(height: 1.12);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          text: '$used',
          children: [
            TextSpan(
              text: ' de $total',
              style: style.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
          ],
        ),
        softWrap: false,
        style: style,
      ),
    );
  }
}

class _UsageMarkers extends StatelessWidget {
  const _UsageMarkers({
    required this.used,
    required this.total,
    required this.continuous,
    required this.color,
  });

  final int used;
  final int total;
  final bool continuous;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final track = context.themeColors.onSurface.withValues(alpha: 0.16);
    if (continuous) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: LinearProgressIndicator(
          value: used / total,
          minHeight: 26,
          color: color,
          backgroundColor: track,
        ),
      );
    }
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 26,
              decoration: BoxDecoration(
                color: i < used ? color : track,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ── vínculos ─────────────────────────────────────────────────────────────

/// "Onde eu treino": todos os vínculos num bloco só.
class TrainingLinksBlock extends StatelessWidget {
  const TrainingLinksBlock({
    super.key,
    required this.links,
    required this.todayKey,
    required this.onOpen,
  });

  final List<TrainingOriginLink> links;
  final String todayKey;
  final ValueChanged<TrainingOriginLink> onOpen;

  @override
  Widget build(BuildContext context) => TrainingPanelTile(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, l) in links.indexed)
          _LinkRow(
            key: Key('training-hub-link-${l.origin.name}-${l.id}'),
            link: l,
            todayKey: todayKey,
            divider: i < links.length - 1,
            onTap: () => onOpen(l),
          ),
      ],
    ),
  );
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    super.key,
    required this.link,
    required this.todayKey,
    required this.divider,
    required this.onTap,
  });

  final TrainingOriginLink link;
  final String todayKey;
  final bool divider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final l = link;
    final next = l.nextTraining;
    final origin = trainingOriginLabel(l.origin);
    final payer = '${trainingOriginPayerLabel(l.origin)} · ${l.plan}';
    TextStyle mono(double size, [Color? color]) =>
        ProfessorLinksStyle.mono(size, color: color ?? colors.onSurface);
    return Semantics(
      container: true,
      button: true,
      label: [
        origin,
        l.name,
        if (l.subtitle.isNotEmpty) l.subtitle,
        payer,
        'próxima aula: ${l.next}',
        ?l.notice,
      ].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: TrainingLinkRing(link: l),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(0, 14, 0, 16),
                  decoration: BoxDecoration(
                    border: divider
                        ? Border(
                            bottom: BorderSide(
                              color: ProfessorLinksStyle.line(colors),
                            ),
                          )
                        : null,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              origin.toUpperCase(),
                              style: mono(
                                10,
                                trainingOriginTone(l.origin, colors),
                              ).copyWith(letterSpacing: 0.6),
                            ),
                            const SizedBox(height: 2),
                            Text(l.name, style: _strong(colors, 16)),
                            if (l.subtitle.isNotEmpty)
                              Text(l.subtitle, style: _muted(colors)),
                            Text(payer, style: _muted(colors)),
                            if (l.notice != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                l.notice!,
                                style: _strong(colors, 13).copyWith(
                                  color: _noticeTone(l.noticeTone, colors),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'PRÓXIMA',
                            style: mono(
                              10,
                              trainingPanelMuted(colors),
                            ).copyWith(letterSpacing: 0.6),
                          ),
                          const SizedBox(height: 4),
                          if (next == null)
                            Text('—', style: mono(16))
                          else ...[
                            Text(
                              trainingRelativeDay(
                                next.dateKey,
                                todayKey,
                              ).toUpperCase(),
                              style: mono(12),
                            ),
                            const SizedBox(height: 2),
                            Text(next.startTime, style: mono(16)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// O azul do aviso informativo some no claro, como o da origem.
  static Color _noticeTone(TrainingLinkNoticeTone tone, AppThemeColors c) =>
      tone == TrainingLinkNoticeTone.info
      ? trainingOriginTone(TrainingOrigin.private, c)
      : c.readableTone(trainingLinkNoticeColor(tone));
}
