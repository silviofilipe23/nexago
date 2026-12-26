import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/formatting/app_currency_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../arena/domain/aulas/arena_class_billing_logic.dart'
    show arenaClassMonthName;
import '../../../arena/domain/aulas/arena_class_logic.dart';
import '../../../arena/presentation/aulas/widgets/arena_class_atoms.dart';
import '../../../messages/domain/messages.dart' show MyProfessor;
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/athlete_training.dart';
import '../../domain/class_review.dart';
import 'training_hub_panel_widgets.dart';
import 'training_hub_tiles.dart' show TrainingReviewStars;
import 'training_shortcuts.dart';

/// Blocos da aba Mais de Meus treinos: um por destino, já com o dado. Quem
/// decide o arranjo e as ações é a página.

// ── texto ────────────────────────────────────────────────────────────────

TextStyle _strong(
  AppThemeColors c, [
  double size = 12,
  FontWeight weight = FontWeight.w700,
]) => AppTypography.soraRegular(
  fontSize: size,
  fontWeight: weight,
  height: 1.33,
  color: c.onSurface,
);

TextStyle _muted(AppThemeColors c) => AppTypography.soraRegular(
  fontSize: 12,
  fontWeight: FontWeight.w600,
  height: 1.33,
  color: trainingPanelMuted(c),
);

TextStyle _mono(double size, Color color) =>
    ProfessorLinksStyle.mono(size, color: color).copyWith(height: 1.33);

/// Fonte grande o bastante para o bloco largo virar uma coluna.
bool _stacks(BuildContext context) => trainingPanelTextScale(context) > 1.3;

/// Rótulo do destino. No tamanho normal encolhe um pouco para caber numa
/// linha; com fonte ampliada (ou tela muito estreita), quebra.
class _Title extends StatelessWidget {
  const _Title(this.text, {this.wide = false, this.color});

  final String text;
  final bool wide;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      style: AppTypography.soraRegular(
        fontSize: wide ? 15 : 13,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        height: 1.35,
        color: color ?? context.themeColors.onSurface,
      ),
    );
    final fits =
        trainingPanelTextScale(context) <= 1.05 &&
        MediaQuery.sizeOf(context).width >= 350;
    return fits
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: label,
          )
        : label;
  }
}

/// Título à esquerda e a data à direita; com fonte grande, a data desce.
class _Header extends StatelessWidget {
  const _Header(this.title, {this.date});

  final String title;
  final String? date;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _Title(title, wide: true),
        if (date != null)
          Text(date!, style: _mono(12, context.themeColors.onSurface)),
      ],
    ),
  );
}

/// Número grande em mono: encolhe para caber, nunca corta.
class _Figure extends StatelessWidget {
  const _Figure(this.text, {required this.size, this.color});

  final String text;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style =
        ProfessorLinksStyle.mono(
          size,
          weight: FontWeight.w800,
          color: color ?? context.themeColors.onSurface,
        ).copyWith(
          height: 1,
          letterSpacing: -size * 0.066,
          leadingDistribution: TextLeadingDistribution.even,
        );
    final tight = TextStyle(letterSpacing: -size * 0.176);
    final colon = text.indexOf(':');
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        // O ":" do mono ocupa a largura de um número: aperta dos dois lados.
        colon < 1
            ? TextSpan(text: text)
            : TextSpan(
                children: [
                  TextSpan(text: text.substring(0, colon - 1)),
                  TextSpan(
                    text: text.substring(colon - 1, colon + 1),
                    style: tight,
                  ),
                  TextSpan(text: text.substring(colon + 1)),
                ],
              ),
        softWrap: false,
        style: style,
      ),
    );
  }
}

/// Conteúdo de altura mínima, com o título em cima e o dado embaixo.
class _Spread extends StatelessWidget {
  const _Spread({required this.minHeight, required this.children});

  final double minHeight;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: minHeight),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          c,
        ],
      ],
    ),
  );
}

