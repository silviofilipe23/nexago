import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import 'team_profile_cover.dart';
import 'team_profile_cover_framing.dart';
import 'team_profile_metrics.dart';
import 'team_profile_palette.dart';
import 'team_profile_sheet_controller.dart';
import 'team_profile_stage_name.dart';

/// O que o palco mostra.
@immutable
class TeamProfileStageContent {
  const TeamProfileStageContent({
    required this.name,
    required this.sport,
    required this.tags,
    this.rank,
    this.art,
  });

  final String name;

  /// Vazio quando ninguém sabe o esporte da equipe.
  final String sport;
  final String tags;

  /// Posição no ranking de equipes; nulo fora dele.
  final int? rank;

  /// Asset da capa; nulo cai no fundo pintado.
  final String? art;
}

/// A capa como palco: foto, nome ATRÁS do atleta e o número do ranking.
///
/// Um valor só dirige tudo: conforme a folha sobe, a foto sobe devagar e
/// escurece, o nome encolhe até virar o título da barra e o `#N` voa para o
/// canto direito.
class TeamProfileStage extends StatefulWidget {
  const TeamProfileStage({
    super.key,
    required this.content,
    required this.metrics,
    required this.sheet,
    required this.isRefreshing,
  });

  final TeamProfileStageContent content;
  final TeamProfileMetrics metrics;
  final TeamProfileSheetController sheet;
  final bool isRefreshing;

  @override
  State<TeamProfileStage> createState() => _TeamProfileStageState();
}

class _TeamProfileStageState extends State<TeamProfileStage> {
  static const double _gutter = 20;
  static const double _barTextLeft = 76;

  static final TextStyle _rankStyle = AppTypography.mono(
    fontSize: 98,
    fontWeight: FontWeight.w800,
    letterSpacing: -7,
    height: 1,
  );

  /// `#N` na barra, sobre o tamanho cheio, e o teto de largura no palco:
  /// posição de quatro dígitos não pode cobrir o atleta.
  static const double _rankBarScale = 26 / 98;
  static const double _rankMaxWidth = 200;

