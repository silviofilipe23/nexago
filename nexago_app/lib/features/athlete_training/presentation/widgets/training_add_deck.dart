import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/formatting/app_currency_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/training_center.dart';
import '../../domain/training_plans.dart';
import 'training_add_art.dart';
import 'training_origin_widgets.dart' show trainingCenterColor;

/// Peças do deck de "Adicionar treino" (O3): pílulas, cartões, a entrada do
/// código no verso do cartão do centro e o botão fixo. O estado (o que está
/// em foco, o que foi enviado) mora em `AthleteTrainingAddPage`.

/// Vão entre os cartões do deck.
const double kTrainingAddCardGap = 12;

const Curve _spring = Cubic(.2, .9, .25, 1);

/// Cores e tipos do desenho, derivados do tema.
abstract final class TrainingAddStyle {
  /// Corpo do cartão: a cor da origem bem fechada sobre o fundo do tema.
  static Color cardBody(AppThemeColors c, Color accent) => Color.alphaBlend(
    accent.withValues(alpha: .16),
    c.isDark ? c.canvas : c.white,
  );

  /// Cor da origem como texto ou ícone sobre as superfícies do tema.
  /// `readableTone` não conhece o azul do particular nem o lilás do centro:
  /// no claro eles usam os tons escurecidos de mesmo matiz.
  static Color inkTone(AppThemeColors c, Color accent) {
    if (!c.isDark && accent == ProfessorLinksStyle.blue) {
      return AppColors.inviteLight;
    }
    if (!c.isDark && accent == trainingCenterColor) return AppColors.squadLight;
    return c.readableTone(accent);
  }

  /// Botão apagado (o código ainda não está completo).
  static Color offBackground(AppThemeColors c) => Color.alphaBlend(
    trainingCenterColor.withValues(alpha: c.isDark ? .22 : .28),
    c.isDark ? c.canvas : c.white,
  );

  static Color offForeground(AppThemeColors c) => c.isDark
      ? Color.lerp(trainingCenterColor, AppColors.white, .28)!
      : AppColors.squadLight;

  /// Botão neutro ("Entendi").
  static Color neutral(AppThemeColors c) =>
      Color.alphaBlend(c.onSurface.withValues(alpha: .12), c.surfaceSheet);

  /// Vermelho de texto: no escuro, mais claro que o `live` para o corpo 15.
  static Color error(AppThemeColors c) =>
      c.isDark ? Color.lerp(AppColors.live, AppColors.white, .23)! : c.live;

  static Color errorBackground(AppThemeColors c) => Color.alphaBlend(
    AppColors.live.withValues(alpha: c.isDark ? .22 : .12),
    c.isDark ? c.canvas : c.white,
  );

  static Color secondary(AppThemeColors c) => c.onSurface.withValues(alpha: .7);

  static TextStyle display(
    double size,
    double height, {
    Color? color,
    double tracking = -.035,
    FontWeight weight = FontWeight.w800,
  }) => AppTypography.soraRegular(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: size * tracking,
    height: height / size,
    color: color,
  );

  static TextStyle body(
    double size,
    double height, {
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => AppTypography.ui(
    fontSize: size,
    fontWeight: weight,
    height: height / size,
    color: color,
  );
}

/// Encolhe um tico enquanto o dedo está em cima.
class TrainingAddPressable extends StatefulWidget {
  const TrainingAddPressable({
    super.key,
    required this.onTap,
    required this.child,
  });

  final VoidCallback? onTap;
  final Widget child;

  @override
  State<TrainingAddPressable> createState() => _TrainingAddPressableState();
}

class _TrainingAddPressableState extends State<TrainingAddPressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final still = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      child: AnimatedScale(
        scale: _down && enabled && !still ? .96 : 1,
        duration: const Duration(milliseconds: 160),
        child: widget.child,
      ),
    );
  }
}

// ── pílulas ──────────────────────────────────────────────────────────────

class TrainingAddPill {
  const TrainingAddPill({
    required this.id,
    required this.label,
    required this.color,
    required this.flex,
  });

  final String id;
  final String label;
  final Color color;

  /// Peso da largura quando a fileira cabe na tela.
  final int flex;
}

/// Fileira de caminhos: ocupa a largura toda quando cabe e rola quando não.
class TrainingAddPills extends StatefulWidget {
  const TrainingAddPills({
    super.key,
    required this.pills,
    required this.active,
    required this.inset,
    required this.onSelect,
  });

  final List<TrainingAddPill> pills;
  final String active;
  final double inset;
  final ValueChanged<String> onSelect;

  @override
  State<TrainingAddPills> createState() => _TrainingAddPillsState();
}

class _TrainingAddPillsState extends State<TrainingAddPills> {
  final _keys = <String, GlobalKey>{};