/// "Tudo pago" com o check.
class _DoneLine extends StatelessWidget {
  const _DoneLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        Icon(Icons.check_circle_outline_rounded, size: 18, color: colors.win),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: _strong(colors))),
      ],
    );
  }
}

/// Dado ainda carregando: uma barra quieta no lugar do texto.
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    heightFactor: 1,
    child: Container(
      width: 88,
      height: 14,
      decoration: BoxDecoration(
        color: context.themeColors.onSurface.withValues(alpha: 0.08),
        borderRadius: AppRadii.smAll,
      ),
    ),
  );
}

/// Uma frase de estado vazio: o que falta e o que dá para fazer.
class _Empty extends StatelessWidget {
  const _Empty(this.title, this.hint);

  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _strong(colors)),
        const SizedBox(height: 2),
        Text(hint, style: _muted(colors)),
      ],
    );
  }
}

// ── datas ────────────────────────────────────────────────────────────────

/// "26/12" de `YYYY-MM-DD`.
String _dayMonth(String dateKey) {
  final p = dateKey.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}' : dateKey;
}

/// "sáb 26/12".
String trainingShortDate(String dateKey) => [
  trainingWeekdayDay(dateKey).split(' ').first.toLowerCase(),
  _dayMonth(dateKey),
].join(' ');

/// "Hoje", "Amanhã" ou "Sábado".
String _dayName(String dateKey, String todayKey) {
  final r = trainingRelativeDay(dateKey, todayKey);
  if (r == 'Hoje' || r == 'Amanhã') return r;
  final name = trainingWeekdayName(dateKey);
  return name.isEmpty ? r : name;
}

/// Situação que o aluno precisa saber; aula só marcada não diz nada.
String? _pendingState(TrainingSession t) => switch (t.state) {
  TrainingState.awaitingProfessor => 'Aguardando o professor',
  TrainingState.awaitingCenter => 'Aguardando o centro',
  TrainingState.excused => 'Falta avisada',
  _ => null,
};

// ── Minhas aulas ─────────────────────────────────────────────────────────

/// Próxima aula em destaque e a presença do mês em marcadores.
class TrainingMoreClassesTile extends StatelessWidget {
  const TrainingMoreClassesTile({
    super.key,
    required this.loading,
    required this.next,
    required this.stats,
    required this.todayKey,
    required this.onTap,
    required this.onAdd,
    required this.shortcuts,
    this.roomy = false,
  });

  final bool loading;
  final TrainingSession? next;
  final TrainingMonthStats? stats;
  final String todayKey;
  final VoidCallback onTap;

  /// Convite de quem ainda não tem aula marcada.
  final ({String label, VoidCallback onTap}) onAdd;
  final List<TrainingShortcut> shortcuts;

