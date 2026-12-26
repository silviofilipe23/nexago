import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_bracket_rounds.dart';
import '../tournament_match_card_premium_skin.dart';
import '../tournament_match_live_badge.dart';

extension BracketRoundsPhaseSpeech on BracketRoundsPhase {
  /// O nome inteiro, para leitor de tela: "Repescagem, rodada 2".
  String get spokenLabel =>
      track == null ? label : '${track!.label}, ${label.toLowerCase()}';
}

/// Trilho de fases, na altura do polegar: uma pílula por fase, com o marcador
/// deslizando junto com o arrasto da chave.
class BracketRoundsRail extends StatefulWidget {
  const BracketRoundsRail({
    super.key,
    required this.phases,
    required this.position,
    required this.page,
    required this.onSelect,
  });

  final List<BracketRoundsPhase> phases;

  /// Avisa quando [page] muda.
  final Listenable position;

  /// Página atual, fracionária durante o arrasto.
  final ValueGetter<double> page;

  final ValueChanged<int> onSelect;

  static const _padding = 4.0;

  static double heightFor(TextScaler scaler) =>
      math.max(60, _padding * 2 + 12 + 5 + scaler.scale(12) * 1.3 + 18);

  @override
  State<BracketRoundsRail> createState() => _BracketRoundsRailState();
}

class _BracketRoundsRailState extends State<BracketRoundsRail> {
  ScrollController? _scroll;
  List<double> _lefts = const [];
  List<double> _widths = const [];
  double _viewport = 0;

  @override
  void initState() {
    super.initState();
    widget.position.addListener(_follow);
  }

