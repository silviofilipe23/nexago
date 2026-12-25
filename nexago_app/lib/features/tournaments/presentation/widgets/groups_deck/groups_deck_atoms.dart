import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/tournament_group_standings_logic.dart';
import '../../../domain/tournament_groups_deck_logic.dart';
import '../../../domain/tournament_match_card_view_model.dart';

/// Cores da vista Deslize, derivadas do tema ativo. O desenho aprovado é
/// escuro; no claro os mesmos papéis saem das superfícies claras.
class GroupsDeckPalette {
  GroupsDeckPalette._({
    required this.canvas,
    required this.ink,
    required this.soft,
    required this.muted,
    required this.dim,
    required this.raised,
    required this.thumb,
    required this.disc,
    required this.hairline,
    required this.win,
    required this.live,
    required this.brandText,
    required this.pressed,
  });

  factory GroupsDeckPalette.of(BuildContext context) {
    final colors = context.themeColors;
    final ink = colors.onSurface;
    Color over(double alpha) => Color.alphaBlend(
          ink.withValues(alpha: alpha),
          colors.surfaceRaised,
        );
    return GroupsDeckPalette._(
      canvas: colors.canvas,
      ink: ink,
      soft: ink.withValues(alpha: 0.78),
      muted: colors.onSurfaceMuted,
      dim: ink.withValues(alpha: 0.28),
      raised: colors.surfaceRaised,
      thumb: over(0.1),
      disc: over(0.15),
      hairline: ink.withValues(alpha: 0.09),
      win: colors.win,
      live: colors.live,
      brandText: colors.brandText,
      pressed: colors.surfaceSheet,
    );
  }

  final Color canvas;
  final Color ink;

  /// Texto secundário forte: nome de quem está fora da zona, subtítulos.
  final Color soft;
  final Color muted;

  /// Marca apagada: derrota na forma, set perdido, fatia por jogar.
  final Color dim;
  final Color raised;
  final Color thumb;
  final Color disc;
  final Color hairline;
  final Color win;
  final Color live;
  final Color brandText;
  final Color pressed;

  /// Fundo da linha da dupla do atleta e da letra dele no trilho.
  Color get brand => AppColors.brand;

  /// Texto sobre o laranja cheio.
  Color get onBrand => AppColors.canvas;

  /// Ponto e fatia de "ao vivo": sempre o vermelho cru, que é marca, não texto.
  Color get liveFill => AppColors.live;
}

/// Toque com resposta de app: o alvo encolhe e apaga um pouco enquanto o dedo
/// está nele. [highlight] pinta o fundo no lugar de encolher (linhas de lista).
class GroupsDeckPressable extends StatefulWidget {
  const GroupsDeckPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.highlight,
    this.semanticLabel,
    this.selected,
    this.expanded,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? highlight;
  final String? semanticLabel;
  final bool? selected;
  final bool? expanded;

  @override
  State<GroupsDeckPressable> createState() => _GroupsDeckPressableState();
}

class _GroupsDeckPressableState extends State<GroupsDeckPressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value && mounted) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final calm = MediaQuery.disableAnimationsOf(context);
    final highlight = widget.highlight;
    Widget child = widget.child;
    if (highlight != null) {
      child = AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        color: _down ? highlight : highlight.withValues(alpha: 0),
        child: child,
      );
    } else {
      child = AnimatedScale(
        scale: _down && !calm ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: _down ? 0.72 : 1,
          duration: const Duration(milliseconds: 120),
          child: child,
        ),
      );
    }
    return Semantics(
      button: enabled,
      enabled: enabled,
      label: widget.semanticLabel,
      selected: widget.selected,
      expanded: widget.expanded,
      excludeSemantics: widget.semanticLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        child: child,
      ),
    );
  }
}

/// Ponto vermelho de "ao vivo", pulsando com [pulse] (0 = cheio).
class GroupsDeckLiveDot extends StatelessWidget {
  const GroupsDeckLiveDot({super.key, required this.pulse, this.size = 8});

  final Animation<double> pulse;
  final double size;

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: 0.35).animate(pulse),
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: AppColors.live,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// A letra do grupo, feita de fatias: uma por jogo. Enche de baixo para cima
/// conforme os jogos acabam; a fatia do jogo em quadra é vermelha e pulsa.
class GroupsDeckHeroLetter extends StatelessWidget {
  const GroupsDeckHeroLetter({
    super.key,
    required this.letter,
    required this.total,
    required this.done,
    required this.live,
    required this.pulse,
    required this.palette,
  });

  static const double width = 126;
  static const double height = 116;

  final String letter;
  final int total;
  final int done;
  final int live;
  final Animation<double> pulse;
  final GroupsDeckPalette palette;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size(width, height),
        painter: _SlicedLetterPainter(
          letter: letter,
          total: total,
          done: done,
          live: live,
          pulse: pulse,
          filled: palette.ink,
          empty: palette.disc,
          liveColor: palette.liveFill,
        ),
      ),
    );
  }
}