  @override
  void didUpdateWidget(TrainingAddPills old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active ||
        old.pills.length != widget.pills.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  void _reveal() {
    if (!mounted) return;
    final target = _keys[widget.active]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: .5,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final still = MediaQuery.disableAnimationsOf(context);
    _keys.removeWhere((id, _) => widget.pills.every((p) => p.id != id));
    return SizedBox(
      height: 44,
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          key: const Key('training-add-pills'),
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: widget.inset),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: math.max(0, box.maxWidth - 2 * widget.inset),
            ),
            child: IntrinsicWidth(
              child: Row(
                children: [
                  for (final (i, p) in widget.pills.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      key: _keys.putIfAbsent(p.id, GlobalKey.new),
                      flex: p.flex,
                      child: Semantics(
                        container: true,
                        button: true,
                        selected: p.id == widget.active,
                        inMutuallyExclusiveGroup: true,
                        child: TrainingAddPressable(
                          key: Key('training-add-pill-${p.id}'),
                          onTap: () => widget.onSelect(p.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: AnimatedContainer(
                              duration: still
                                  ? Duration.zero
                                  : const Duration(milliseconds: 280),
                              height: 38,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: p.id == widget.active
                                    ? p.color
                                    : colors.surfaceRaised,
                                borderRadius: BorderRadius.circular(19),
                              ),
                              child: Text(
                                p.label,
                                maxLines: 1,
                                softWrap: false,
                                style: TrainingAddStyle.body(
                                  14,
                                  18,
                                  weight: FontWeight.w700,
                                  color: p.id == widget.active
                                      ? trainingAddInk
                                      : colors.onSurface.withValues(alpha: .82),
                                ).copyWith(letterSpacing: -.14),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── deck ─────────────────────────────────────────────────────────────────

/// Um cartão por gesto, encostando sempre no começo de um cartão — menos o
/// último, que encosta na borda direita (o fim da rolagem).
class TrainingAddSnapPhysics extends ScrollPhysics {
  const TrainingAddSnapPhysics({required this.step, super.parent});

  /// Largura do cartão mais o vão. É lida na hora, e os pontos de parada saem
  /// do fim da rolagem: o `Scrollable` guarda a primeira física que recebe, e
  /// os cartões e a largura da tela mudam depois.
  final double Function() step;

  @override
  TrainingAddSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      TrainingAddSnapPhysics(step: step, parent: buildParent(ancestor));

  /// Posição de rolagem do cartão [index].
  static double offsetOf(int index, double step, double max) =>
      math.min(index * step, max);

  /// Cartão mais perto da posição atual.
  static int indexAt(double pixels, double step, int count, double max) {
    var best = 0;
    for (var i = 1; i < count; i++) {
      final d = (offsetOf(i, step, max) - pixels).abs();
      if (d < (offsetOf(best, step, max) - pixels).abs()) best = i;
    }
    return best;
  }

  double _target(ScrollMetrics p, double velocity, double slop) {
    final max = p.maxScrollExtent;
    final width = step();
    if (width <= 0) return p.pixels;
    final stops = [for (var o = 0.0; o < max - 1; o += width) o, max];
    if (velocity > slop) {
      return stops.firstWhere((o) => o >= p.pixels, orElse: () => max);
    }
    if (velocity < -slop) {
      return stops.lastWhere((o) => o <= p.pixels, orElse: () => 0);
    }
    return stops.reduce(
      (a, b) => (b - p.pixels).abs() < (a - p.pixels).abs() ? b : a,
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final target = _target(position, velocity, tolerance.velocity);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// Lugar de um cartão no deck: fora de foco ele encolhe um pouco, preso à
/// borda que está espiando, e o toque nele traz o cartão para o foco.
class TrainingAddDeckSlot extends StatelessWidget {
  const TrainingAddDeckSlot({
    super.key,
    required this.width,
    required this.last,
    required this.focused,
    required this.before,
    required this.leaving,
    required this.onFocus,
    required this.onLeft,
    required this.child,
  });

  final double width;

  /// Sem o vão da direita.
  final bool last;
  final bool focused;

  /// Está à esquerda do cartão em foco.
  final bool before;

  /// Convite recusado: sai voando e o vizinho ocupa o lugar.
  final bool leaving;
  final VoidCallback onFocus;
  final VoidCallback onLeft;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final full = width + (last ? 0 : kTrainingAddCardGap);
    final card = AnimatedScale(
      scale: focused || leaving ? 1 : .955,
      alignment: before ? Alignment.centerRight : Alignment.centerLeft,
      duration: still ? Duration.zero : const Duration(milliseconds: 350),
      curve: _spring,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: focused || leaving ? null : onFocus,
        // Só o cartão em foco é lido e recebe toque; nos outros, as pílulas
        // levam até ele.
        child: ExcludeSemantics(
          excluding: !focused,
          child: IgnorePointer(ignoring: !focused, child: child),
        ),
      ),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: leaving ? 1 : 0),
      duration: Duration(milliseconds: still || !leaving ? 0 : 500),
      onEnd: leaving ? onLeft : null,
      child: card,
      builder: (context, t, child) {
        final fly = const Interval(
          0,
          .84,
          curve: Cubic(.5, 0, .8, .4),
        ).transform(t);
        final close = const Interval(
          .24,
          1,
          curve: Cubic(.3, .8, .3, 1),
        ).transform(t);
        return SizedBox(
          width: full * (1 - close),
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            minWidth: width,
            maxWidth: width,
            child: Opacity(
              opacity: 1 - const Interval(0, .6).transform(t),
              child: Transform.translate(
                offset: Offset(0, -120 * fly),
                child: Transform.rotate(
                  angle: -9 * math.pi / 180 * fly,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Moldura de um cartão. O conteúdo ocupa a altura toda e, quando não cabe
/// (tela baixa, letra grande), rola por dentro. Rolar também é o que deixa o
/// deck aceitar o puxar para atualizar.
class _CardFrame extends StatelessWidget {
  const _CardFrame({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(30),
    child: ColoredBox(
      color: color,
      child: CustomScrollView(
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
      ),
    ),
  );
}

/// Toca o quique da bola cada vez que o cartão ganha o foco.
class _Bounce extends StatefulWidget {
  const _Bounce({required this.active, required this.builder});

  final bool active;
  final Widget Function(Animation<double> bounce) builder;

  @override
  State<_Bounce> createState() => _BounceState();
}

class _BounceState extends State<_Bounce> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 920),
  );
  late final _bounce = CurvedAnimation(
    parent: _controller,
    curve: const Interval(.13, 1),
  );

  @override
  void didUpdateWidget(_Bounce old) {
    super.didUpdateWidget(old);
    if (widget.active &&
        !old.active &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bounce.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_bounce);
}

/// Título em linhas fixas que encolhe em vez de quebrar no meio da palavra.
class _FitTitle extends StatelessWidget {
  const _FitTitle(this.text, this.style);

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(text, softWrap: false, style: style),
    ),
  );
}

/// Cartão de pôster: desenho em cima, título e o texto do caminho embaixo.
class TrainingAddPosterCard extends StatelessWidget {
  const TrainingAddPosterCard({
    super.key,
    required this.art,
    required this.color,
    required this.height,
    required this.focused,
    required this.title,
    required this.lead,
    this.text,
    this.points = const [],
  });

  final TrainingAddArt art;
  final Color color;

  /// Altura do cartão: a parte de texto guarda a proporção do desenho.
  final double height;
  final bool focused;
  final String title;
  final String lead;
  final String? text;
  final List<(TrainingAddGlyph, String)> points;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tone = TrainingAddStyle.inkTone(colors, color);
    return _CardFrame(
      color: TrainingAddStyle.cardBody(colors, color),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 96),
              child: _Bounce(
                active: focused,
                builder: (bounce) =>
                    TrainingAddPoster(art: art, color: color, bounce: bounce),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: height * 278 / 576),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FitTitle(
                    title,
                    TrainingAddStyle.display(34, 38, color: colors.onSurface),
                  ),
                  SizedBox(height: text == null ? 8 : 10),
                  Text(
                    lead,
                    style: TrainingAddStyle.body(
                      17,
                      23,
                      weight: FontWeight.w500,
                      color: colors.onSurface,
                    ),
                  ),
                  if (text != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      text!,
                      style: TrainingAddStyle.body(
                        15.5,
                        22,
                        color: colors.onSurface.withValues(alpha: .8),
                      ),
                    ),
                  ],
                  for (final (i, (glyph, label)) in points.indexed) ...[
                    SizedBox(height: i == 0 ? 16 : 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Na altura da primeira linha, com qualquer letra.
                        SizedBox(
                          height: MediaQuery.textScalerOf(context).scale(22),
                          child: Center(
                            child: TrainingAddIcon(
                              glyph,
                              size: 22,
                              color: tone,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            label,
                            style: TrainingAddStyle.body(
                              15.5,
                              22,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── convite ──────────────────────────────────────────────────────────────

/// "Ter e Qui · 19:00" separado em dias ("Ter e qui") e hora ("19:00").
({String days, String time}) trainingAddSchedule(CenterEnrollment e) {
  final label = arenaPlanScheduleLabel([
    for (final w in e.weekdays)
      ArenaPlanSlot(className: e.className, weekday: w, startTime: e.startTime),
  ]);
  final days = label.split(' · ').first;
  return (
    days: days.isEmpty
        ? ''
        : days[0].toUpperCase() + days.substring(1).toLowerCase(),
    time: e.startTime,
  );
}

/// O convite do centro como ingresso: envelope, centro, turma e, depois do
/// picote, dia, hora e mensalidade.
class TrainingAddInviteCard extends StatelessWidget {
  const TrainingAddInviteCard({
    super.key,
    required this.invite,
    required this.height,
    required this.focused,
    required this.accepted,
  });

  final CenterInvite invite;

  /// Altura do cartão: baixo, o ingresso aperta os vãos para o aviso de LGPD
  /// caber inteiro acima do "Aceitar convite".
  final double height;
  final bool focused;
  final bool accepted;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: Duration(milliseconds: still ? 0 : 350),
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: accepted
          ? TrainingAddDoneCard(
              text: 'Você agora é aluno do ${invite.centerName}.',
              details: [
                if (invite.enrollments.length == 1) ...[
                  invite.enrollments.single.className,
                  [
                    trainingAddSchedule(invite.enrollments.single).days,
                    trainingAddSchedule(invite.enrollments.single).time,
                  ].where((s) => s.isNotEmpty).join(', '),
                ] else
                  for (final e in invite.enrollments) e.className,
              ].where((s) => s.isNotEmpty).join('\n'),
            )
          : _ticket(context),
    );
  }

  Widget _ticket(BuildContext context) {
    final i = invite;
    final compact = height < 470;
    final one = i.enrollments.length == 1 ? i.enrollments.single : null;
    final subtitle = switch (i.enrollments.length) {
      0 =>
        i.placeLabel.isEmpty
            ? 'O centro cadastrou você pelo seu e-mail.'
            : i.placeLabel,
      1 => one!.className,
      final n => '$n turmas',
    };
    final mono = ProfessorLinksStyle.mono(
      12,
      color: trainingAddInk,
    ).copyWith(letterSpacing: .24, height: 16 / 12);
    return _CardFrame(
      color: trainingCenterColor,
      child: Padding(
        padding: EdgeInsets.only(
          top: compact ? 16 : 22,
          bottom: compact ? 16 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                children: [
                  Expanded(child: Text('VOCÊ FOI CONVIDADO', style: mono)),
                  if (i.invitedAt != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      trainingPlanShortDate(i.invitedAt!).toUpperCase(),
                      style: mono,
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: compact ? 4 : 8),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: _Bounce(
                  active: focused,
                  builder: (bounce) => TrainingAddPoster(
                    art: TrainingAddArt.envelope,
                    color: trainingCenterColor,
                    bounce: bounce,
                  ),
                ),
              ),
            ),
            SizedBox(height: compact ? 8 : 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CenterName(i.centerName, compact: compact),
                  SizedBox(height: compact ? 0 : 4),
                  Text(
                    subtitle,
                    style: TrainingAddStyle.body(
                      18,
                      24,
                      weight: FontWeight.w600,
                      color: trainingAddInk,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: compact ? 4 : 11),
            const _TicketCut(),
            SizedBox(height: compact ? 2 : 7),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (one != null)
                    Padding(
                      padding: EdgeInsets.only(
                        right: 6,
                        bottom: compact ? 12 : 24,
                      ),
                      child: _TicketNumbers(one, compact: compact),
                    )
                  else
                    for (final (n, e) in i.enrollments.indexed)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: n < i.enrollments.length - 1 || compact
                              ? 12
                              : 24,
                        ),
                        child: _TicketLine(e),
                      ),
                  Text(
                    'Ao aceitar, o centro passa a ver sua conta NexaGO e '
                    'você concorda com o uso dos seus dados para as aulas e '
                    'cobranças (LGPD).',
                    style: TrainingAddStyle.body(
                      13.5,
                      19,
                      weight: FontWeight.w500,
                      color: trainingAddInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nome do centro: grande quando cabe numa linha; nome comprido usa um corpo
/// menor em até duas.
class _CenterName extends StatelessWidget {
  const _CenterName(this.name, {required this.compact});

  final String name;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final long = name.length > 16;
    final style = long
        ? TrainingAddStyle.display(26, 31, color: trainingAddInk)
        : TrainingAddStyle.display(
            compact ? 31 : 36,
            compact ? 36 : 42,
            tracking: -.04,
            color: trainingAddInk,
          );
    if (!long) return _FitTitle(name, style);
    return Semantics(
      header: true,
      child: Text(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

/// Picote do ingresso: tracejado e as duas mordidas na borda.
class _TicketCut extends StatelessWidget {
  const _TicketCut();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 28,
    child: CustomPaint(painter: _TicketCutPainter(context.themeColors.canvas)),
  );
}

class _TicketCutPainter extends CustomPainter {
  const _TicketCutPainter(this.hole);

  final Color hole;

  @override
  void paint(Canvas canvas, Size size) {
    final dash = Paint()..color = trainingAddInk.withValues(alpha: .55);
    final end = size.width - 24;
    for (var x = 24.0; x < end; x += 14) {
      canvas.drawRect(Rect.fromLTRB(x, 13, math.min(x + 7, end), 16), dash);
    }
    final cut = Paint()..color = hole;
    canvas
      ..drawCircle(const Offset(0, 14), 14, cut)
      ..drawCircle(Offset(size.width, 14), 14, cut);
  }

  @override
  bool shouldRepaint(_TicketCutPainter old) => old.hole != hole;
}

/// Uma turma só: dia e hora de um lado, valor do outro, em corpo grande.
class _TicketNumbers extends StatelessWidget {
  const _TicketNumbers(this.enrollment, {required this.compact});

  final CenterEnrollment enrollment;
  final bool compact;

  double get lineHeight => compact ? 34 : 40;

  @override
  Widget build(BuildContext context) {
    final e = enrollment;
    final s = trainingAddSchedule(e);
    final (label, value) = switch ((s.days.isEmpty, s.time.isEmpty)) {
      (false, false) => (s.days, s.time),
      (false, true) => ('Dias', s.days),
      (true, false) => ('Horário', s.time),
      _ => ('', ''),
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (value.isNotEmpty) ...[
          Flexible(flex: 9, child: _number(context, label, value)),
          const SizedBox(width: 12),
        ],
        Flexible(
          flex: 14,
          child: _number(
            context,
            e.isPack ? 'Pacote' : 'Mensalidade',
            formatBRLFromCents(e.priceCents),
          ),
        ),
      ],
    );
  }

  Widget _number(
    BuildContext context,
    String label,
    String value,
  ) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TrainingAddStyle.body(
            15,
            20,
            weight: FontWeight.w600,
            color: trainingAddInk,
          ),
        ),
        // Altura fixa: um valor que encolhe não desalinha o rótulo do outro.
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(32) * lineHeight / 32,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              softWrap: false,
              style: TrainingAddStyle.display(
                32,
                lineHeight,
                tracking: -.04,
                color: trainingAddInk,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Uma das várias turmas do convite.
class _TicketLine extends StatelessWidget {
  const _TicketLine(this.enrollment);

  final CenterEnrollment enrollment;

  @override
  Widget build(BuildContext context) {
    final e = enrollment;
    final s = trainingAddSchedule(e);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          e.className,
          style: TrainingAddStyle.body(
            16,
            21,
            weight: FontWeight.w700,
            color: trainingAddInk,
          ),
        ),
        Text(
          [
            s.days,
            s.time,
            '${formatBRLFromCents(e.priceCents)}${e.isPack ? '' : '/mês'}',
          ].where((p) => p.isNotEmpty).join(' · '),
          style: TrainingAddStyle.body(
            14.5,
            20,
            weight: FontWeight.w500,
            color: trainingAddInk,
          ),
        ),
      ],
    );
  }
}

/// "Pronto!" — entrou no centro, pelo convite ou pelo código.
class TrainingAddDoneCard extends StatelessWidget {
  const TrainingAddDoneCard({super.key, required this.text, this.details = ''});

  final String text;
  final String details;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return _CardFrame(
      key: const Key('training-add-done'),
      color: AppColors.win,
      child: Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: still ? 1 : 0, end: 1),
                duration: const Duration(milliseconds: 450),
                builder: (context, t, child) => Transform.scale(
                  scale: t < .6
                      ? .4 + .72 * Curves.easeOut.transform(t / .6)
                      : 1.12 - .12 * Curves.easeInOut.transform((t - .6) / .4),
                  child: child,
                ),
                child: Container(
                  width: 132,
                  height: 132,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: trainingAddInk,
                    shape: BoxShape.circle,
                  ),
                  child: const TrainingAddIcon(
                    TrainingAddGlyph.check,
                    size: 74,
                    color: AppColors.win,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Pronto!',
                      softWrap: false,
                      style: TrainingAddStyle.display(
                        52,
                        58,
                        tracking: -.04,
                        color: trainingAddInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    text,
                    style: TrainingAddStyle.display(
                      23,
                      30,
                      tracking: -.02,
                      weight: FontWeight.w700,
                      color: trainingAddInk,
                    ),
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      details,
                      style: TrainingAddStyle.body(
                        16,
                        22,
                        weight: FontWeight.w600,
                        color: trainingAddInk,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── código do centro ─────────────────────────────────────────────────────

/// Quantos caracteres tem o código de entrada (sem o hífen).
const int kTrainingAddCodeLength = 6;

/// "xk7q2m" → "XK7-Q2M": só letras e números, maiúsculas, hífen depois do 3º.
String formatTrainingAddCode(String raw) {
  final clean = raw.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  final code = clean.length > kTrainingAddCodeLength
      ? clean.substring(0, kTrainingAddCodeLength)
      : clean;
  return code.length > 3
      ? '${code.substring(0, 3)}-${code.substring(3)}'
      : code;
}

class _CodeFormatter extends TextInputFormatter {
  const _CodeFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = formatTrainingAddCode(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Vira o cartão do centro: [front] é o pôster, [back] a entrada do código.
class TrainingAddFlipCard extends StatefulWidget {
  const TrainingAddFlipCard({
    super.key,
    required this.flipped,
    required this.front,
    required this.back,
  });

  final bool flipped;
  final Widget front;
  final Widget back;

  @override
  State<TrainingAddFlipCard> createState() => _TrainingAddFlipCardState();
}

class _TrainingAddFlipCardState extends State<TrainingAddFlipCard>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
    value: widget.flipped ? 1 : 0,
  );

  @override
  void didUpdateWidget(TrainingAddFlipCard old) {
    super.didUpdateWidget(old);
    if (old.flipped == widget.flipped) return;
    final to = widget.flipped ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.value = to;
    } else {
      _turn.animateTo(to, curve: const Cubic(.3, .9, .3, 1));
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _turn,
    builder: (context, _) {
      final t = _turn.value;
      return Stack(
        fit: StackFit.expand,
        children: [
          _face(visible: t < .5, angle: t * math.pi, child: widget.front),
          if (widget.flipped || t > 0)
            _face(
              visible: t >= .5,
              angle: (t - 1) * math.pi,
              child: widget.back,
            ),
        ],
      );
    },
  );

  Widget _face({
    required bool visible,
    required double angle,
    required Widget child,
  }) => Visibility(
    visible: visible,
    maintainState: true,
    maintainAnimation: true,
    maintainSize: true,
    child: Transform(
      alignment: Alignment.center,
      transform: angle == 0
          ? Matrix4.identity()
          : (Matrix4.identity()
              ..setEntry(3, 2, -1 / 1400)
              ..rotateY(angle)),
      child: child,
    ),
  );
}

/// Verso do cartão do centro: seis casas, a linha de recado e "Sem código?".
class TrainingAddCodeCard extends StatelessWidget {
  const TrainingAddCodeCard({
    super.key,
    required this.size,
    required this.controller,
    required this.focusNode,
    required this.typing,
    required this.sending,
    required this.error,
    required this.shakes,
    required this.onSubmit,
    required this.onClose,
  });

  final Size size;
  final TextEditingController controller;
  final FocusNode focusNode;

  /// Teclado aberto: sobra só o que serve para digitar.
  final bool typing;
  final bool sending;
  final String? error;

  /// Muda a cada erro novo, para as casas tremerem.
  final int shakes;
  final VoidCallback onSubmit;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final letters = controller.text.replaceAll('-', '');
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final tight = size.height < 256 * scale;
    final help = !typing || size.height >= 420 * scale;
    final failed = error != null;
    final missing = kTrainingAddCodeLength - letters.length;
    final message = failed
        ? error!
        : sending
        ? 'Conferindo o código…'
        : letters.isEmpty
        ? 'São $kTrainingAddCodeLength letras e números.'
        : missing > 1
        ? 'Faltam $missing caracteres.'
        : missing == 1
        ? 'Falta 1 caractere.'
        : 'Código completo.';
    final title = TrainingAddStyle.display(
      tight ? 20 : 30,
      tight ? 26 : 36,
      color: colors.onSurface,
    );
    return _CardFrame(
      color: colors.surfaceSheet,
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, tight ? 8 : 16, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                crossAxisAlignment: tight
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: 4, top: tight ? 0 : 10),
                      child: _FitTitle(
                        tight
                            ? 'Digite o código do centro'
                            : 'Digite o código\ndo centro',
                        title,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    container: true,
                    button: true,
                    enabled: !sending,
                    label: 'Fechar código',
                    child: TrainingAddPressable(
                      key: const Key('training-add-code-close'),
                      onTap: sending ? null : onClose,
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: TrainingAddStyle.neutral(colors),
                          shape: BoxShape.circle,
                        ),
                        child: TrainingAddIcon(
                          TrainingAddGlyph.close,
                          size: 20,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: tight ? 8 : 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _Shake(
                times: shakes,
                child: SizedBox(
                  height: tight ? 52 : 68,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ExcludeSemantics(child: _cells(colors, letters, failed)),
                      _field(context),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: tight ? 8 : 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  key: const Key('training-add-code-message'),
                  style: TrainingAddStyle.body(
                    15.5,
                    22,
                    weight: FontWeight.w600,
                    color: failed
                        ? TrainingAddStyle.error(colors)
                        : missing == 0 && !sending
                        ? colors.onSurface
                        : TrainingAddStyle.secondary(colors),
                  ),
                ),
              ),
            ),
            if (help) ...[
              const SizedBox(height: 16),
              const Spacer(),
              _help(colors),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cells(AppThemeColors colors, String letters, bool failed) {
    // Seis casas, o hífen e os vãos de 6 (o cartão do desenho dá 41 a cada).
    final width = ((size.width - 32 - 12 - 36) / 6).clamp(28.0, 52.0);
    final focus = letters.length.clamp(0, kTrainingAddCodeLength - 1);
    Widget cell(int i) {
      final filled = i < letters.length;
      final here = i == focus && !sending && !failed;
      return Container(
        width: width,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: failed
              ? TrainingAddStyle.errorBackground(colors)
              : colors.onSurface.withValues(alpha: filled ? .14 : .07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            width: failed
                ? 2
                : here
                ? 2.5
                : 1,
            color: failed
                ? TrainingAddStyle.error(colors)
                : here
                ? TrainingAddStyle.inkTone(colors, trainingCenterColor)
                : ProfessorLinksStyle.line2(colors),
          ),
        ),
        child: filled
            // A casa tem tamanho fixo: a letra já nasce em corpo 32.
            ? Text(
                letters[i],
                textScaler: TextScaler.noScaling,
                style: ProfessorLinksStyle.mono(
                  32,
                  color: colors.onSurface,
                ).copyWith(height: 1.2),
              )
            : here
            ? _Caret(
                color: TrainingAddStyle.inkTone(colors, trainingCenterColor),
              )
            : null,
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < kTrainingAddCodeLength; i++) ...[
          if (i == 3)
            Center(
              child: Container(
                width: 12,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.onSurfaceMuted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          cell(i),
        ],
      ],
    );
  }

  /// O campo de verdade, invisível por cima das casas: teclado, colar e
  /// leitor de tela funcionam como em qualquer campo.
  Widget _field(BuildContext context) => TextSelectionTheme(
    data: const TextSelectionThemeData(
      selectionColor: Colors.transparent,
      selectionHandleColor: Colors.transparent,
    ),
    child: Semantics(
      label: 'Código de entrada do centro',
      child: TextField(
        key: const Key('training-add-code-field'),
        controller: controller,
        focusNode: focusNode,
        textAlignVertical: TextAlignVertical.center,
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.done,
        autocorrect: false,
        enableSuggestions: false,
        showCursor: false,
        inputFormatters: [
          // Enquanto confere, o código não muda.
          if (sending)
            TextInputFormatter.withFunction((old, _) => old)
          else
            const _CodeFormatter(),
        ],
        // Não fecha o teclado: se o código estiver errado, é só corrigir.
        onEditingComplete: onSubmit,
        style: const TextStyle(color: Colors.transparent, fontSize: 20),
        decoration: const InputDecoration(
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    ),
  );

  Widget _help(AppThemeColors colors) => Container(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 21),
    decoration: BoxDecoration(
      color: trainingCenterColor.withValues(alpha: colors.isDark ? .11 : .2),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TrainingAddKeyMark(
          color: TrainingAddStyle.inkTone(colors, trainingCenterColor),
        ),
        const SizedBox(height: 10),
        Text(
          'Sem código?',
          style: TrainingAddStyle.body(
            16,
            21,
            weight: FontWeight.w700,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Peça ao centro. Se ele cadastrar seu e\u2011mail, o convite '
          'aparece aqui.',
          style: TrainingAddStyle.body(
            14,
            20,
            color: TrainingAddStyle.secondary(colors),
          ),
        ),
      ],
    ),
  );
}

/// Cursor da casa da vez, piscando.
class _Caret extends StatefulWidget {
  const _Caret({required this.color});

  final Color color;

  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> {
  Timer? _timer;
  bool _on = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _on = true;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _timer = Timer.periodic(
      const Duration(milliseconds: 550),
      (_) => setState(() => _on = !_on),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    width: 3,
    height: 30,
    decoration: BoxDecoration(
      color: _on ? widget.color : Colors.transparent,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

/// Treme uma vez cada vez que [times] aumenta.
class _Shake extends StatefulWidget {
  const _Shake({required this.times, required this.child});

  final int times;
  final Widget child;

  @override
  State<_Shake> createState() => _ShakeState();
}

class _ShakeState extends State<_Shake> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );

  @override
  void didUpdateWidget(_Shake old) {
    super.didUpdateWidget(old);
    if (widget.times > old.times && !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) => Transform.translate(
      // 9 px para cada lado, começando e terminando no lugar.
      offset: Offset(-9 * math.sin(_controller.value * 5 * math.pi), 0),
      child: child,
    ),
  );
}

// ── botão fixo ───────────────────────────────────────────────────────────

/// O que o botão fixo diz e faz para o cartão em foco.
class TrainingAddAction {
  const TrainingAddAction({
    required this.keyName,
    required this.label,
    required this.background,
    this.foreground = trainingAddInk,
    this.arrow = true,
    this.busy = false,
    this.onTap,
  });

  final String keyName;
  final String label;
  final Color background;
  final Color foreground;
  final bool arrow;
  final bool busy;
  final VoidCallback? onTap;
}

/// "Recusar", ao lado do botão fixo, só no cartão de convite.
class TrainingAddDecline {
  const TrainingAddDecline({
    required this.keyName,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });

  final String keyName;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;
}

/// O botão principal, sempre no mesmo lugar: muda de cor e de rótulo com o
/// cartão em foco.
class TrainingAddDock extends StatelessWidget {
  const TrainingAddDock({super.key, required this.action, this.decline});

  final TrainingAddAction action;
  final TrainingAddDecline? decline;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          _DeclineSlot(decline: decline),
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              enabled: action.onTap != null,
              liveRegion: action.busy,
              child: TrainingAddPressable(
                onTap: action.onTap,
                child: AnimatedContainer(
                  duration: Duration(milliseconds: still ? 0 : 280),
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: action.background,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: ClipRect(
                    child: _RiseIn(
                      text: action.label,
                      child: FittedBox(
                        key: Key(action.keyName),
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (action.busy) ...[
                              TrainingAddSpinner(color: action.foreground),
                              const SizedBox(width: 10),
                            ],
                            Text(
                              action.label,
                              style: TrainingAddStyle.body(
                                17.5,
                                24,
                                weight: FontWeight.w700,
                                color: action.foreground,
                              ).copyWith(letterSpacing: -.175),
                            ),
                            if (action.arrow) ...[
                              const SizedBox(width: 10),
                              TrainingAddIcon(
                                TrainingAddGlyph.arrow,
                                size: 20,
                                color: action.foreground,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeclineSlot extends StatefulWidget {
  const _DeclineSlot({required this.decline});

  final TrainingAddDecline? decline;

  @override
  State<_DeclineSlot> createState() => _DeclineSlotState();
}

class _DeclineSlotState extends State<_DeclineSlot> {
  // Guarda o último para o botão encolher com o rótulo dentro.
  late TrainingAddDecline? _last = widget.decline;

  @override
  void didUpdateWidget(_DeclineSlot old) {
    super.didUpdateWidget(old);
    _last = widget.decline ?? _last;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final shown = widget.decline != null;
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: shown ? 1 : 0),
      duration: Duration(milliseconds: still ? 0 : 320),
      curve: _spring,
      builder: (context, t, _) {
        final d = _last;
        if (t == 0 || d == null) return const SizedBox.shrink();
        return IgnorePointer(
          ignoring: !shown,
          child: ExcludeSemantics(
            excluding: !shown,
            child: Padding(
              padding: EdgeInsets.only(right: 8 * t),
              child: Opacity(
                opacity: t.clamp(0, 1) * (d.enabled || d.busy ? 1 : .45),
                child: Semantics(
                  container: true,
                  button: true,
                  enabled: d.enabled,
                  child: TrainingAddPressable(
                    onTap: d.enabled ? d.onTap : null,
                    child: Container(
                      width: 112 * t,
                      height: 56,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: colors.surfaceSheet,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: OverflowBox(
                        key: Key(d.keyName),
                        minWidth: 112,
                        maxWidth: 112,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: d.busy
                                ? TrainingAddSpinner(
                                    color: colors.onSurface,
                                    label: 'Recusando',
                                  )
                                : FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'Recusar',
                                      style: TrainingAddStyle.body(
                                        16,
                                        22,
                                        weight: FontWeight.w600,
                                        color: colors.onSurface,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// O rótulo novo sobe para o lugar quando o texto muda.
class _RiseIn extends StatefulWidget {
  const _RiseIn({required this.text, required this.child});

  final String text;
  final Widget child;

  @override
  State<_RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<_RiseIn> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );

  @override
  void didUpdateWidget(_RiseIn old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text && !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = _spring.transform(_controller.value).clamp(0.0, 1.0);
      return Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: child,
        ),
      );
    },
  );
}

/// Arco girando (parado quando o sistema pede menos movimento).
class TrainingAddSpinner extends StatelessWidget {
  const TrainingAddSpinner({super.key, required this.color, this.label});

  final Color color;
  final String? label;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 18,
    child: CircularProgressIndicator(
      value: MediaQuery.disableAnimationsOf(context) ? .75 : null,
      strokeWidth: 2.5,
      strokeCap: StrokeCap.round,
      color: color,
      semanticsLabel: label,
    ),
  );
}

/// Recado curto que aparece logo acima do botão fixo.
class TrainingAddToast extends StatelessWidget {
  const TrainingAddToast(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final still = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: Semantics(
        liveRegion: true,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 300),
          curve: _spring,
          builder: (context, t, child) => Opacity(
            opacity: t.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(0, 14 * (1 - t)),
              child: child,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.onSurface,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: TrainingAddStyle.body(
                  14,
                  18,
                  weight: FontWeight.w600,
                  color: colors.canvas,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