  @override
  void didUpdateWidget(BracketRoundsRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.position != widget.position) {
      oldWidget.position.removeListener(_follow);
      widget.position.addListener(_follow);
    }
    if (oldWidget.phases.length != widget.phases.length ||
        oldWidget.position != widget.position) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _follow();
      });
    }
  }

  @override
  void dispose() {
    widget.position.removeListener(_follow);
    _scroll?.dispose();
    super.dispose();
  }

  /// Cor de quem é pintado pela máscara: só a opacidade conta.
  static const _mask = AppColors.black;

  static TextStyle get _labelStyle =>
      AppTypography.soraRegular(fontSize: 12, height: 1.3);

  void _measure(double available) {
    final scaler = MediaQuery.textScalerOf(context);
    final natural = [
      for (final phase in widget.phases)
        () {
          final painter = TextPainter(
            text: TextSpan(text: phase.shortLabel, style: _labelStyle),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final width = math.max(56.0, painter.width + 22);
          painter.dispose();
          return width;
        }(),
    ];
    final total = natural.fold(0.0, (a, b) => a + b);
    final spare = math.max(0.0, available - total) / natural.length;
    var x = 0.0;
    _widths = [for (final width in natural) width + spare];
    _lefts = [
      for (final width in _widths)
        () {
          final left = x;
          x += width;
          return left;
        }(),
    ];
    _viewport = available;
  }

  ({double left, double width}) _thumb() {
    final page = widget.page().clamp(0.0, widget.phases.length - 1.0);
    final a = page.floor();
    final b = page.ceil();
    final t = page - a;
    return (
      left: lerpDouble(_lefts[a], _lefts[b], t)!,
      width: lerpDouble(_widths[a], _widths[b], t)!,
    );
  }

  /// Rolagem que deixa a pílula ativa no meio do trilho.
  double _centeredOffset() {
    final thumb = _thumb();
    final content = _lefts.last + _widths.last;
    return (thumb.left + thumb.width / 2 - _viewport / 2).clamp(
      0.0,
      math.max(0.0, content - _viewport),
    );
  }

  void _follow() {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients || _lefts.isEmpty) return;
    if (_lefts.length != widget.phases.length) return;
    final target = _centeredOffset();
    if ((scroll.offset - target).abs() > 0.5) scroll.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final height = BracketRoundsRail.heightFor(
      MediaQuery.textScalerOf(context),
    );

    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: AppRadii.pillAll,
        boxShadow: [
          BoxShadow(
            color: colors.black.withValues(alpha: colors.isDark ? 0.6 : 0.14),
            blurRadius: 36,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: AppRadii.pillAll,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: AppRadii.pillAll,
              border: Border.all(
                color: colors.onSurface.withValues(alpha: 0.1),
              ),
            ),
            child: ColoredBox(
              color: colors.surfaceSheet.withValues(alpha: 0.86),
              child: Padding(
                padding: const EdgeInsets.all(BracketRoundsRail._padding),
                child: ClipRRect(
                  borderRadius: AppRadii.pillAll,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      _measure(constraints.maxWidth);
                      _scroll ??= ScrollController(
                        initialScrollOffset: _centeredOffset(),
                      );
                      return SingleChildScrollView(
                        controller: _scroll,
                        scrollDirection: Axis.horizontal,
                        child: ListenableBuilder(
                          listenable: widget.position,
                          builder: (context, _) => _content(colors),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(AppThemeColors colors) {
    final phases = widget.phases;
    final page = widget.page().clamp(0.0, phases.length - 1.0);
    final thumb = _thumb();

    double goldness(int index) =>
        phases[index].kind == BracketRoundsPhaseKind.finals ? 1 : 0;
    final gold = lerpDouble(
      goldness(page.floor()),
      goldness(page.ceil()),
      page - page.floor(),
    )!;

    return SizedBox(
      width: _lefts.last + _widths.last,
      child: Stack(
        children: [
          Positioned(
            left: thumb.left,
            width: thumb.width,
            top: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _thumbColor(colors, gold),
                borderRadius: AppRadii.pillAll,
              ),
            ),
          ),
          for (var i = 0; i < phases.length; i++)
            Positioned(
              left: _lefts[i],
              width: _widths[i],
              top: 0,
              bottom: 0,
              child: _item(
                colors,
                i,
                (1 - (page - i).abs()).clamp(0.0, 1.0),
                gold,
                thumb,
              ),
            ),
          // Grupos não é uma rodada da chave: um traço separa os dois mundos.
          if (phases.length > 1 &&
              phases.first.kind == BracketRoundsPhaseKind.groups)
            Positioned(
              left: _widths.first - 0.5,
              width: 1,
              top: 14,
              bottom: 14,
              child: ColoredBox(
                color: colors.onSurface.withValues(
                  // Some quando o marcador encosta nele.
                  alpha: 0.18 * (page - 1).clamp(0.0, 1.0),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Color _thumbColor(AppThemeColors colors, double gold) =>
      Color.lerp(colors.onSurface, kMatchCardGold, gold)!;

  Widget _item(
    AppThemeColors colors,
    int index,
    double active,
    double gold,
    ({double left, double width}) thumb,
  ) {
    final phase = widget.phases[index];
    // Pelo tom do marcador, não por mistura: a caminho do dourado no tema claro
    // ele passa por um marrom em que cinza nenhum se lê.
    final onThumb = _thumbColor(colors, gold).computeLuminance() > 0.18
        ? colors.black
        : AppColors.white;
    // Sobre o marcador o fundo é o inverso do tema: claro no escuro, escuro no
    // claro. O vermelho cru passa de 3:1 nos dois; no dourado, só o profundo.
    final liveOnThumb = Color.lerp(AppColors.live, AppColors.liveLight, gold)!;
    final (stateLabel, Widget icon, tone, toneOnThumb) = switch (phase.status) {
      BracketRoundsPhaseStatus.done => (
          'encerrada',
          const Icon(Icons.check_rounded, size: 15, color: _mask),
          colors.win,
          onThumb,
        ),
      BracketRoundsPhaseStatus.live => (
          'ao vivo',
          const BracketRoundsLiveDot(color: _mask),
          colors.live,
          liveOnThumb,
        ),
      BracketRoundsPhaseStatus.upcoming => (
          'a jogar',
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _mask, width: 2),
            ),
          ),
          colors.onSurface,
          onThumb,
        ),
    };

    // Ícone e texto trocam de cor na borda do marcador, não por inteiro: no
    // meio do arrasto metade deles está sobre o claro.
    Widget split(Widget child, Color outside, Color inside) => ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) {
            // O filho fica centrado na pílula; daí a posição dele no trilho.
            final start = _lefts[index] + (_widths[index] - bounds.width) / 2;
            double at(double x) =>
                ((x - start) / math.max(1, bounds.width)).clamp(0.0, 1.0);
            final from = at(thumb.left);
            final to = at(thumb.left + thumb.width);
            return LinearGradient(
              colors: [outside, outside, inside, inside, outside, outside],
              stops: [0, from, from, to, to, 1],
            ).createShader(bounds);
          },
          child: child,
        );

    return Semantics(
      button: true,
      selected: active > 0.5,
      label: [
        phase.spokenLabel,
        stateLabel,
        if (phase.hasAthleteMatch) 'você joga nesta fase',
      ].join(', '),
      excludeSemantics: true,
      onTap: () => widget.onSelect(index),
      child: GestureDetector(
        key: ValueKey('bracket-rail-${phase.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSelect(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 15,
              child: Center(child: split(icon, tone, toneOnThumb)),
            ),
            const SizedBox(height: 3),
            split(
              Text(
                phase.shortLabel,
                maxLines: 1,
                softWrap: false,
                style: _labelStyle.copyWith(color: _mask),
              ),
              colors.onSurface,
              onThumb,
            ),
          ],
        ),
      ),
    );
  }
}

/// Ao vivo no trilho: o ponto fica sempre cheio e só o halo pulsa. O ponto que
/// pulsa por inteiro cai a 35% e some sobre a pílula selecionada.
class BracketRoundsLiveDot extends StatelessWidget {
  const BracketRoundsLiveDot({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.center,
        children: [
          TournamentMatchCardLiveDot(
            size: 15,
            color: color.withValues(alpha: 0.3),
          ),
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ],
      );
}
