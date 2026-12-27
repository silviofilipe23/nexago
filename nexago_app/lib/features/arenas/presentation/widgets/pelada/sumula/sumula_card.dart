import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_motion.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../athlete/domain/sport_art_catalog.dart';
import '../../../../domain/booking_result_record.dart';
import '../../../../domain/pelada.dart';
import '../pelada_widgets.dart';
import 'sumula_board.dart';
import 'sumula_grow_box.dart';
import 'sumula_look.dart';
import 'sumula_marks.dart';
import 'sumula_open_body.dart';
import 'sumula_pressable.dart';

/// Uma pelada da lista: linha fechada que cresce no lugar até virar a súmula
/// inteira. Medalha, placar e seta são as mesmas peças nos dois estados; o
/// resto cruza.
class SumulaCard extends StatefulWidget {
  const SumulaCard({
    super.key,
    required this.saved,
    required this.uid,
    required this.viewerUid,
    required this.board,
    required this.onToggle,
    required this.onOpenDetail,
    required this.onShare,
  });

  final SavedBookingResult saved;

  /// Dono do histórico e quem está vendo (o mesmo, na lista do próprio atleta).
  final String uid;
  final String viewerUid;
  final SumulaBoard board;
  final VoidCallback onToggle;
  final VoidCallback onOpenDetail;
  final VoidCallback onShare;

  @override
  State<SumulaCard> createState() => _SumulaCardState();
}