  /// Sem o bloco de avaliar embaixo: mais alto, hora maior.
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final t = next;
    final s = stats;
    final marked = s == null ? 0 : s.present + s.excused + s.absent;
    final month = arenaClassMonthName(todayKey);
    final state = t == null ? null : _pendingState(t);
    final where = t == null
        ? const <String>[]
        : [
            if (t.arenaName.isNotEmpty) t.arenaName else t.centerName,
            t.courtName,
            if (t.isPrivate) 'Particular',
            t.professorName,
          ].where((l) => l.trim().isNotEmpty).toList();
    return TrainingShortcutTile(
      title: 'Minhas aulas',
      semanticLabel: [
        'Minhas aulas',
        if (loading)
          'Carregando'
        else if (t == null)
          'Nenhuma aula marcada'
        else
          [
            'Próxima: ${_dayName(t.dateKey, todayKey).toLowerCase()}',
            '${trainingShortDate(t.dateKey)} às ${t.startTime}',
            trainingHeadline(t),
            ...where,
            ?state,
          ].join(', '),
        if (marked > 0)
          'Presença em $month: ${s!.present} de $marked '
              '${marked == 1 ? 'aula' : 'aulas'}',
      ].join('. '),
      explicitChildren: true,
      padding: const EdgeInsets.all(16),
      shortcuts: shortcuts,
      onTap: onTap,
      child: _Spread(
        // Sem aula para destacar, o bloco fica do tamanho do convite.
        minHeight: t == null && !loading ? 0 : (roomy ? 194 : 154),
        children: [
          ExcludeSemantics(
            child: _Header(
              'Minhas aulas',
              date: t == null
                  ? null
                  : trainingShortDate(t.dateKey).toUpperCase(),
            ),
          ),
          if (loading)
            const _Loading()
          else if (t == null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ExcludeSemantics(
                  child: _Empty(
                    'Nenhuma aula marcada',
                    'As aulas da sua turma e as particulares aparecem aqui.',
                  ),
                ),
                const SizedBox(height: 12),
                TrainingPanelPill(
                  key: const Key('training-more-classes-add'),
                  label: onAdd.label,
                  background: colors.onSurface,
                  foreground: colors.canvas,
                  onTap: onAdd.onTap,
                ),
              ],
            )
          else
            ExcludeSemantics(
              child: _when(context, t, where: where, state: state),
            ),
          if (marked > 0)
            ExcludeSemantics(
              child: _MonthPresence(
                month: month,
                present: s!.present,
                total: marked,
              ),
            ),
        ],
      ),
    );
  }

  Widget _when(
    BuildContext context,
    TrainingSession t, {
    required List<String> where,
    required String? state,
  }) {
    final colors = context.themeColors;
    final stacked = _stacks(context);
    final time = _Figure(t.startTime, size: roomy ? 86 : 76);
    final align = stacked ? TextAlign.start : TextAlign.end;
    final details = Column(
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(
          _dayName(t.dateKey, todayKey),
          textAlign: align,
          style: _strong(colors, 15, FontWeight.w800),
        ),
        for (final l in where)
          Text(
            l,
            textAlign: align,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _muted(colors),
          ),
        if (state != null)
          Text(
            state,
            textAlign: align,
            style: _strong(colors).copyWith(color: colors.pending),
          ),
      ],
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [time, const SizedBox(height: 8), details],
      );
    }
    return Row(
      children: [
        Expanded(flex: roomy ? 2 : 3, child: time),
        const SizedBox(width: 12),
        Expanded(flex: roomy ? 1 : 2, child: details),
      ],
    );
  }
}

class _MonthPresence extends StatelessWidget {
  const _MonthPresence({
    required this.month,
    required this.present,
    required this.total,
  });

  final String month;
  final int present;
  final int total;

