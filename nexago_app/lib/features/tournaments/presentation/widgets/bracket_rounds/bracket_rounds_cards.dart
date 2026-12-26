import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_match_card_row.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../../../domain/tournament_match_display.dart';
import '../nexa_duo_avatars.dart';
import '../tournament_match_card_premium_skin.dart';
import '../tournament_match_live_badge.dart';
import 'bracket_rounds_connectors.dart';

/// Formato do card na chave em rodadas.
enum BracketRoundsCardKind {
  /// Jogo encerrado numa fase cheia: nº ao lado, duas linhas.
  dense,

  /// Cabeçalho + duas linhas.
  standard,

  /// Fase curta com vaga em aberto: cada lado diz de onde vem a dupla.
  roomy,

  /// Próximo jogo do atleta, em laranja cheio.
  hero,

  /// Final, em ouro.
  finalMatch,

  /// 3º lugar, em bronze.
  thirdPlace,
}

/// Tudo o que um card precisa, já resolvido pela tela.
class BracketRoundsCardData {
  const BracketRoundsCardData({
    required this.viewModel,
    required this.row,
    required this.kind,
    required this.isProjected,
    this.subA,
    this.subB,
    this.projectedA = false,
    this.projectedB = false,
    this.feederA = 0,
    this.feederB = 0,
  });

  final TournamentMatchCardViewModel viewModel;
  final TournamentMatchRow row;
  final BracketRoundsCardKind kind;

  /// Ainda não é jogo do atleta, mas será se ele continuar vencendo.
  final bool isProjected;

  /// De onde vem (ou contra quem se decide) a dupla de cada lado.
  final String? subA;
  final String? subB;

  /// O lado que o atleta ocupa se chegar lá.
  final bool projectedA;
  final bool projectedB;

  /// Nº do jogo que decide a vaga em aberto de cada lado; 0 sem ligação.
  final int feederA;
  final int feederB;

  TournamentMatchRowSide side(bool isA) => isA ? row.sideA : row.sideB;
  String? sub(bool isA) => isA ? subA : subB;
  bool projected(bool isA) => isA ? projectedA : projectedB;
  int feeder(bool isA) => isA ? feederA : feederB;

  /// Na final, se há o que dizer abaixo dos nomes. Chave sem fiação e sem dupla
  /// definida deixaria meia quadra vazia.
  bool get hasSideDetails => const [true, false].any(
        (isA) => !side(isA).tbd || sub(isA) != null || projected(isA),
      );

  bool get isLive => row.state == TournamentMatchRowState.live;
  bool get isDone => row.state == TournamentMatchRowState.done;
  bool get isCanceled => row.state == TournamentMatchRowState.canceled;
  bool get hasTime => row.state == TournamentMatchRowState.scheduled;

  /// `stateLabel` de partida agendada é a hora, com o dia na frente quando não
  /// é hoje ("28/12 · 10:40"). A chave dá pesos diferentes aos dois.
  String get time => row.stateLabel.split(' · ').last;
  String get day {
    final parts = row.stateLabel.split(' · ');
    return hasTime && parts.length > 1 ? parts.first : '';
  }

  String get court => matchCourtLabelForCard(viewModel.match);

  /// Placar de cada set. Num jogo de set único o que interessa são os games
  /// (6 × 3), não o "1 × 0" em sets.
  List<({int a, int b, bool inProgress})> get sets =>
      matchDisplaySets(viewModel.match);

  bool get isSingleSet => sets.length == 1 && matchBestOf(viewModel.match) == 1;

  String mainScore(bool isA) {
    if (isDone) {
      if (sets.isEmpty) return '';
      if (isSingleSet) return '${isA ? sets.single.a : sets.single.b}';
    }
    final score = side(isA).score;
    return score == '—' ? '' : score;
  }

  /// Parciais fechadas, para jogo de mais de um set.
  List<int> partials(bool isA) => isSingleSet
      ? const []
      : [
          for (final set in sets)
            if (!set.inProgress) isA ? set.a : set.b,
        ];
}