  late TeamProfileStageName _name;
  late String _rankText;
  late double _rankWidth;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(TeamProfileStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content.name != widget.content.name ||
        oldWidget.content.rank != widget.content.rank ||
        oldWidget.metrics != widget.metrics) {
      _measure();
    }
  }

  /// O atleta passa na frente do nome quando ele é uma linha grande. Em duas
  /// linhas a letra é pequena e a silhueta cobriria sílabas inteiras.
  Widget? _foreground(String? art) {
    final cutouts = TeamCoverFraming.of(art).cutouts;
    return art == null || cutouts.isEmpty || _name.isTwoLines
        ? null
        : TeamProfileCoverCutout(asset: art, cutouts: cutouts);
  }

  void _measure() {
    _name = TeamProfileStageName.fit(
      widget.content.name,
      width: widget.metrics.width - 2 * _gutter,
      stageScale: widget.metrics.scale,
    );
    final rank = widget.content.rank;
    _rankText = rank == null ? '' : '#$rank';
    _rankWidth = rank == null ? 0 : stageTextWidth(_rankText, _rankStyle);
  }

  @override
  Widget build(BuildContext context) {
    final art = widget.content.art;
    // Prontos fora do quadro da animação: só as transformações mudam.
    final photo = art == null ? null : TeamProfileCoverImage(asset: art);
    final front = _foreground(art);
    return ClipRect(
      child: ColoredBox(
        color: TeamProfileStageColors.ground,
        // A escala de fonte do sistema não vale na arte: o nome já enche a
        // largura e o número já é o maior texto da tela.
        child: MediaQuery.withNoTextScaling(
          child: AnimatedBuilder(
            animation: widget.sheet.scroll,
            builder: (context, _) =>
                _frame(MediaQuery.disableAnimationsOf(context), photo, front),
          ),
        ),
      ),
    );
  }

  Widget _frame(bool reduceMotion, Widget? photo, Widget? front) {
    final metrics = widget.metrics;
    final content = widget.content;
    final scale = metrics.scale;
    final barTop = metrics.barTop;

    // Sem movimento, o palco troca de um estado para o outro no meio do curso.
    final raw = widget.sheet.progress;
    final q = reduceMotion ? (raw < 0.5 ? 0.0 : 1.0) : raw;
    final pull = reduceMotion ? 0.0 : widget.sheet.pull;
    final sink = pull * 0.2;

    final caption = 1 - _span(q, 0, 0.2);
    final barIn = _span(q, 0.88, 1);
    final barRankWidth = content.rank == null
        ? 0.0
        : _rankWidth * _rankBarScale + 12;
    final barTextWidth = math.max(
      0.0,
      metrics.width - _barTextLeft - _gutter - barRankWidth,
    );

    // A foto acompanha a largura; o ponto de ancoragem segue o nome.
    final framing = TeamCoverFraming.of(content.art);
    final photoWidth = 768.0 * math.max(metrics.width / 390, scale);
    final photoHeight = photoWidth / TeamCoverFraming.aspectRatio;
    final photoLeft = -framing.anchor.dx * photoWidth;
    final photoTop =
        barTop + _nameCenter * scale - framing.anchor.dy * photoHeight;
    final photoScale =
        (1 + pull / 620) * (reduceMotion ? 1.0 : _mix(1, 1.08, q));
    Widget placed(Widget child) => Positioned(
      left: 0,
      top: 0,
      width: photoWidth,
      height: photoHeight,
      child: Transform(
        transform: _place(
          photoLeft * photoScale,
          photoTop - (reduceMotion ? 0 : 118 * q) + pull * 0.15,
          photoScale,
        ),
        child: child,
      ),
    );

    // Nome: do cartaz à linha de 17 da barra.
    final shrink = 1 - math.pow(1 - q, 1.6).toDouble();
    final nameScale = _mix(
      _name.scale,
      TeamProfileStageName.barFontSize / TeamProfileStageName.fontSize,
      shrink,
    );
    final nameHeight = TeamProfileStageName.fontSize * _name.lines * nameScale;
    final nameLeft = _mix(
      _gutter - 3 * _name.scale,
      _barTextLeft,
      _span(shrink, 0, 0.5),
    );
    final nameMiddle = _mix(
      barTop + _nameCenter * scale,
      barTop + 13,
      _smooth(shrink),
    );

    // O número sai um pouco depois do nome.
    final fly = _smooth(_span(q, 0.12, 1));
    final rankRest = math.min(scale, _rankMaxWidth * scale / _rankWidth);
    final rankScale = _mix(rankRest, _rankBarScale, fly);
    final rankLeft = _mix(
      15,
      metrics.width - _gutter - _rankWidth * _rankBarScale,
      fly,
    );
    final rankTop = _mix(
      barTop + 135 * scale,
      barTop + 22 - 49 * _rankBarScale,
      fly,
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (photo == null)
          const Positioned.fill(child: TeamProfilePaintedCover())
        else
          placed(photo),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: barTop + 116,
          child: _TopShade(solidUntil: math.max(13, photoTop + 2)),
        ),
        Positioned.fill(
          child: ColoredBox(
            color: TeamProfileStageColors.ground.withValues(alpha: 0.6 * q),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          child: Transform(
            transform: _place(
              nameLeft,
              nameMiddle - nameHeight / 2 + sink,
              nameScale,
            ),
            child: Opacity(
              opacity: _name.isTwoLines ? 1 - _span(q, 0.1, 0.5) : 1,
              child: Semantics(
                header: true,
                label: content.name,
                excludeSemantics: true,
                child: Text(
                  _name.text,
                  softWrap: false,
                  style: TeamProfileStageName.style,
                ),
              ),
            ),
          ),
        ),
        if (front != null && q < 0.22)
          placed(Opacity(opacity: 1 - _span(q, 0.02, 0.22), child: front)),
        if (_name.isTwoLines && q > 0.5)
          Positioned(
            left: _barTextLeft,
            top: barTop + 3,
            width: barTextWidth,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: _span(q, 0.5, 0.9),
                child: Text(
                  content.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TeamProfileStageName.barStyle,
                ),
              ),
            ),
          ),
        Positioned(
          left: _gutter,
          top: barTop + 124 * scale - 60 * q + sink,
          child: Opacity(
            opacity: caption,
            child: _RankCaption(rank: content.rank, scale: scale),
          ),
        ),
        if (content.rank case final rank?)
          Positioned(
            left: 0,
            top: 0,
            child: Transform(
              transform: _place(rankLeft, rankTop + sink, rankScale),
              child: ExcludeSemantics(
                child: Text(
                  _rankText,
                  softWrap: false,
                  style: _rankStyle.copyWith(
                    color: TeamProfileStageColors.rank(rank),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: _barTextLeft,
          top: barTop + 3,
          width: barTextWidth,
          child: Opacity(
            opacity: caption,
            child: Text(
              content.sport,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                height: 20 / 15,
                color: TeamProfileStageColors.ink,
              ),
            ),
          ),
        ),
        Positioned(
          left: _barTextLeft,
          top: barTop + 23,
          width: barTextWidth,
          child: Opacity(
            opacity: caption + barIn,
            child: Text(
              content.tags,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 17 / 12.5,
                color: TeamProfileStageColors.softInk,
              ),
            ),
          ),
        ),
        Positioned(
          right: _gutter,
          top: barTop + 8,
          child: _RefreshRing(
            isRefreshing: widget.isRefreshing,
            pull: widget.sheet.pull,
            opacity: 1 - q,
          ),
        ),
      ],
    );
  }

  /// Meio do nome abaixo do alto da barra, no desenho.
  static const double _nameCenter = 86;

  static double _mix(double from, double to, double t) =>
      from + (to - from) * t;

  static double _span(double value, double from, double to) =>
      ((value - from) / (to - from)).clamp(0.0, 1.0).toDouble();

  static double _smooth(double t) => t * t * (3 - 2 * t);

  static Matrix4 _place(double x, double y, double scale) =>
      Matrix4.translationValues(x, y, 0)..scaleByDouble(scale, scale, 1, 1);
}

