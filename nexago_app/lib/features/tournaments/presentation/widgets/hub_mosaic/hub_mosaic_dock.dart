import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_extras.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_dock_button.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

/// O que o botão da direita da doca faz agora.
enum HubMosaicDockJump {
  /// "Mais N": desce até os extras.
  more,

  /// "Topo": volta ao começo.
  top,

  /// A tela inteira já cabe: não há para onde pular.
  none,
}

/// Busca e "Mais N" flutuando acima da barra de abas, sobre um fundo opaco:
/// as peças somem ao chegar na doca em vez de vazar por baixo dela.
class HubMosaicDock extends StatelessWidget {
  const HubMosaicDock({
    super.key,
    required this.barClearance,
    required this.sideInset,
    required this.extras,
    required this.jump,
    required this.onSearch,
    required this.onMore,
    required this.onTop,
  });

  /// Quanto a barra de abas ocupa a partir da base da tela.
  final double barClearance;

  /// Folga lateral extra em tela larga.
  final double sideInset;
  final List<HubMosaicExtra> extras;
  final HubMosaicDockJump jump;
  final VoidCallback onSearch;
  final VoidCallback onMore;
  final VoidCallback onTop;

  /// Trecho em que a peça se apaga, metade acima e metade dentro da doca.
  static const double fadeHeight = 12;

  /// Da base da tela ao topo da doca.
  static double topFromBottom(double barClearance) =>
      barClearance +
      HubMosaicMetrics.dockBottomGap +
      HubMosaicMetrics.dockHeight;

  /// Folga no fim da lista para a última peça parar inteira acima da doca.
  static double scrollPadding(double barClearance) =>
      topFromBottom(barClearance) + fadeHeight / 2 + HubMosaicMetrics.gap;

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    final solidHeight = topFromBottom(barClearance) - fadeHeight / 2;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IgnorePointer(
          child: SizedBox(
            height: fadeHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [canvas.withValues(alpha: 0), canvas],
                ),
              ),
            ),
          ),
        ),
        // Opaco também ao toque: uma peça escondida aqui não pode abrir.
        ColoredBox(
          color: canvas,
          child: SizedBox(
            height: solidHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: HubMosaicMetrics.screenH + sideInset,
                  right: HubMosaicMetrics.screenH + sideInset,
                  bottom: barClearance + HubMosaicMetrics.dockBottomGap,
                  height: HubMosaicMetrics.dockHeight,
                  child: _buttons(context),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buttons(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _SearchButton(onTap: onSearch)),
        if (jump != HubMosaicDockJump.none) ...[
          const SizedBox(width: HubMosaicMetrics.dockGap),
          _JumpButton(
            jump: jump,
            extras: extras,
            onTap: jump == HubMosaicDockJump.top ? onTop : onMore,
          ),
        ],
      ],
    );
  }
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onTap});

  final VoidCallback onTap;

  static const String _question = 'O que você procura?';

  /// Entra no lugar da pergunta quando ela não cabe inteira (letra grande).
  static const String _short = 'Buscar';

  @override
  Widget build(BuildContext context) {
    final ink = HubMosaicPalette.of(context).ink.withValues(alpha: 0.86);
    final style = AppTypography.soraRegular(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.3,
      color: ink,
    );
    return HubMosaicDockButton(
      key: const Key('hub-mosaic-search'),
      semanticsLabel: 'Buscar no Hub',
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 22, color: ink),
          const SizedBox(width: 9),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Text(
                _questionFits(context, style, constraints.maxWidth)
                    ? _question
                    : _short,
                maxLines: 1,
                softWrap: false,
                style: style,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static bool _questionFits(
    BuildContext context,
    TextStyle style,
    double maxWidth,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: _question,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width <= maxWidth;
  }
}

class _JumpButton extends StatelessWidget {
  const _JumpButton({
    required this.jump,
    required this.extras,
    required this.onTap,
  });

  final HubMosaicDockJump jump;
  final List<HubMosaicExtra> extras;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final toTop = jump == HubMosaicDockJump.top;
    return HubMosaicDockButton(
      key: const Key('hub-mosaic-jump'),
      semanticsLabel:
          toTop ? 'Voltar ao topo' : hubMosaicMoreSemanticsLabel(extras),
      onTap: onTap,
      padding: const EdgeInsets.only(left: 16, right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            toTop ? 'Topo' : 'Mais ${extras.length}',
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
              color: palette.ink,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            toTop
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: palette.ink,
          ),
        ],
      ),
    );
  }
}

/// "Ver mais 3: Ranking Escada, Sorteio nexaGO e Organizadores".
String hubMosaicMoreSemanticsLabel(List<HubMosaicExtra> extras) {
  final names = extras.map(_extraName).toList(growable: false);
  if (names.isEmpty) return 'Ver mais';
  if (names.length == 1) return 'Ver mais: ${names.single}';
  final head = names.take(names.length - 1).join(', ');
  return 'Ver mais ${names.length}: $head e ${names.last}';
}

String _extraName(HubMosaicExtra extra) => switch (extra) {
      HubMosaicExtra.ladder => 'Ranking Escada',
      HubMosaicExtra.benefitsClub => 'Clube de Vantagens Nexa',
      HubMosaicExtra.raffle => 'Sorteio nexaGO',
      HubMosaicExtra.organizers => 'Organizadores',
    };