  /// Acima disto os marcadores ficariam finos demais: vira barra contínua.
  static const int _maxMarkers = 16;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final muted = trainingPanelMuted(colors);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Presença em $month', style: _muted(colors))),
            const SizedBox(width: 8),
            Text.rich(
              TextSpan(
                text: '$present',
                style: TextStyle(color: colors.onSurface),
                children: [
                  TextSpan(
                    text: ' de $total',
                    style: TextStyle(color: muted),
                  ),
                ],
              ),
              style: _mono(12, muted),
            ),
          ],
        ),
        const SizedBox(height: 7),
        if (total > _maxMarkers)
          ClipRRect(
            borderRadius: AppRadii.smAll,
            child: LinearProgressIndicator(
              value: present / total,
              minHeight: 20,
              color: colors.win,
              backgroundColor: colors.onSurface.withValues(alpha: 0.16),
            ),
          )
        else
          Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: Container(
                    height: 20,
                    decoration: BoxDecoration(
                      color: i < present ? colors.win : null,
                      border: i < present
                          ? null
                          : Border.all(
                              color: colors.onSurface.withValues(alpha: 0.32),
                              width: 1.5,
                            ),
                      borderRadius: AppRadii.smAll,
                    ),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

// ── Minhas avaliações ────────────────────────────────────────────────────

/// Há treino para avaliar: bloco cheio, com as estrelas do mais recente.
class TrainingMorePendingReviewTile extends StatelessWidget {
  const TrainingMorePendingReviewTile({
    super.key,
    required this.pending,
    required this.onTap,
    required this.shortcuts,
  });

  final List<PendingReview> pending;
  final VoidCallback onTap;
  final List<TrainingShortcut> shortcuts;

  /// Cinco alvos de 44.
  static const double _starsWidth = 220;

  @override
  Widget build(BuildContext context) {
    const ink = ProfessorLinksStyle.onBrand;
    final first = pending.first;
    final t = first.training;
    final headline = trainingHeadline(t);
    final date = trainingShortDate(t.dateKey);
    final stars = TrainingReviewStars(
      reviewKey: first.key,
      keyPrefix: 'training-more-review-star',
      color: ink,
      size: 32,
      height: 44,
    );
    final count = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _Figure('${pending.length}', size: 84, color: ink),
          const SizedBox(width: 9),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'para\navaliar',
              style: AppTypography.soraRegular(
                fontSize: 12,
                height: 1.25,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
    final what = Padding(
      padding: const EdgeInsets.only(left: 7, right: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            headline,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              height: 1.27,
              color: ink,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            [date, if (t.professorName.isNotEmpty) t.professorName].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _mono(11.5, ink),
          ),
        ],
      ),
    );
    return TrainingShortcutTile(
      title: 'Minhas avaliações',
      semanticLabel: [
        'Minhas avaliações',
        '${pending.length} ${pending.length == 1 ? 'treino' : 'treinos'} '
            'para avaliar',
        [
          headline,
          date,
          if (t.professorName.isNotEmpty) t.professorName,
        ].join(', '),
      ].join('. '),
      explicitChildren: true,
      color: AppColors.brand,
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 5),
      shortcuts: shortcuts,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = box.maxWidth - _starsWidth;
          final stacked = side < 84 * trainingPanelTextScale(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ExcludeSemantics(
                child: _Title('Minhas avaliações', wide: true, color: ink),
              ),
              const SizedBox(height: 4),
              if (stacked) ...[
                ExcludeSemantics(child: count),
                const SizedBox(height: 8),
                ExcludeSemantics(
                  // Empilhado, o texto alinha com o título.
                  child: Transform.translate(
                    offset: const Offset(-7, 0),
                    child: what,
                  ),
                ),
                stars,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: side,
                      child: ExcludeSemantics(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 6, right: 4),
                          child: count,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: _starsWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ExcludeSemantics(child: what),
                          const SizedBox(height: 4),
                          stars,
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Nada para avaliar: bloco baixo.
class TrainingMoreReviewsTile extends StatelessWidget {
  const TrainingMoreReviewsTile({
    super.key,
    required this.loading,
    required this.hasReviews,
    required this.onTap,
    this.wide = false,
  });

  final bool loading;

  /// Já avaliou alguma aula; quem nunca avaliou não vê "Tudo avaliado".
  final bool hasReviews;
  final VoidCallback onTap;
  final bool wide;

  static const String _never = 'Avalie a aula depois do treino';

  @override
  Widget build(BuildContext context) {
    return TrainingShortcutTile(
      title: 'Minhas avaliações',
      semanticLabel: [
        'Minhas avaliações',
        if (loading) 'Carregando' else hasReviews ? 'Tudo avaliado' : _never,
      ].join('. '),
      padding: wide
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 14)
          : const EdgeInsets.all(14),
      onTap: onTap,
      child: _Spread(
        minHeight: 50,
        children: [
          _Title('Minhas avaliações', wide: wide),
          if (loading)
            const _Loading()
          else if (hasReviews)
            const _DoneLine('Tudo avaliado')
          else
            Text(_never, style: _muted(context.themeColors)),
        ],
      ),
    );
  }
}

// ── Planos e pagamentos ──────────────────────────────────────────────────

/// Mensalidade em aberto, de qualquer origem (arena, professor ou centro).
class TrainingOpenCharge {
  const TrainingOpenCharge({
    required this.payee,
    required this.reais,
    required this.dueDate,
    required this.overdue,
    this.pay,
  });

  final String payee;
  final double reais;

  /// `YYYY-MM-DD` ("" = sem data).
  final String dueDate;
  final bool overdue;

  /// Abre a fatura (`null` = paga direto a quem cobra).
  final VoidCallback? pay;
}

class TrainingMorePlansTile extends StatelessWidget {
  const TrainingMorePlansTile({
    super.key,
    required this.loading,
    required this.charges,
    required this.hasPlans,
    required this.onTap,
    required this.shortcuts,
  });

  final bool loading;

  /// Em ordem de vencimento.
  final List<TrainingOpenCharge> charges;

  /// Tem plano ativo ou já pagou algum: só aí "Tudo pago" faz sentido.
  final bool hasPlans;
  final VoidCallback onTap;
  final List<TrainingShortcut> shortcuts;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final first = charges.firstOrNull;
    if (first == null) {
      return TrainingShortcutTile(
        title: 'Planos e pagamentos',
        semanticLabel: [
          'Planos e pagamentos',
          if (loading)
            'Carregando'
          else
            hasPlans ? 'Tudo pago' : 'Nenhum plano ativo',
        ].join('. '),
        shortcuts: shortcuts,
        onTap: onTap,
        child: _Spread(
          minHeight: 50,
          children: [
            const _Title('Planos e pagamentos'),
            if (loading)
              const _Loading()
            else if (hasPlans)
              const _DoneLine('Tudo pago')
            else
              Text('Nenhum plano ativo', style: _muted(colors)),
          ],
        ),
      );
    }
    final n = charges.length;
    final overdue = charges.any((c) => c.overdue);
    final status = overdue ? 'VENCIDA' : 'EM ABERTO';
    final amount = formatBRL(
      charges.fold<double>(0, (s, c) => s + c.reais),
    ).replaceAll(RegExp(r'[^0-9.,\-]'), '').split(',');
    final verb = first.overdue ? 'Venceu' : 'Vence';
    final day = first.dueDate.isEmpty ? null : _dayMonth(first.dueDate);
    final muted = trainingPanelMuted(colors);
    final others = n == 2 ? '+1 outra' : '+${n - 1} outras';
    return TrainingShortcutTile(
      title: 'Planos e pagamentos',
      semanticLabel: [
        'Planos e pagamentos',
        [
          n == 1 ? 'Mensalidade em aberto' : '$n mensalidades em aberto',
          'R\$ ${amount.join(',')}',
          first.payee,
          if (day != null)
            '${n == 1 ? '' : 'a primeira '}${verb.toLowerCase()} $day',
        ].join(', '),
      ].join('. '),
      shortcuts: shortcuts,
      onTap: onTap,
      child: _Spread(
        minHeight: 134,
        children: [
          const _Title('Planos e pagamentos'),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                n == 1 ? status : '$n ${overdue ? 'A PAGAR' : status}',
                style: _mono(12, overdue ? colors.live : colors.pending),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(r'R$', style: _mono(13, muted)),
                    const SizedBox(width: 4),
                    _Figure(amount.first, size: 42),
                    const SizedBox(width: 2),
                    Text(',${amount.last}', style: _mono(13, muted)),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                [first.payee, if (n > 1) others].join(' '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _muted(colors),
              ),
            ],
          ),
          if (day != null)
            Text.rich(
              TextSpan(
                text: '$verb ',
                children: [
                  TextSpan(text: day, style: _mono(12, colors.onSurface)),
                ],
              ),
              style: _strong(colors),
            ),
        ],
      ),
    );
  }
}