/// Alturas fixas por formato: a geometria da chave precisa delas ANTES do
/// layout para fechar os cotovelos no meio dos cards. Crescem com o tamanho de
/// texto do sistema.
class BracketRoundsMetrics {
  const BracketRoundsMetrics({required this.scaler, required this.columnWidth});

  final TextScaler scaler;
  final double columnWidth;

  static const cardGap = 10.0;

  double line(double fontSize, double ratio) =>
      (scaler.scale(fontSize) * ratio).ceilToDouble() + 1;

  /// Coluna apertada (320 de largura ou texto grande): a hora sobe para o
  /// cabeçalho e as parciais e os avatares somem, para o nome da dupla caber.
  bool get isTight => columnWidth < 270 || scaler.scale(14) > 16;

  double get teamRow => math.max(27, line(14, 1.4));
  double get roomyRow => math.max(38, line(14, 1.4) + line(11.5, 1.4));
  double headerHeight({required bool withTime}) =>
      withTime ? line(18, 1.2) : line(10.5, 1.4);
  double get heroRow => math.max(30, line(16, 1.4));
  double get heroLiveRow => math.max(40, line(30, 1.2));
  double get heroTime => line(54, 1.06);
  double get finalTime => line(60, 1.04);
  double get finalName => line(15, 1.3) * 2;
  double get finalSub => math.max(30, line(12, 1.4) * 2);
  double get finalTag => math.max(26, line(11, 1.4) + 10);

  double heightOf(BracketRoundsCardData data) {
    switch (data.kind) {
      case BracketRoundsCardKind.dense:
        return teamRow * 2 + 2 + 12;
      case BracketRoundsCardKind.standard:
        final header = headerHeight(withTime: isTight && data.hasTime);
        return header + 5 + teamRow * 2 + 2 + 21;
      case BracketRoundsCardKind.roomy:
        final header = headerHeight(withTime: data.hasTime);
        return header + 7 + roomyRow * 2 + 6 + 23;
      case BracketRoundsCardKind.hero:
        final header = line(11, 1.4);
        final body = data.isLive
            ? heroLiveRow * 2
            : heroTime + 10 + 2 + 12 + heroRow * 2 + 4;
        return 32 + header + 8 + body;
      case BracketRoundsCardKind.finalMatch:
        return 34 +
            line(11, 1.4) +
            2 +
            finalTime +
            2 +
            line(18, 1.3) +
            14 +
            30 +
            finalName +
            (data.hasSideDetails ? 4 + finalSub + 8 + finalTag : 0);
      case BracketRoundsCardKind.thirdPlace:
        return 27 + line(10.5, 1.4) + 5 + teamRow * 2;
    }
  }
}

/// Card de partida da chave em rodadas.
class BracketRoundsCard extends StatelessWidget {
  const BracketRoundsCard({
    super.key,
    required this.data,
    required this.metrics,
    required this.phaseLabel,
    required this.onTap,
    required this.now,
  });

  final BracketRoundsCardData data;
  final BracketRoundsMetrics metrics;
  final String phaseLabel;
  final VoidCallback onTap;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final decoration = _decoration(colors);
    final body = Padding(
      // A borda tracejada não ocupa layout como a cheia: compensa aqui.
      padding: _isDashed ? _padding + const EdgeInsets.all(1) : _padding,
      child: switch (data.kind) {
        BracketRoundsCardKind.dense => _DenseBody(data, metrics),
        BracketRoundsCardKind.standard ||
        BracketRoundsCardKind.roomy =>
          _StandardBody(data, metrics),
        BracketRoundsCardKind.hero => _HeroBody(data, metrics, now),
        BracketRoundsCardKind.finalMatch => _FinalBody(data, metrics),
        BracketRoundsCardKind.thirdPlace => _ThirdPlaceBody(data, metrics),
      },
    );