class _SumulaCardState extends State<SumulaCard>
    with SingleTickerProviderStateMixin
    implements SumulaPiece {
  late final AnimationController _open =
      AnimationController.unbounded(vsync: this, value: 0);
  final GlobalKey _growKey = GlobalKey();
  bool _expanded = false;

  /// O miolo só existe enquanto há algo dele para ver.
  bool _alive = false;
  bool _pressed = false;

  @override
  String get id => widget.saved.bookingId;
  @override
  double get openness => _open.value;
  @override
  bool get moving => _open.isAnimating;
  @override
  RenderBox? get box =>
      mounted ? context.findRenderObject() as RenderBox? : null;
  @override
  RenderSumulaGrowBox? get growBox =>
      _growKey.currentContext?.findRenderObject() as RenderSumulaGrowBox?;

  @override
  void initState() {
    super.initState();
    widget.board
      ..register(this)
      ..addListener(_sync);
  }

  @override
  void didUpdateWidget(SumulaCard old) {
    super.didUpdateWidget(old);
    if (old.board == widget.board && old.saved.bookingId == id) return;
    old.board
      ..unregister(this)
      ..removeListener(_sync);
    widget.board
      ..register(this)
      ..addListener(_sync);
  }

  @override
  void dispose() {
    widget.board
      ..removeListener(_sync)
      ..unregister(this);
    _open.dispose();
    super.dispose();
  }

  void _sync() {
    final expanded = widget.board.openId == id;
    if (expanded == _expanded) return;
    final target = expanded ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _open.value = target;
      setState(() => _expanded = _alive = expanded);
      return;
    }
    setState(() {
      _expanded = expanded;
      _alive = true;
    });
    _open
        .animateWith(
      SpringSimulation(sumulaSpring, _open.value, target, _open.velocity),
    )
        .then((_) {
      if (!mounted) return;
      _open.value = target;
      if (!expanded) setState(() => _alive = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final s = widget.saved;
    final mine = peladaMineOf(s, widget.uid);
    if (mine == null) return const SizedBox.shrink();
    final photo = _alive ? SportArtCatalog.assetFor(s.sport) : null;
    final still = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(SumulaLook.cardRadius);

    final card = AnimatedScale(
      scale: _pressed && !still ? SumulaPressable.scale : 1,
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      child: CustomPaint(
        foregroundPainter: s.isConfirmed
            ? SumulaEdge.of(colors)
            : SumulaEdge(
                top: sumulaPendingEdge(colors),
                bottom: sumulaPendingEdge(colors),
              ),
        child: ClipRRect(
          borderRadius: radius,
          child: ColoredBox(
            color: SumulaLook.card(colors),
            child: SumulaGrowBox(
              key: _growKey,
              progress: _open,
              open: _alive
                  ? SumulaOpenBody(
                      saved: s,
                      mine: mine,
                      uid: widget.uid,
                      viewerUid: widget.viewerUid,
                      progress: _open,
                      photo: photo,
                      onCollapse: widget.onToggle,
                      onOpenDetail: widget.onOpenDetail,
                      onShare: widget.onShare,
                    )
                  : null,
              closed: Semantics(
                container: true,
                button: true,
                expanded: _expanded,
                label: '${_expanded ? 'Fechar' : 'Abrir'} súmula de '
                    '${peladaSpokenLabel(s, mine)}',
                onTap: widget.onToggle,
                excludeSemantics: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: Key('pelada-row-${s.bookingId}'),
                    onTap: widget.onToggle,
                    onHighlightChanged: (on) => setState(() => _pressed = on),
                    borderRadius: radius,
                    splashFactory: NoSplash.splashFactory,
                    hoverColor: Colors.transparent,
                    highlightColor: _expanded
                        ? Colors.transparent
                        : colors.onSurface.withValues(alpha: 0.06),
                    child: _ClosedRow(
                      saved: s,
                      mine: mine,
                      uid: widget.uid,
                      progress: _open,
                      onPhoto: photo != null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // As vizinhas da aberta escurecem e encolhem; ela mesma, não. As transições
    // escutam a animação direto: nada aqui é reconstruído a cada quadro.
    final dim = _Behind(widget.board.focus, _open);
    return RepaintBoundary(
      child: FadeTransition(
        opacity: dim.drive(Tween(begin: 1, end: 0.45)),
        child: ScaleTransition(
          scale: dim.drive(Tween(begin: 1, end: still ? 1 : 0.965)),
          child: card,
        ),
      ),
    );
  }
}

/// Quanto uma linha está atrás da súmula aberta: 0 quando nada está aberto ou
/// quando a aberta é ela.
class _Behind extends CompoundAnimation<double> {
  _Behind(Animation<double> focus, Animation<double> self)
      : super(first: focus, next: self);

  @override
  double get value => (first.value - next.value).clamp(0.0, 1.0);
}

/// A linha fechada, e as peças dela que viajam quando a súmula abre.
class _ClosedRow extends StatelessWidget {
  const _ClosedRow({
    required this.saved,
    required this.mine,
    required this.uid,
    required this.progress,
    required this.onPhoto,
  });

  final SavedBookingResult saved;
  final PeladaMine mine;
  final String uid;
  final Animation<double> progress;
  final bool onPhoto;

  static const double _minHeight = 100;
  static const double _medalInset = 14;
  static const double _textLeft = 88;
  static const double _right = 32;
  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final stacked = SumulaScale.of(context).stacked;
    final win = PeladaStyle.win(colors);
    final ink = colors.onSurface;
    final soft = SumulaLook.soft(colors);
    final score = sumulaScoreSpan(mine, win: win, ink: ink);
    final balance = sumulaBalanceSpan(mine, soft: soft, ink: ink);
    final tag = saved.isConfirmed
        ? null
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: PeladaStatusTagView(saved: saved),
          );

    final text = stacked
        ? _StackedText(
            saved: saved,
            mine: mine,
            uid: uid,
            score: score,
            balance: balance,
            tag: tag,
          )
        : _RowText(
            saved: saved,
            mine: mine,
            uid: uid,
            scoreWidth: sumulaTextWidth(context, score) + _gap,
            balanceWidth: sumulaTextWidth(context, balance) + _gap,
            tag: tag,
          );

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
      child: Stack(
        // O placar aberto desce para fora da altura da linha.
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(_textLeft, 13, _right, 12),
            child: _Leaving(progress: progress, child: text),
          ),
          if (!stacked) ...[
            _Travelling(
              progress: progress,
              top: 13,
              right: _right,
              shift: const Offset(16, 103),
              grow: 0.5,
              alignment: Alignment.topRight,
              builder: (_, t) => Text.rich(
                sumulaScoreSpan(
                  mine,
                  win: Color.lerp(win, AppColors.win, onPhoto ? t : 0)!,
                  ink: Color.lerp(ink, SumulaLook.onPhoto, onPhoto ? t : 0)!,
                ),
                maxLines: 1,
              ),
            ),
            _Travelling(
              progress: progress,
              top: 37,
              right: _right,
              shift: const Offset(16, 113),
              grow: 0.14,
              alignment: Alignment.topRight,
              builder: (_, t) => Text.rich(
                sumulaBalanceSpan(
                  mine,
                  soft: Color.lerp(
                    soft,
                    SumulaLook.onPhotoFaint,
                    onPhoto ? t : 0,
                  )!,
                  ink: Color.lerp(ink, SumulaLook.onPhoto, onPhoto ? t : 0)!,
                ),
                maxLines: 1,
              ),
            ),
          ],
          _Travelling(
            progress: progress,
            top: 20,
            left: _medalInset,
            shift: const Offset(2, -4),
            grow: 0.4,
            alignment: Alignment.topLeft,
            builder: (_, t) => SumulaMedal(
              position: mine.position,
              of: mine.teamsCount,
              counts: saved.isConfirmed,
              photo: onPhoto ? t : 0,
            ),
          ),
          _Travelling(
            progress: progress,
            top: 28,
            right: -4,
            shift: const Offset(-14, -18),
            alignment: Alignment.center,
            builder: (_, _) => SumulaToggle(open: progress.value),
          ),
        ],
      ),
    );
  }
}

/// Peça que muda de lugar e de tamanho junto com a abertura.
class _Travelling extends StatelessWidget {
  const _Travelling({
    required this.progress,
    required this.top,
    this.left,
    this.right,
    required this.shift,
    this.grow = 0,
    required this.alignment,
    required this.builder,
  });

  final Animation<double> progress;
  final double top;
  final double? left;
  final double? right;
  final Offset shift;
  final double grow;
  final Alignment alignment;

  /// Recebe a abertura presa entre 0 e 1, para as cores.
  final Widget Function(BuildContext context, double t) builder;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      child: AnimatedBuilder(
        animation: progress,
        builder: (context, _) {
          final o = progress.value;
          return Transform.translate(
            offset: shift * o,
            child: Transform.scale(
              scale: math.max(0, 1 + grow * o),
              alignment: alignment,
              child: builder(context, o.clamp(0.0, 1.0)),
            ),
          );
        },
      ),
    );
  }
}

/// O texto da linha some logo no começo da abertura e volta só no fim.
class _Leaving extends StatelessWidget {
  const _Leaving({required this.progress, required this.child});

  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: progress,
        builder: (_, child) {
          final o = progress.value;
          return Opacity(
            opacity: (1 - 5 * o).clamp(0.0, 1.0),
            child: Transform.translate(offset: Offset(0, 10 * o), child: child),
          );
        },
        child: child,
      );
}

/// `SÁB 19 · Arena Beira Lago`.
TextSpan _whereSpan(BuildContext context, SavedBookingResult s) {
  final colors = context.themeColors;
  final day = peladaDayParts(s);
  return TextSpan(
    text: '${day.weekday} ${day.day}',
    style: SumulaType.mono(
      13,
      line: 18,
      spacing: -0.2,
      color: colors.onSurface,
    ),
    children: [
      TextSpan(
        text: ' · ${s.arenaName}',
        style: SumulaType.sora(
          13,
          line: 18,
          weight: FontWeight.w600,
          color: SumulaLook.mid(colors),
        ).copyWith(wordSpacing: 0),
      ),
    ],
  );
}

/// `08:00–10:00 · Quadra 2`.
TextSpan _whenSpan(BuildContext context, SavedBookingResult s) {
  final color = SumulaLook.soft(context.themeColors);
  return TextSpan(
    text: peladaTimeRange(s),
    style: SumulaType.mono(
      12,
      line: 16,
      weight: FontWeight.w600,
      spacing: -0.3,
      color: color,
    ),
    children: [
      if (s.courtName != null)
        TextSpan(
          text: ' · ${s.courtName}',
          style: SumulaType.sora(12, line: 16, color: color)
              .copyWith(wordSpacing: 0),
        ),
    ],
  );
}

TextStyle _titleStyle(BuildContext context) => SumulaType.sora(
      18,
      line: 22,
      weight: FontWeight.w800,
      spacing: -0.5,
      color: context.themeColors.onSurface,
    );

/// As três linhas do desenho; a direita das duas primeiras é do placar.
class _RowText extends StatelessWidget {
  const _RowText({
    required this.saved,
    required this.mine,
    required this.uid,
    required this.scoreWidth,
    required this.balanceWidth,
    required this.tag,
  });

  final SavedBookingResult saved;
  final PeladaMine mine;
  final String uid;
  final double scoreWidth;
  final double balanceWidth;
  final Widget? tag;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(right: scoreWidth),
          child: Text(
            peladaRowTitle(mine),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _titleStyle(context),
          ),
        ),
        const SizedBox(height: 2),
        Padding(
          padding: EdgeInsets.only(right: balanceWidth),
          child: Text.rich(
            _whereSpan(context, saved),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Text.rich(
                _whenSpan(context, saved),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            _Faces(saved: saved, uid: uid),
          ],
        ),
        if (tag case final tag?) ...[const SizedBox(height: 6), tag],
      ],
    );
  }
}

/// Com a fonte do sistema grande: uma coisa por linha, quebrando em vez de
/// cortar.
class _StackedText extends StatelessWidget {
  const _StackedText({
    required this.saved,
    required this.mine,
    required this.uid,
    required this.score,
    required this.balance,
    required this.tag,
  });

  final SavedBookingResult saved;
  final PeladaMine mine;
  final String uid;
  final TextSpan score;
  final TextSpan balance;
  final Widget? tag;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(peladaRowTitle(mine), style: _titleStyle(context)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [Text.rich(score), Text.rich(balance)],
        ),
        const SizedBox(height: 4),
        Text.rich(_whereSpan(context, saved)),
        const SizedBox(height: 2),
        Text.rich(_whenSpan(context, saved)),
        const SizedBox(height: 6),
        _Faces(saved: saved, uid: uid),
        if (tag case final tag?) ...[const SizedBox(height: 6), tag],
      ],
    );
  }
}

class _Faces extends StatelessWidget {
  const _Faces({required this.saved, required this.uid});

  final SavedBookingResult saved;
  final String uid;

  @override
  Widget build(BuildContext context) => SumulaFaces(
        players: peladaOthers(saved, uid),
        size: 28,
        border: SumulaLook.card(context.themeColors),
      );
}