// ── Meus professores ─────────────────────────────────────────────────────

class TrainingMoreProfessorsTile extends StatelessWidget {
  const TrainingMoreProfessorsTile({
    super.key,
    required this.professors,
    required this.failed,
    required this.onTap,
    required this.shortcuts,
    this.opening = false,
    this.roomy = false,
  });

  /// `null` = carregando (ou falhou, com [failed]).
  final List<MyProfessor>? professors;
  final bool failed;
  final VoidCallback onTap;
  final List<TrainingShortcut> shortcuts;

  /// Conversa sendo aberta pelo atalho.
  final bool opening;

  /// Arranjo "tudo em dia": iniciais maiores.
  final bool roomy;

  static const int _shown = 2;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final list = professors;
    final more = (list?.length ?? 0) - _shown;
    return TrainingShortcutTile(
      title: 'Meus professores',
      semanticLabel: [
        'Meus professores',
        if (list == null)
          failed ? 'Mensagem e agendamento' : 'Carregando'
        else if (list.isEmpty)
          'Nenhum professor ainda'
        else
          list.map((p) => p.name).join(', '),
        if (opening) 'Abrindo conversa',
      ].join('. '),
      shortcuts: shortcuts,
      onTap: onTap,
      child: _Spread(
        minHeight: roomy ? 134 : 86,
        children: [
          Row(
            children: [
              const Expanded(child: _Title('Meus professores')),
              if (opening) ...[
                const SizedBox(width: 6),
                SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.onSurface,
                  ),
                ),
              ],
            ],
          ),
          if (list == null)
            failed
                ? Text('Mensagem e agendamento', style: _muted(colors))
                : const _Loading()
          else if (list.isEmpty)
            const _Empty(
              'Nenhum ainda',
              'Entre numa turma ou aceite um convite.',
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, p) in list.take(_shown).indexed)
                  Expanded(
                    child: _Person(
                      size: roomy && more <= 0 ? 64 : 40,
                      name: trainingFirstName(p.name),
                      mark: (size) => ArenaClassAvatar(
                        initials: arenaClassInitials(p.name),
                        photoUrl: p.photoUrl,
                        size: size,
                        color: i == 0 ? AppColors.invite : AppColors.squad,
                      ),
                    ),
                  ),
                if (more > 0)
                  Expanded(
                    child: _Person(
                      size: 40,
                      name: more == 1 ? 'outro' : 'outros',
                      mark: (size) => Container(
                        width: size,
                        height: size,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.onSurface.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Text('+$more', style: _strong(colors)),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({required this.size, required this.name, required this.mark});

  final double size;
  final String name;
  final Widget Function(double size) mark;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      // As iniciais seguem o tamanho do anel, não o da fonte do aparelho.
      MediaQuery.withNoTextScaling(child: mark(size)),
      const SizedBox(height: 5),
      Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _strong(context.themeColors, 12, FontWeight.w600),
      ),
    ],
  );
}

