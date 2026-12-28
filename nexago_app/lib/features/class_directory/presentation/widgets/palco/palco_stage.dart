import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/system_ui_overlay_style.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../athlete/presentation/jogar/widgets/jogar_glass.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../domain/class_provider_palco.dart';
import '../imersiva/class_look.dart';
import '../imersiva/class_stage_photo.dart' show classStageArt;
import 'palco_metrics.dart';
import 'palco_sheet_controller.dart';
import 'palco_stage_painters.dart';

/// O palco: a capa do local de borda a borda, com o nome por cima. Conforme a
/// folha sobe, a foto se recolhe na cápsula do topo e o nome vai para dentro
/// dela. Tudo sai do progresso da folha; nada anda por tempo.
class PalcoStage extends StatelessWidget {
  const PalcoStage({
    super.key,
    required this.controller,
    required this.metrics,
    required this.name,
    required this.kindLabel,
    required this.sports,
    required this.meta,
    required this.coverUrl,
    required this.summary,
    required this.tone,
  });

  final PalcoSheetController controller;
  final PalcoMetrics metrics;
  final String name;

  /// "Arena": a etiqueta da origem, na cor dela.
  final String kindLabel;
  final List<String> sports;

  /// Distância e cidade.
  final List<String> meta;

  /// Sem capa, ou com ela fora do ar, entra a arte padrão.
  final String? coverUrl;
  final PalcoSummary summary;
  final ClassOriginTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final photo = RepaintBoundary(
      child: _StagePhoto(coverUrl: coverUrl, height: metrics.photoHeight),
    );
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: metrics.scaler),
      child: AnimatedBuilder(
        animation: controller.progressChanges,
        child: photo,
        builder: (context, photo) {
          final t = controller.progress;
          final shut = t.clamp(0.0, 1.0);
          // No claro a barra de status fica escura quando a foto sai de lá.
          final onLight = !colors.isDark && shut > 0.5;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: systemUiOverlayForBrightness(
              onLight ? Brightness.light : Brightness.dark,
            ),
            child: ColoredBox(
              color: Color.lerp(
                JogarLook.ground,
                colors.isDark ? colors.canvas : colors.surfaceSheet,
                shut,
              )!,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _photoBox(t, shut, photo!),
                  if (shut > 0) _glow(shut),
                  ..._texts(t, shut),
                  if (shut > 0) _badge(shut),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// A foto não muda de tamanho enquanto a moldura fecha: desliza por dentro
  /// dela, e desfoca, até sobrar a faixa da cápsula.
  Widget _photoBox(double t, double shut, Widget photo) {
    final rect = metrics.photoAt(t);
    final height = metrics.photoHeight;
    final focus = coverUrl == null ? 0.31 : 0.57;
    return Positioned.fromRect(
      rect: rect,
      child: ClipRRect(
        borderRadius:
            BorderRadius.circular(PalcoMetrics.capsuleHeight / 2 * shut),
        child: Stack(
          fit: StackFit.expand,
          children: [
            OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: metrics.size.width,
              maxWidth: metrics.size.width,
              minHeight: height,
              maxHeight: height,
              child: Transform.translate(
                offset: Offset(0, -focus * height * shut),
                child: Transform.scale(
                  scale: t < 0 ? rect.height / height : 1,
                  alignment: Alignment.topCenter,
                  child: ImageFiltered(
                    enabled: shut > 0.02,
                    imageFilter: ImageFilter.blur(
                      sigmaX: 9 * shut,
                      sigmaY: 9 * shut,
                      tileMode: TileMode.clamp,
                    ),
                    child: photo,
                  ),
                ),
              ),
            ),
            CustomPaint(
              painter: PalcoVeil(strength: 1 - shut, metrics: metrics),
              foregroundPainter: PalcoCapsuleGloss(strength: shut),
            ),
          ],
        ),
      ),
    );
  }

  /// Luz da origem atrás da cápsula.
  Widget _glow(double shut) => Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: metrics.fullTop + 81,
        child: IgnorePointer(
          child: CustomPaint(
            painter: PalcoGlow(
              center: Offset(
                metrics.size.width - metrics.margins.right - 90,
                metrics.backTop + 21,
              ),
              radii: const Size(300, 130),
              color: tone.base.withValues(alpha: 0.22 * shut),
            ),
          ),
        ),
      );

  List<Widget> _texts(double t, double shut) {
    final m = metrics;
    final title = m.title;
    final left = m.margins.left + ClassLook.textInset;
    final right = m.margins.right + ClassLook.textInset;
    final gone = (1 - 3 * shut).clamp(0.0, 1.0);
    final shrink = 1 - PalcoTitle.capsuleSize / title.size;
    return [
      Positioned(
        left: left,
        right: right,
        top: m.titleTop,
        child: IgnorePointer(
          child: Transform.translate(
            offset: Offset(
              (PalcoTitle.capsuleLeft - ClassLook.textInset) *
                  (2.6 * shut).clamp(0, 1),
              -m.titleTravel * t,
            ),
            child: Transform.scale(
              scale: 1 - shrink * shut,
              alignment: Alignment.centerLeft,
              child: Opacity(
                opacity: title.joinsCapsule ? 1 : gone,
                child: Semantics(
                  header: true,
                  namesRoute: true,
                  child: Text(
                    name,
                    maxLines: title.lines,
                    softWrap: title.lines > 1,
                    overflow: title.lines > 1
                        ? TextOverflow.ellipsis
                        : TextOverflow.visible,
                    style: PalcoTitle.style(title.size),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      if (gone > 0) ...[
        if (sports.isNotEmpty)
          _line(
            top: m.sportsTop,
            t: t,
            opacity: gone,
            span: TextSpan(
              text: sports.join(' · '),
              style: SumulaType.sora(
                PalcoMetrics.sportsSize,
                line: 18,
                weight: FontWeight.w600,
                spacing: -0.1,
                color: AppColors.onSurface,
              ),
            ),
          ),
        _line(
          top: m.metaTop,
          t: t,
          opacity: gone,
          span: TextSpan(
            style: SumulaType.mono(
              PalcoMetrics.metaSize,
              line: 16,
              spacing: 0.7,
              color: ClassLook.onPhotoSoft,
            ),
            children: [
              TextSpan(
                text: kindLabel.toUpperCase(),
                style: TextStyle(color: tone.mark.first),
              ),
              for (final part in meta)
                TextSpan(text: ' · ${part.toUpperCase()}'),
            ],
          ),
        ),
      ],
      if (!title.joinsCapsule && shut > 2 / 3) _capsuleName(shut),
    ];
  }

  /// Linhas sob o nome: descem com a folha puxada e somem assim que ela sobe.
  Widget _line({
    required double top,
    required double t,
    required double opacity,
    required InlineSpan span,
  }) =>
      Positioned(
        left: metrics.margins.left + ClassLook.textInset + 1,
        right: metrics.margins.right + ClassLook.textInset,
        top: top - (t < 0 ? metrics.titleTravel * t : 0),
        child: IgnorePointer(
          child: Opacity(
            opacity: opacity,
            child: Text.rich(
              span,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      );

  /// O nome comprido, com reticências, quando o título não cabe na cápsula.
  Widget _capsuleName(double shut) => Positioned(
        left: metrics.margins.left + PalcoTitle.capsuleLeft,
        right: metrics.margins.right +
            PalcoTitle.capsuleRight +
            metrics.badgeWidth +
            PalcoTitle.badgeGap,
        top: metrics.backTop,
        height: PalcoMetrics.backSize,
        child: IgnorePointer(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Opacity(
              opacity: (3 * shut - 2).clamp(0, 1),
              child: Semantics(
                header: true,
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PalcoTitle.style(PalcoTitle.capsuleSize),
                ),
              ),
            ),
          ),
        ),
      );

  /// "● 9 vagas", à direita na cápsula.
  Widget _badge(double shut) {
    final color = summary.hasOpening ? AppColors.win : AppColors.pending;
    return Positioned(
      right: metrics.margins.right + PalcoTitle.capsuleRight,
      top: metrics.backTop,
      height: PalcoMetrics.backSize,
      child: IgnorePointer(
        // O cabeçalho da folha já diz isto.
        child: ExcludeSemantics(
          child: Opacity(
            key: const Key('class-provider-capsule-badge'),
            opacity: (3 * shut - 2).clamp(0, 1),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                  child: const SizedBox.square(dimension: 7),
                ),
                const SizedBox(width: 7),
                Text(
                  summary.short,
                  maxLines: 1,
                  style: PalcoTitle.badgeStyle.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A capa (ou a arte padrão) no tamanho do palco aberto.
class _StagePhoto extends StatelessWidget {
  const _StagePhoto({required this.coverUrl, required this.height});

  final String? coverUrl;
  final double height;

  @override
  Widget build(BuildContext context) {
    final url = coverUrl;
    if (url == null) return const _StageArt();
    final still = MediaQuery.disableAnimationsOf(context);
    return CachedNetworkImage(
      imageUrl: url,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      // O nome ocupa a esquerda: o corte dá preferência ao que está à direita.
      alignment: const Alignment(0.4, 0),
      fadeInDuration: still ? Duration.zero : AppMotion.slow,
      fadeOutDuration: Duration.zero,
      placeholder: (_, _) => const ColoredBox(color: JogarLook.ground),
      errorWidget: (_, _, _) => const _StageArt(),
    );
  }
}

/// A arte padrão, escurecida: é clara demais para o nome por cima.
class _StageArt extends StatelessWidget {
  const _StageArt();

  @override
  Widget build(BuildContext context) => Image.asset(
        classStageArt,
        fit: BoxFit.cover,
        // A jogadora inteira à direita, a rede à esquerda.
        alignment: const Alignment(-0.575, -1),
        width: double.infinity,
        height: double.infinity,
        color: const Color(0xFF9E9E9E),
        colorBlendMode: BlendMode.multiply,
        excludeFromSemantics: true,
      );
}

/// Voltar de vidro. Fica por cima da folha: dentro da rolagem ele ignoraria o
/// toque enquanto ela desliza. O alvo tem 48; o disco, 44.
class PalcoBackButton extends StatelessWidget {
  const PalcoBackButton({super.key, required this.onTap});

  final VoidCallback onTap;

  static const double target = 48;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: target,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const JogarGlass(
              radius: AppRadii.pill,
              child: SizedBox.square(dimension: PalcoMetrics.backSize),
            ),
            IconButton(
              key: const Key('class-provider-back'),
              tooltip: 'Voltar',
              onPressed: onTap,
              style: IconButton.styleFrom(
                foregroundColor: JogarLook.onPhoto,
                fixedSize: const Size.square(target),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 23),
            ),
          ],
        ),
      );
}