    return Semantics(
      container: true,
      button: true,
      label: _semanticLabel(),
      excludeSemantics: true,
      onTap: onTap,
      child: _Pressable(
        onTap: onTap,
        borderRadius: _borderRadius,
        decoration: decoration,
        shadow: data.kind == BracketRoundsCardKind.finalMatch
            ? BoxShadow(
                color: kMatchCardGold.withValues(alpha: 0.22),
                blurRadius: 60,
                offset: const Offset(0, 18),
              )
            : null,
        child: _isDashed
            ? CustomPaint(
                foregroundPainter: BracketDashedBorderPainter(
                  color: colors.brand,
                  radius: AppRadii.lg,
                ),
                child: body,
              )
            : body,
      ),
    );
  }

  bool get _isDashed =>
      data.isProjected && data.kind.index <= BracketRoundsCardKind.roomy.index;

  BorderRadius get _borderRadius => switch (data.kind) {
        BracketRoundsCardKind.hero =>
          const BorderRadius.all(Radius.circular(20)),
        BracketRoundsCardKind.finalMatch => AppRadii.xlAll,
        _ => AppRadii.lgAll,
      };

  EdgeInsets get _padding => switch (data.kind) {
        BracketRoundsCardKind.dense =>
          const EdgeInsets.symmetric(horizontal: 12),
        BracketRoundsCardKind.standard =>
          const EdgeInsets.fromLTRB(13, 9, 13, 9),
        BracketRoundsCardKind.roomy =>
          const EdgeInsets.fromLTRB(13, 10, 13, 10),
        BracketRoundsCardKind.hero => const EdgeInsets.all(16),
        BracketRoundsCardKind.finalMatch => const EdgeInsets.fromLTRB(
            16,
            18,
            16,
            16,
          ),
        BracketRoundsCardKind.thirdPlace => const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 12,
          ),
      };

  BoxDecoration _decoration(AppThemeColors colors) {
    switch (data.kind) {
      case BracketRoundsCardKind.hero:
        return BoxDecoration(color: colors.brand, borderRadius: _borderRadius);
      case BracketRoundsCardKind.finalMatch:
        return BoxDecoration(
          borderRadius: _borderRadius,
          gradient: const LinearGradient(
            begin: Alignment(-0.4, -1),
            end: Alignment(0.4, 1),
            colors: [Color(0xFFFFE9A8), kMatchCardGold],
            stops: [0, 0.58],
          ),
        );
      case BracketRoundsCardKind.thirdPlace:
        return BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: _borderRadius,
          border: Border.all(color: kMatchCardBronze, width: 1.5),
        );
      case BracketRoundsCardKind.dense ||
            BracketRoundsCardKind.standard ||
            BracketRoundsCardKind.roomy:
        final (Color color, double width) = data.isLive
            ? (colors.live, 1.5)
            : data.row.isMine
                ? (colors.brand, 1.5)
                : (colors.onSurface.withValues(alpha: 0.1), 1);
        return BoxDecoration(
          color: data.isLive
              ? colors.surfaceSheet
              : data.isDone || data.isCanceled
                  ? colors.surfaceCard
                  : colors.surfaceRaised,
          borderRadius: _borderRadius,
          border: _isDashed ? null : Border.all(color: color, width: width),
        );
    }
  }

  String _semanticLabel() {
    final row = data.row;
    final number = data.viewModel.match.matchNumber;
    String team(bool isA) {
      final side = data.side(isA);
      final score = data.mainScore(isA);
      return [
        side.name,
        if (side.mine) 'você',
        if (score.isNotEmpty) score,
        if (side.won) 'venceu',
      ].join(', ');
    }

    return [
      switch (data.kind) {
        BracketRoundsCardKind.finalMatch => matchRoundLabel(
            data.viewModel.match,
          ),
        BracketRoundsCardKind.thirdPlace => 'Terceiro lugar',
        _ => phaseLabel,
      },
      if (number > 0) 'jogo $number',
      if (data.kind == BracketRoundsCardKind.hero) 'seu jogo',
      row.stateLabel,
      if (data.court.isNotEmpty) data.court,
      '${team(true)}, contra ${team(false)}',
      if (data.isProjected) 'no seu caminho, se você vencer',
    ].join('. ');
  }
}

/// Resposta ao toque: o card afunda de leve, como nas listas do sistema.
class _Pressable extends StatefulWidget {
  const _Pressable({
    required this.onTap,
    required this.borderRadius,
    required this.decoration,
    required this.child,
    this.shadow,
  });