/// O alto escuro que segura o Voltar, o esporte e a hora do aparelho.
class _TopShade extends StatelessWidget {
  const _TopShade({required this.solidUntil});

  /// Até onde é preto cheio: a foto pode começar abaixo do alto da tela, e a
  /// emenda não pode aparecer.
  final double solidUntil;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) {
      final start = (solidUntil / constraints.maxHeight).clamp(0.0, 0.5);
      const ground = TeamProfileStageColors.ground;
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [start.toDouble(), math.max(0.55, start + 0.05), 1],
            colors: [
              ground,
              ground.withValues(alpha: 0.55),
              ground.withValues(alpha: 0),
            ],
          ),
        ),
      );
    },
  );
}

/// "Ranking de equipes" sobre o número; sem posição, a frase ocupa o lugar
/// dele, num tamanho de texto.
class _RankCaption extends StatelessWidget {
  const _RankCaption({required this.rank, required this.scale});

  final int? rank;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final rank = this.rank;
    return Semantics(
      label: rank == null
          ? 'Ranking de equipes: ainda sem posição'
          : 'Ranking de equipes: $rankº lugar',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ranking de equipes',
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 18 / 13,
              color: TeamProfileStageColors.ink,
            ),
          ),
          if (rank == null)
            Padding(
              padding: EdgeInsets.only(top: 4 * scale),
              child: Text(
                'Ainda sem\nposição',
                style: AppTypography.soraRegular(
                  fontSize: 26 * scale,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                  height: 1.1,
                  color: TeamProfileStageColors.ink,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Aparece conforme a folha é puxada e gira enquanto atualiza.
class _RefreshRing extends StatelessWidget {
  const _RefreshRing({
    required this.isRefreshing,
    required this.pull,
    required this.opacity,
  });

  static const double _size = 28;

  final bool isRefreshing;
  final double pull;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final reach = (pull / 50).clamp(0.0, 1.0).toDouble();
    final shown = (isRefreshing ? 1 : reach) * opacity;
    if (shown <= 0) return const SizedBox.square(dimension: _size);
    return Opacity(
      opacity: shown,
      child: SizedBox.square(
        dimension: _size,
        child: Transform.rotate(
          angle: pull * 5 * math.pi / 180,
          child: CircularProgressIndicator(
            value: isRefreshing ? null : 0.7 * reach,
            strokeWidth: 3,
            strokeCap: StrokeCap.round,
            color: TeamProfileStageColors.ink,
            semanticsLabel: 'Atualizando',
          ),
        ),
      ),
    );
  }
}