// ── Aulas particulares ───────────────────────────────────────────────────

class TrainingMorePrivateTile extends StatelessWidget {
  const TrainingMorePrivateTile({
    super.key,
    required this.loading,
    required this.next,
    required this.canBook,
    required this.onTap,
    required this.shortcuts,
    this.wide = false,
  });

  final bool loading;
  final TrainingSession? next;

  /// Tem professor com quem agendar.
  final bool canBook;
  final VoidCallback onTap;
  final List<TrainingShortcut> shortcuts;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final t = next;
    final date = t == null ? null : trainingShortDate(t.dateKey);
    final pending = t == null ? null : _pendingState(t);
    final hint = canBook
        ? 'Escolha um horário e agende.'
        : 'Agende quando tiver um professor.';
    final status = pending == null
        ? const _DoneLine('Confirmada')
        : Text(pending, style: _strong(colors).copyWith(color: colors.pending));
    final List<Widget> content;
    if (loading || t == null) {
      content = [
        _Title('Aulas particulares', wide: wide),
        if (loading) const _Loading() else _Empty('Nenhuma marcada', hint),
      ];
    } else if (wide) {
      final stacked = _stacks(context);
      final time = _Figure(t.startTime, size: 56);
      final details = Column(
        crossAxisAlignment: stacked
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          Text(
            t.professorName,
            textAlign: stacked ? TextAlign.start : TextAlign.end,
            style: _strong(colors),
          ),
          const SizedBox(height: 2),
          if (pending != null || stacked)
            status
          else
            Text('Confirmada', style: _muted(colors)),
        ],
      );
      content = [
        _Header('Aulas particulares', date: date!.toUpperCase()),
        if (stacked)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [time, const SizedBox(height: 8), details],
          )
        else
          Row(
            children: [
              Expanded(child: time),
              const SizedBox(width: 12),
              Expanded(child: details),
            ],
          ),
      ];
    } else {
      content = [
        const _Title('Aulas particulares'),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(date!.toUpperCase(), style: _mono(12, colors.onSurface)),
            const SizedBox(height: 3),
            _Figure(t.startTime, size: 42),
            const SizedBox(height: 3),
            Text(
              t.professorName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _muted(colors),
            ),
          ],
        ),
        status,
      ];
    }
    return TrainingShortcutTile(
      title: 'Aulas particulares',
      semanticLabel: [
        'Aulas particulares',
        if (loading)
          'Carregando'
        else if (t == null)
          'Nenhuma marcada. $hint'
        else
          'Próxima: $date às ${t.startTime}, ${t.professorName}, '
              '${(pending ?? 'Confirmada').toLowerCase()}',
      ].join('. '),
      padding: wide ? const EdgeInsets.all(16) : const EdgeInsets.all(14),
      shortcuts: shortcuts,
      onTap: onTap,
      child: _Spread(
        minHeight: wide ? (t == null ? 58 : 90) : 134,
        children: content,
      ),
    );
  }
}