  final VoidCallback onTap;
  final BorderRadius borderRadius;
  final BoxDecoration decoration;

  /// Pintada fora do `Ink`, que recorta no limite do `Material`.
  final BoxShadow? shadow;
  final Widget child;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: _pressed && !still ? 0.975 : 1,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          boxShadow: [if (widget.shadow case final shadow?) shadow],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Ink(
            decoration: widget.decoration,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (value) => setState(() => _pressed = value),
              borderRadius: widget.borderRadius,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Quem joga daquele lado. Com foto, o par de avatares do app. Sem foto, só as
/// iniciais em tom neutro: numa página com 16 duplas, os gradientes de fallback
/// do [NexaDuoAvatars] pintariam tudo de laranja — a cor que aqui quer dizer
/// "você". Vaga em aberto ganha um contorno tracejado com o nº do jogo que a
/// decide, nunca um rosto inventado.
class _Avatars extends StatelessWidget {
  const _Avatars({
    required this.side,
    required this.size,
    this.feeder = 0,
    this.onColor = false,
  });

  final TournamentMatchRowSide side;
  final double size;
  final int feeder;

  /// Sobre laranja ou ouro cheio: preto e branco no lugar dos cinzas.
  final bool onColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final players = side.players.take(2).toList();
    if (!side.tbd && players.isNotEmpty) {
      final hasPhoto =
          players.any((p) => (p.avatarUrl ?? '').trim().isNotEmpty);
      if (hasPhoto) return NexaDuoAvatars(players: players, size: size);
      final step = size * 0.84;
      return SizedBox(
        width: size + step * (players.length - 1),
        height: size,
        child: Stack(
          children: [
            for (var i = 0; i < players.length; i++)
              Positioned(
                left: step * i,
                child: _initials(colors, players[i].initials),
              ),
          ],
        ),
      );
    }
    // Dupla definida cujos atletas ainda não carregaram: só o espaço dela.
    if (!side.tbd) {
      return Container(
        width: size * 1.84,
        height: size,
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: 0.12),
          borderRadius: AppRadii.pillAll,
        ),
      );
    }
    // Mesma largura de uma dupla: os nomes dos dois lados ficam na mesma linha.
    return CustomPaint(
      painter: BracketDashedBorderPainter(
        color: colors.onSurfaceMuted.withValues(alpha: 0.8),
        radius: size / 2,
        strokeWidth: 1.2,
      ),
      child: SizedBox(
        width: size * 1.84,
        height: size,
        child: Center(
          child: Text(
            feeder > 0 ? '$feeder' : '?',
            textScaler: TextScaler.noScaling,
            style: AppTypography.mono(
              fontSize: size * 0.46,
              color: colors.onSurfaceMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _initials(AppThemeColors colors, String initials) {
    final (Color background, Color foreground) = onColor
        ? side.mine
            ? (colors.black, colors.white)
            : (colors.white.withValues(alpha: 0.62), colors.black)
        : side.mine
            ? (colors.brand, colors.black)
            : (
                Color.alphaBlend(
                  colors.onSurface.withValues(alpha: 0.16),
                  colors.surfaceCard,
                ),
                colors.onSurface,
              );
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      // O círculo não cresce com o texto do sistema; o nome ao lado, sim.
      child: Text(
        initials,
        textScaler: TextScaler.noScaling,
        style: AppTypography.soraRegular(
          fontSize: size * 0.39,
          letterSpacing: -0.2,
          color: foreground,
        ),
      ),
    );
  }
}

TextStyle _metaStyle(Color color) => AppTypography.mono(
      fontSize: 10.5,
      height: 1.4,
      letterSpacing: 0.8,
      color: color,
    );

class _TeamName extends StatelessWidget {
  const _TeamName({required this.data, required this.isA});

  final BracketRoundsCardData data;
  final bool isA;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final side = data.side(isA);
    final Color color;
    final FontWeight weight;
    if (side.mine) {
      color = colors.brandText;
      weight = FontWeight.w700;
    } else if (side.tbd) {
      color = data.projected(isA) ? colors.brandText : colors.onSurfaceMuted;
      weight = FontWeight.w500;
    } else if (side.won) {
      color = colors.onSurface;
      weight = FontWeight.w700;
    } else if (side.lost || data.isCanceled) {
      color = colors.onSurfaceMuted;
      weight = FontWeight.w400;
    } else {
      color = colors.onSurface;
      weight = FontWeight.w600;
    }
    return Text(
      side.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: 14,
        height: 1.4,
        fontWeight: weight,
        color: color,
      ),
    );
  }
}

/// Placar de um lado: parciais discretas e o número que decide, forte.
class _SideScore extends StatelessWidget {
  const _SideScore({
    required this.data,
    required this.isA,
    required this.metrics,
  });

  final BracketRoundsCardData data;
  final bool isA;
  final BracketRoundsMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final side = data.side(isA);
    final score = data.mainScore(isA);
    final scale = metrics.scaler.scale(1);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Com as parciais ao lado, a largura vai para o nome da dupla: peso e
        // sets já dizem quem venceu.
        if (side.won && (metrics.isTight || data.partials(isA).length < 2)) ...[
          const SizedBox(width: 8),
          Icon(Icons.check_rounded, size: 17, color: colors.win),
        ],
        if (!metrics.isTight)
          for (final partial in data.partials(isA))
            SizedBox(
              width: 21 * scale,
              child: Text(
                '$partial',
                textAlign: TextAlign.right,
                maxLines: 1,
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: colors.onSurfaceMuted,
                ),
              ),
            ),
        if (score.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: 26 * scale),
            child: Text(
              score,
              textAlign: TextAlign.right,
              maxLines: 1,
              style: AppTypography.mono(
                fontSize: data.isLive ? 22 : 18,
                height: 1.1,
                fontWeight: FontWeight.w800,
                color: side.won
                    ? colors.win
                    : side.lost
                        ? colors.onSurfaceMuted
                        : colors.onSurface,
              ),
            ),
          ),
      ],
    );
  }
}

