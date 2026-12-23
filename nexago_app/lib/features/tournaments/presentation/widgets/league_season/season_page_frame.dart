import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_fit.dart';
import 'season_style.dart';

/// O cartão de uma página: o corpo ocupa a altura toda e rola por dentro
/// quando não cabe; [footer] (os botões) fica sempre à vista no pé.
class SeasonPageFrame extends StatelessWidget {
  const SeasonPageFrame({
    super.key,
    required this.fit,
    required this.children,
    this.tail,
    this.footer,
    this.footerGap = 16,
  });

  final SeasonFit fit;

  /// Coluna do corpo, de borda a borda. Aceita [Spacer] e [Expanded]. Nenhum
  /// filho pode usar LayoutBuilder fora de um Positioned: a altura do corpo é
  /// medida antes de desenhar.
  final List<Widget> children;

  /// Bloco que fecha o corpo, depois de [children], com a chave que vai no
  /// [Text] dele. Quando o texto não cabe inteiro, a seta corta entre duas
  /// linhas, nunca no meio de uma.
  final Widget Function(Key textKey)? tail;
  final Widget? footer;

  /// Do corpo ao [footer].
  final double footerGap;

  @override
  Widget build(BuildContext context) {
    final footer = this.footer;
    return Material(
      color: context.themeColors.surfaceRaised,
      borderRadius: AppRadii.xlAll,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _ScrollingBody(
              gap: footer == null ? fit.padding : footerGap,
              tail: tail,
              children: children,
            ),
          ),
          if (footer != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                SeasonStyle.cardPadding,
                0,
                SeasonStyle.cardPadding,
                fit.padding,
              ),
              // Sem a fronteira o botão se funde aos textos vizinhos no leitor
              // de tela.
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                child: footer,
              ),
            ),
        ],
      ),
    );
  }
}

/// O corpo que rola, com o [SeasonScrollCue] no pé enquanto houver mais.
class _ScrollingBody extends StatefulWidget {
  const _ScrollingBody({
    required this.gap,
    required this.tail,
    required this.children,
  });

  final double gap;
  final Widget Function(Key textKey)? tail;
  final List<Widget> children;

  @override
  State<_ScrollingBody> createState() => _ScrollingBodyState();
}

class _ScrollingBodyState extends State<_ScrollingBody> {
  final _tailKey = GlobalKey();
  bool _hasMore = false;

  /// Quanto a seta sobe para não cortar uma linha do fecho ao meio.
  double _cueLift = 0;
  bool _isAtTop = true;

  /// O [gap] no fim do corpo é só respiro: não conta como conteúdo escondido.
  bool _onMetrics(ScrollMetrics metrics) {
    final hasMore = metrics.extentAfter > widget.gap / 2;
    // Só com a página parada no alto: rolando, a seta não pode dançar.
    final isAtTop = metrics.pixels == 0;
    final lift = isAtTop ? _liftFor(metrics) : _cueLift;
    if (hasMore != _hasMore || lift != _cueLift || isAtTop != _isAtTop) {
      setState(() {
        _hasMore = hasMore;
        _cueLift = lift;
        _isAtTop = isAtTop;
      });
    }
    return false;
  }

  double _liftFor(ScrollMetrics metrics) {
    final text = _tailKey.currentContext?.findRenderObject();
    if (text is! RenderParagraph || !text.hasSize) return 0;
    final hidden = metrics.extentAfter - widget.gap + SeasonScrollCue.height;
    final shown = text.size.height - hidden;
    if (shown <= 0 || hidden <= 0) return 0;
    final lines = text.getBoxesForSelection(
      TextSelection(
        baseOffset: 0,
        extentOffset: text.text.toPlainText().length,
      ),
      boxHeightStyle: BoxHeightStyle.max,
    );
    var lastWhole = 0.0;
    for (final line in lines) {
      if (line.bottom <= shown) lastWhole = math.max(lastWhole, line.bottom);
    }
    return shown - lastWhole;
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (notice) => _onMetrics(notice.metrics),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (notice) => _onMetrics(notice.metrics),
            child: _body(),
          ),
        ),
      ),
      if (_hasMore)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SeasonScrollCue(
            lift: _cueLift,
            hasFade: !(_isAtTop && _cueLift > 0),
          ),
        ),
    ],
  );

  Widget _body() => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      primary: false,
      physics: const ClampingScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: IntrinsicHeight(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...widget.children,
              ?widget.tail?.call(_tailKey),
              SizedBox(height: widget.gap),
            ],
          ),
        ),
      ),
    ),
  );
}

/// "Tem mais embaixo": o corpo acaba antes do botão e uma seta aponta para
/// baixo. O leitor de tela já rola sozinho até o resto.
class SeasonScrollCue extends StatelessWidget {
  const SeasonScrollCue({super.key, this.lift = 0, this.hasFade = true});

  static const double height = _fade + _strip;

  static const double _fade = 10;
  static const double _strip = 22;

  /// Faixa a mais, lisa, acima da seta.
  final double lift;

  /// Sem o esmaecido quando a seta já assenta entre duas linhas: ele deixaria
  /// ver o alto da linha escondida.
  final bool hasFade;

  @override
  Widget build(BuildContext context) {
    final color = context.themeColors.surfaceRaised;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _fade,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      hasFade ? color.withValues(alpha: 0) : color,
                      color,
                    ],
                  ),
                ),
              ),
            ),
            ColoredBox(
              color: color,
              child: SizedBox(
                height: _strip + lift,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: _strip,
                  color: posterSecondary(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Respiro lateral do corpo, com o espaço de cima.
class SeasonInset extends StatelessWidget {
  const SeasonInset({super.key, required this.child, this.top = 0});

  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      SeasonStyle.cardPadding,
      top,
      SeasonStyle.cardPadding,
      0,
    ),
    child: child,
  );
}

/// Fio que separa os blocos do cartão.
class SeasonRule extends StatelessWidget {
  const SeasonRule({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 1,
    child: ColoredBox(
      color: context.themeColors.onSurface.withValues(alpha: 0.10),
    ),
  );
}