class _SlicedLetterPainter extends CustomPainter {
  _SlicedLetterPainter({
    required this.letter,
    required this.total,
    required this.done,
    required this.live,
    required this.pulse,
    required this.filled,
    required this.empty,
    required this.liveColor,
  }) : super(repaint: pulse);

  final String letter;
  final int total;
  final int done;
  final int live;
  final Animation<double> pulse;
  final Color filled;
  final Color empty;
  final Color liveColor;

  /// Tamanho em que a altura das maiúsculas da Sora dá a altura da caixa.
  static const _fontSize = 160.0;

  /// Ajuste óptico: haste reta encosta na margem, letra em ponta avança.
  static const _nudge = {'A': 5.0, 'B': -6.0, 'D': -6.0, 'E': -6.0, 'F': -6.0};

  TextPainter _painter(Color color) => TextPainter(
        text: TextSpan(
          text: letter,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: _fontSize,
            fontWeight: FontWeight.w800,
            height: 1,
            letterSpacing: 0,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final count = math.max(total, 1);
    final gap = count > 10 ? 2.0 : 3.0;
    final slice = (size.height - gap * (count - 1)) / count;
    final filledPainter = _painter(filled);
    final emptyPainter = _painter(empty);
    final livePainter = _painter(
      liveColor.withValues(alpha: 1 - 0.65 * pulse.value),
    );
    final baseline = filledPainter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final origin = Offset(
      -6 + (_nudge[letter] ?? 0),
      size.height - baseline,
    );
    for (var i = 0; i < count; i++) {
      final top = size.height - (i + 1) * slice - i * gap;
      // As pontas da letra passam um pouco da caixa nas curvas (C, O, S).
      final rect = Rect.fromLTRB(
        -8,
        top - (i == count - 1 ? 6 : 0),
        size.width + 14,
        top + slice + (i == 0 ? 6 : 0),
      );
      final painter = i < done
          ? filledPainter
          : (i < done + live ? livePainter : emptyPainter);
      canvas
        ..save()
        ..clipRect(rect);
      painter.paint(canvas, origin);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SlicedLetterPainter old) =>
      old.letter != letter ||
      old.total != total ||
      old.done != done ||
      old.live != live ||
      old.filled != filled ||
      old.empty != empty ||
      old.liveColor != liveColor;
}

/// Os dois discos de uma dupla: foto quando existe, iniciais quando não.
/// Neutros de propósito — a única linha colorida da tabela é a do atleta.
class GroupsDeckDuoDiscs extends StatelessWidget {
  const GroupsDeckDuoDiscs({
    super.key,
    required this.players,
    required this.fallbackName,
    required this.fill,
    required this.ink,
    required this.ring,
  });

  final List<TournamentMatchCardPlayerViewModel> players;

  /// Nome curto da dupla, de onde saem as iniciais sem elenco resolvido.
  final String fallbackName;
  final Color fill;
  final Color ink;

  /// Cor do fundo da linha: é ela que recorta o segundo disco sobre o primeiro.
  final Color ring;

  List<String> get _fallbackInitials => [
        for (final part in fallbackName.split(' / '))
          if (part.trim().isNotEmpty)
            part.trim().characters.first.toUpperCase(),
      ];

  @override
  Widget build(BuildContext context) {
    final initials = _fallbackInitials;
    final count = players.isNotEmpty
        ? math.min(players.length, 2)
        : math.min(math.max(initials.length, 1), 2);
    Widget disc(int index, double size) => _Disc(
          size: size,
          url: index < players.length ? players[index].avatarUrl : null,
          initials: index < players.length
              ? players[index].initials
              : (index < initials.length ? initials[index] : '?'),
          fill: fill,
          ink: ink,
        );
    return SizedBox(
      width: 70,
      height: 36,
      child: Stack(
        children: [
          Positioned(left: 0, top: 2, child: disc(0, 32)),
          if (count > 1)
            Positioned(
              left: 26,
              top: 0,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
                child: disc(1, 32),
              ),
            ),
        ],
      ),
    );
  }
}

class _Disc extends StatelessWidget {
  const _Disc({
    required this.size,
    required this.url,
    required this.initials,
    required this.fill,
    required this.ink,
  });

  final double size;
  final String? url;
  final String initials;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final photo = url?.trim() ?? '';
    final label = Center(
      child: Text(
        initials,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: AppTypography.soraRegular(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: ink,
          letterSpacing: -0.2,
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      clipBehavior: Clip.antiAlias,
      child: photo.isEmpty
          ? label
          : CachedNetworkImage(
              imageUrl: photo,
              width: size,
              height: size,
              fit: BoxFit.cover,
              placeholder: (_, _) => label,
              errorWidget: (_, _, _) => label,
            ),
    );
  }
}

/// Uma marca do desenho embaixo do nome: ponto da forma, barra de saldo, bloco
/// de set, barra de pontos.
class GroupsDeckMark {
  const GroupsDeckMark(this.rect, this.color);