class _TeamLine extends StatelessWidget {
  const _TeamLine({
    required this.data,
    required this.isA,
    required this.metrics,
  });

  final BracketRoundsCardData data;
  final bool isA;
  final BracketRoundsMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final isRoomy = data.kind == BracketRoundsCardKind.roomy;
    final sub = data.sub(isA);
    return SizedBox(
      height: isRoomy ? metrics.roomyRow : metrics.teamRow,
      child: Row(
        children: [
          if (!metrics.isTight) ...[
            _Avatars(
              side: data.side(isA),
              size: 22,
              feeder: data.feeder(isA),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TeamName(data: data, isA: isA),
                if (isRoomy && sub != null)
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 11.5,
                      height: 1.4,
                      fontWeight: FontWeight.w400,
                      color: context.themeColors.onSurfaceMuted,
                    ),
                  ),
              ],
            ),
          ),
          _SideScore(data: data, isA: isA, metrics: metrics),
        ],
      ),
    );
  }
}

class _DenseBody extends StatelessWidget {
  const _DenseBody(this.data, this.metrics);

  final BracketRoundsCardData data;
  final BracketRoundsMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final number = data.row.number;
    return Row(
      children: [
        if (number.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Text(
              number,
              style: AppTypography.mono(
                fontSize: 11,
                color: context.themeColors.onSurfaceMuted,
              ),
            ),
          ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _TeamLine(data: data, isA: true, metrics: metrics),
              const SizedBox(height: 2),
              _TeamLine(data: data, isA: false, metrics: metrics),
            ],
          ),
        ),
      ],
    );
  }
}

class _StandardBody extends StatelessWidget {
  const _StandardBody(this.data, this.metrics);