// ── Encontrar professor ──────────────────────────────────────────────────

/// Só a arte do radar: contar os professores por perto pediria uma busca.
class TrainingMoreFindTile extends StatelessWidget {
  const TrainingMoreFindTile({
    super.key,
    required this.onTap,
    this.roomy = false,
  });

  final VoidCallback onTap;
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final content = Padding(
      padding: const EdgeInsets.all(14),
      child: _Spread(
        minHeight: roomy ? 134 : 86,
        children: [
          const _Title('Encontrar professor'),
          Text('Perto\nde você', style: _strong(colors, 15, FontWeight.w800)),
        ],
      ),
    );
    return TrainingShortcutTile(
      title: 'Encontrar professor',
      semanticLabel: 'Encontrar professor. Perto de você',
      padding: EdgeInsets.zero,
      onTap: onTap,
      // Com fonte grande o texto ocupa o lugar da arte.
      child: trainingPanelTextScale(context) > 1.3
          ? content
          : CustomPaint(
              painter: _RadarPainter(ink: colors.onSurface, dot: colors.invite),
              child: content,
            ),
    );
  }
}

/// Você no centro e professores em volta. Decorativo.
class _RadarPainter extends CustomPainter {
  const _RadarPainter({required this.ink, required this.dot});

  final Color ink;
  final Color dot;

  /// Em raios do primeiro anel, a partir do centro.
  static const List<Offset> _dots = [
    Offset(-0.16, -0.89),
    Offset(-0.96, -0.26),
    Offset(-0.15, -1.65),
    Offset(-1.61, -0.93),
    Offset(-0.79, -1.95),
    Offset(-2.31, -0.84),
    Offset(-0.31, -2.50),
    Offset(-1.72, -2.00),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final ring = math.min(22.0, math.max(20.0, size.height * 0.15));
    final center = Offset(size.width - ring, size.height - ring * 0.9);
    final line = Paint()..style = PaintingStyle.stroke;
    for (final (i, alpha) in const [0.30, 0.20, 0.13].indexed) {
      canvas.drawCircle(
        center,
        ring * (i + 1),
        line..color = ink.withValues(alpha: alpha),
      );
    }
    final fill = Paint()..color = dot;
    for (final d in _dots) {
      canvas.drawCircle(center + d * ring, 3.2, fill);
    }
    canvas.drawCircle(center, 4.5, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_RadarPainter old) => old.ink != ink || old.dot != dot;
}