  static const none = GroupsDeckMark(
    Rect.fromLTWH(0, 6, 8, 8),
    Color(0x00000000),
  );

  final Rect rect;
  final Color color;

  static GroupsDeckMark lerp(GroupsDeckMark a, GroupsDeckMark b, double t) =>
      GroupsDeckMark(
          Rect.lerp(a.rect, b.rect, t)!, Color.lerp(a.color, b.color, t)!);
}

/// As marcas de uma dupla para a [lens], na escala do grupo ([rows]) e
/// dentro de [width]. Sempre [_markSlots] marcas, para uma lente virar a
/// outra sem pulo.
List<GroupsDeckMark> groupsDeckMarks({
  required GroupsDeckLens lens,
  required GroupsDeckTeam team,
  required List<TournamentPoolStandingsRow> rows,
  required double width,
  required Color strong,
  required Color weak,
  required Color negative,
}) {
  final row = team.row;
  final marks = <GroupsDeckMark>[];
  void add(double l, double t, double w, double h, Color c) =>
      marks.add(GroupsDeckMark(Rect.fromLTWH(l, t, math.max(w, 0), h), c));
  int peak(int Function(TournamentPoolStandingsRow) of) =>
      rows.fold(1, (m, r) => math.max(m, of(r)));

  switch (lens) {
    case GroupsDeckLens.campaign:
      for (var i = 0; i < team.form.length && i < _markSlots; i++) {
        add(i * 14.0, 5, 10, 10, team.form[i] ? strong : weak);
      }
    case GroupsDeckLens.diff:
      final positive = rows.fold(0, (m, r) => math.max(m, r.pointsDiff));
      final negativeSide = rows.fold(0, (m, r) => math.max(m, -r.pointsDiff));
      final span = positive + negativeSide;
      final scale = (width - 2) / (span == 0 ? 1 : span);
      final zero = negativeSide * scale;
      final diff = row.pointsDiff;
      if (diff != 0) {
        final w = math.max(3.0, diff.abs() * scale);
        add(
          diff > 0 ? zero + 3 : zero - w - 1,
          6,
          w - 1,
          8,
          diff > 0 ? strong : negative,
        );
      }
      add(zero, 2, 2, 16, weak);
    case GroupsDeckLens.sets:
      final most = peak((r) => r.setsWon + r.setsLost);
      final w = math.min(24.0, (width - (most - 1) * 3) / most);
      final played = math.min(row.setsWon + row.setsLost, _markSlots);
      for (var i = 0; i < played; i++) {
        add(i * (w + 3), 6, w, 8, i < row.setsWon ? strong : weak);
      }
    case GroupsDeckLens.points:
      final scale = width / peak((r) => math.max(r.gamesWon, r.gamesLost));
      add(0, 4, row.gamesWon * scale, 5, strong);
      add(0, 11, row.gamesLost * scale, 5, negative);
  }
  while (marks.length < _markSlots) {
    marks.add(GroupsDeckMark.none);
  }
  return marks;
}

const _markSlots = 12;

class _MarksTween extends Tween<List<GroupsDeckMark>> {
  _MarksTween({super.begin, super.end});

  @override
  List<GroupsDeckMark> lerp(double t) => [
        for (var i = 0; i < end!.length; i++)
          GroupsDeckMark.lerp(
            i < begin!.length ? begin![i] : GroupsDeckMark.none,
            end![i],
            t,
          ),
      ];
}

/// Desenha as marcas e anima a troca de lente: cada marca desliza e muda de
/// tamanho até a posição nova.
class GroupsDeckMarksView extends StatelessWidget {
  const GroupsDeckMarksView({super.key, required this.marks});

  final List<GroupsDeckMark> marks;

  @override
  Widget build(BuildContext context) {
    final calm = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<List<GroupsDeckMark>>(
      tween: _MarksTween(begin: marks, end: marks),
      duration: calm ? Duration.zero : const Duration(milliseconds: 280),
      curve: const Cubic(0.2, 0.8, 0.2, 1),
      builder: (context, value, _) => CustomPaint(
        size: const Size(double.infinity, 18),
        painter: _MarksPainter(value),
      ),
    );
  }
}

class _MarksPainter extends CustomPainter {
  _MarksPainter(this.marks);

  final List<GroupsDeckMark> marks;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final mark in marks) {
      if (mark.color.a == 0 || mark.rect.width <= 0) continue;
      paint.color = mark.color;
      canvas.drawRRect(
        RRect.fromRectAndRadius(mark.rect, const Radius.circular(999)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) => old.marks != marks;
}

/// O Deslize foi desenhado e aprovado nos tamanhos finais de tela, então o
/// texto dele não passa pela redução geral de 90% do app ([AppTextScaler]).
/// A escala de fonte do sistema continua valendo.
class GroupsDeckTextScale extends StatelessWidget {
  const GroupsDeckTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scaler = media.textScaler;
    if (scaler is! AppTextScaler) return child;
    return MediaQuery(
      data: media.copyWith(textScaler: scaler.system),
      child: child,
    );
  }
}