  final BracketRoundsCardData data;
  final BracketRoundsMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final isRoomy = data.kind == BracketRoundsCardKind.roomy;
    final timeInHeader = data.hasTime && (isRoomy || metrics.isTight);
    final teams = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _TeamLine(data: data, isA: true, metrics: metrics),
        SizedBox(height: isRoomy ? 6 : 2),
        _TeamLine(data: data, isA: false, metrics: metrics),
      ],
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox(
          height: metrics.headerHeight(withTime: timeInHeader),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  matchMetaLabelForCard(data.viewModel.match).toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _metaStyle(colors.onSurfaceMuted),
                ),
              ),
              const SizedBox(width: 8),
              if (timeInHeader) ...[
                if (data.day.isNotEmpty) ...[
                  Text(data.day, style: _metaStyle(colors.onSurfaceMuted)),
                  const SizedBox(width: 6),
                ],
                Text(
                  data.time,
                  style: AppTypography.mono(
                    fontSize: 18,
                    height: 1.1,
                    letterSpacing: -0.5,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
              ] else if (data.isLive) ...[
                const TournamentMatchCardLiveDot(size: 8),
                const SizedBox(width: 7),
                Text('AO VIVO', style: _metaStyle(colors.onSurface)),
              ] else if (!data.hasTime)
                Text(
                  data.row.stateLabel.toUpperCase(),
                  style: _metaStyle(colors.onSurfaceMuted),
                ),
            ],
          ),
        ),
        if (data.hasTime && !timeInHeader)
          Row(
            children: [
              Expanded(child: teams),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (data.day.isNotEmpty)
                    Text(data.day, style: _metaStyle(colors.onSurfaceMuted)),
                  Text(
                    data.time,
                    style: AppTypography.mono(
                      fontSize: 22,
                      height: 1.2,
                      letterSpacing: -0.8,
                      fontWeight: FontWeight.w800,
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ),
            ],
          )
        else
          teams,
      ],
    );
  }
}

/// O próximo jogo do atleta: hora e quadra lidas de longe, no sol.
class _HeroBody extends StatelessWidget {
  const _HeroBody(this.data, this.metrics, this.now);

  final BracketRoundsCardData data;
  final BracketRoundsMetrics metrics;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final ink = context.themeColors.black;
    final header = AppTypography.mono(
      fontSize: 11,
      height: 1.4,
      letterSpacing: 0.6,
      fontWeight: FontWeight.w800,
      color: ink,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: metrics.line(11, 1.4),
          child: Row(
            children: [
              if (data.isLive) ...[
                TournamentMatchCardLiveDot(color: ink, size: 8),
                const SizedBox(width: 7),
              ],
              Expanded(
                child: data.isLive
                    ? Text(
                        [
                          'SEU JOGO, AO VIVO',
                          if (data.court.isNotEmpty) data.court.toUpperCase(),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: header,
                      )
                    : _HeroCountdown(
                        data: data,
                        now: now,
                        style: header,
                        isShort: metrics.isTight,
                      ),
              ),
              const SizedBox(width: 8),
              Text(data.row.number, style: header),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (!data.isLive) ...[
          SizedBox(
            height: metrics.heroTime,
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data.hasTime ? data.time : data.row.stateLabel,
                      maxLines: 1,
                      style: AppTypography.mono(
                        fontSize: data.hasTime ? 54 : 26,
                        height: 1.06,
                        letterSpacing: data.hasTime ? -3 : -1,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: metrics.columnWidth * 0.36,
                  ),
                  child: _shrinkWords(
                    data.court.isEmpty ? 'Quadra a definir' : data.court,
                    Text(
                      data.court.isEmpty ? 'Quadra a definir' : data.court,
                      textAlign: TextAlign.right,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: data.court.isEmpty ? 13 : 18,
                        height: 1.2,
                        letterSpacing: -0.3,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(height: 2, color: ink.withValues(alpha: 0.22)),
          const SizedBox(height: 12),
        ],
        _team(true, ink),
        if (!data.isLive) const SizedBox(height: 4),
        _team(false, ink),
      ],
    );
  }

  /// "Quadra 2" encolhe antes de quebrar no meio da palavra; nome comprido de
  /// quadra continua em duas linhas.
  Widget _shrinkWords(String court, Widget text) => court.length <= 10
      ? FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: text,
        )
      : text;

  Widget _team(bool isA, Color ink) {
    final side = data.side(isA);
    return SizedBox(
      height: data.isLive ? metrics.heroLiveRow : metrics.heroRow,
      child: Row(
        children: [
          if (!side.tbd && side.players.isNotEmpty) ...[
            _Avatars(side: side, size: 28, onColor: true),
            const SizedBox(width: 10),
          ],
          Expanded(
              child: Row(children: [
            Flexible(
              child: Text(
                side.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 16,
                  height: 1.4,
                  letterSpacing: -0.2,
                  fontWeight: side.tbd ? FontWeight.w600 : FontWeight.w800,
                  color: ink,
                ),
              ),
            ),
            if (side.mine) ...[const SizedBox(width: 8), const _InkTag('você')],
          ])),
          if (data.isLive) ...[
            const SizedBox(width: 8),
            Text(
              data.mainScore(isA),
              style: AppTypography.mono(
                fontSize: 30,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "SEU JOGO COMEÇA EM 25 MIN". Só conta na última hora; antes disso a hora
/// grande já responde.
class _HeroCountdown extends StatefulWidget {
  const _HeroCountdown({
    required this.data,
    required this.now,
    required this.style,
    required this.isShort,
  });

  final BracketRoundsCardData data;
  final DateTime Function() now;
  final TextStyle style;
  final bool isShort;

  @override
  State<_HeroCountdown> createState() => _HeroCountdownState();
}

class _HeroCountdownState extends State<_HeroCountdown> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _timer?.cancel();
    _timer = null;
    var label = 'SEU PRÓXIMO JOGO';
    final time =
        widget.data.hasTime ? widget.data.viewModel.match.scheduleTime : null;
    if (time != null) {
      final left = time.difference(widget.now());
      final minutes = (left.inSeconds / 60).ceil();
      if (minutes > 0 && minutes <= 60) {
        label = widget.isShort
            ? 'COMEÇA EM $minutes MIN'
            : 'SEU JOGO COMEÇA EM $minutes MIN';
      } else if (widget.data.day.isNotEmpty) {
        label = 'SEU PRÓXIMO JOGO · ${widget.data.day}';
      }
      if (left > Duration.zero && left < const Duration(days: 1)) {
        // Acorda na próxima virada de minuto.
        final rest = left.inMilliseconds % Duration.millisecondsPerMinute;
        _timer = Timer(Duration(milliseconds: rest + 50), () {
          if (mounted) setState(() {});
        });
      }
    }
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: widget.style,
    );
  }
}

/// Etiqueta preta sobre laranja ou ouro.
class _InkTag extends StatelessWidget {
  const _InkTag(this.label, {this.highlight = true});

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colors.black,
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 11,
          height: 1.4,
          color: highlight ? colors.brandHover : const Color(0xFFFFE9A8),
        ),
      ),
    );
  }
}

/// A final: ouro cheio, com a quadra vista de cima — um lado por dupla.
class _FinalBody extends StatelessWidget {
  const _FinalBody(this.data, this.metrics);

  final BracketRoundsCardData data;
  final BracketRoundsMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final ink = context.themeColors.black;
    final hasScore =
        (data.isDone || data.isLive) && data.mainScore(true).isNotEmpty;
    final headline = hasScore
        ? '${data.mainScore(true)}×${data.mainScore(false)}'
        : data.hasTime
            ? data.time
            : data.row.stateLabel;
    final isBig = hasScore || data.hasTime;
    final label = matchRoundLabel(data.viewModel.match);
    final eyebrow = [
      if (data.hasTime)
        data.day.isEmpty ? 'HOJE' : data.day
      else if (isBig)
        data.row.stateLabel.toUpperCase(),
      // O título da página já diz "Final"; só a Grand Final precisa se anunciar.
      if (label != 'Final') label.toUpperCase(),
      if (data.row.number.isNotEmpty) data.row.number,
    ].join(' · ');
    final partials = [
      for (var i = 0; i < data.partials(true).length; i++)
        '${data.partials(true)[i]}·${data.partials(false)[i]}',
    ].join('  ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: metrics.line(11, 1.4) +
              2 +
              metrics.finalTime +
              2 +
              metrics.line(18, 1.3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: metrics.line(11, 1.4),
                      child: Row(
                        children: [
                          if (data.isLive) ...[
                            TournamentMatchCardLiveDot(color: ink, size: 8),
                            const SizedBox(width: 7),
                          ],
                          Flexible(
                            child: Text(
                              eyebrow,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.mono(
                                fontSize: 11,
                                height: 1.4,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      height: metrics.finalTime,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          headline,
                          maxLines: 1,
                          style: AppTypography.mono(
                            fontSize: isBig ? 60 : 30,
                            height: 1.04,
                            letterSpacing: isBig ? -3.5 : -1,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (partials.isNotEmpty) partials,
                        data.court.isEmpty ? 'Quadra a definir' : data.court,
                      ].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: partials.isEmpty ? 18 : 14,
                        height: 1.3,
                        letterSpacing: -0.3,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.emoji_events_outlined, size: 60, color: ink),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: ink, width: 2),
              borderRadius: AppRadii.smAll,
            ),
            child: Row(
              children: [
                Expanded(child: _half(true, ink)),
                CustomPaint(
                  size: const Size(2, double.infinity),
                  painter: _NetPainter(ink),
                ),
                Expanded(child: _half(false, ink)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _half(bool isA, Color ink) {
    final side = data.side(isA);
    final sub = data.sub(isA);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: metrics.finalName,
            child: Text(
              side.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 15,
                height: 1.3,
                letterSpacing: -0.2,
                fontWeight: side.lost ? FontWeight.w600 : FontWeight.w800,
                color: side.lost ? ink.withValues(alpha: 0.72) : ink,
              ),
            ),
          ),
          if (data.hasSideDetails) ...[
            const SizedBox(height: 4),
            SizedBox(
              height: metrics.finalSub,
              child: !side.tbd && side.players.isNotEmpty
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: _Avatars(side: side, size: 28, onColor: true),
                    )
                  : Text(
                      sub ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 12,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: metrics.finalTag,
              child: Row(
                children: [
                  if (data.isDone && side.won)
                    // Neutro de propósito: a categoria pode ser feminina ou individual.
                    Flexible(
                      child: _InkTag('Venceu a final', highlight: side.mine),
                    )
                  else if (side.mine)
                    const Flexible(child: _InkTag('Você'))
                  else if (data.projected(isA))
                    const Flexible(child: _InkTag('Seu caminho')),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A rede no meio da quadra.
class _NetPainter extends CustomPainter {
  const _NetPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      dashPath(
        Path()
          ..moveTo(1, 0)
          ..lineTo(1, size.height),
        dash: 5,
        gap: 4,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_NetPainter oldDelegate) => oldDelegate.color != color;
}

class _ThirdPlaceBody extends StatelessWidget {
  const _ThirdPlaceBody(this.data, this.metrics);

  final BracketRoundsCardData data;
  final BracketRoundsMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // O bronze cru some no branco: no claro o texto usa o tom de texto.
    final bronzeText = colors.isDark ? kMatchCardBronze : colors.onSurface;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: kMatchCardBronze,
          ),
          child: Text(
            '3º',
            textScaler: TextScaler.noScaling,
            style: AppTypography.mono(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: colors.black,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: metrics.line(10.5, 1.4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        [
                          '3º LUGAR',
                          if (data.row.number.isNotEmpty) data.row.number,
                          if (data.court.isNotEmpty) data.court.toUpperCase(),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _metaStyle(bronzeText),
                      ),
                    ),
                    if (data.isLive) ...[
                      const SizedBox(width: 8),
                      const TournamentMatchCardLiveDot(size: 8),
                      const SizedBox(width: 6),
                      Text('AO VIVO', style: _metaStyle(colors.onSurface)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 5),
              for (final isA in const [true, false])
                SizedBox(
                  height: metrics.teamRow,
                  child: Row(
                    children: [
                      Expanded(child: _TeamName(data: data, isA: isA)),
                      _SideScore(data: data, isA: isA, metrics: metrics),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (data.hasTime) ...[
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (data.day.isNotEmpty)
                Text(data.day, style: _metaStyle(colors.onSurfaceMuted)),
              Text(
                data.time,
                style: AppTypography.mono(
                  fontSize: 20,
                  height: 1.2,
                  letterSpacing: -0.8,
                  fontWeight: FontWeight.w800,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
