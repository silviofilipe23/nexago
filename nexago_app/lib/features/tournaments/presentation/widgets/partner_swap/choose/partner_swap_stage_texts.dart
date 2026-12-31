import 'package:flutter/material.dart';

import '../../registration_spot/spot_atoms.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_text.dart';
import '../partner_swap_look.dart';
import '../partner_swap_pieces.dart';
import 'partner_swap_plan.dart';

/// Quanto um texto de dentro do desenho acompanha a fonte do aparelho: as
/// peças em volta não crescem com ela.
const double _sceneTextScale = 1.15;

class _SceneText extends StatelessWidget {
  const _SceneText({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: _sceneTextScale,
    child: child,
  );
}

/// O título grande, à esquerda de quem sai.
class PartnerSwapStageTitle extends StatelessWidget {
  const PartnerSwapStageTitle({
    super.key,
    required this.lines,
    this.isWide = false,
  });

  final List<String> lines;

  /// Sem ninguém encostado no lugar sobra mais largura.
  final bool isWide;

  @override
  Widget build(BuildContext context) => Positioned(
    left: SpotLook.textInset,
    top: 14,
    width: isWide ? 350 : 246,
    child: _SceneText(child: PartnerSwapTitle(lines: lines)),
  );
}

/// O título ao lado do palco recolhido.
class PartnerSwapSmallTitle extends StatelessWidget {
  const PartnerSwapSmallTitle({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 240,
    top: 24,
    width: 138,
    height: 104,
    child: _SceneText(
      child: Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          header: true,
          child: Text(
            text,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: SpotText.sora(
              17,
              color: SpotPalette.of(context).text,
              spacing: -0.6,
              line: 23,
            ),
          ),
        ),
      ),
    ),
  );
}

/// O nome embaixo de uma peça. O leitor de tela já o ouviu na peça.
class PartnerSwapStageCaption extends StatelessWidget {
  const PartnerSwapStageCaption({
    super.key,
    required this.center,
    required this.top,
    required this.width,
    required this.name,
    this.note,
    this.size = 17,
  });

  final double center;
  final double top;
  final double width;
  final String name;
  final String? note;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Positioned(
      left: center - width / 2,
      top: top,
      width: width,
      child: ExcludeSemantics(
        child: _SceneText(
          child: Column(
            children: [
              SpotFit(
                name,
                style: SpotText.sora(
                  size,
                  color: palette.text,
                  spacing: size * -0.026,
                  line: size + 5,
                ),
              ),
              if (note case final note?)
                SpotFit(
                  note,
                  style: SpotText.sora(
                    12.5,
                    weight: FontWeight.w500,
                    color: PartnerSwapLook.note(palette),
                    spacing: -0.2,
                    line: 17,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Quem sai sou eu": o mesmo que tocar em quem fica, à vista.
class PartnerSwapOtherLeaves extends StatelessWidget {
  const PartnerSwapOtherLeaves({
    super.key,
    required this.text,
    required this.onTap,
  });

  final String text;
  final VoidCallback onTap;

  static const double _width = 168;
  static const double _height = 30;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Positioned(
      left: PartnerSwapPlan.staying.center.dx - _width / 2,
      top: 288,
      width: _width,
      height: SpotLook.minTarget,
      child: SpotPressable(
        key: const Key('partner-swap-other-leaves'),
        label: text,
        onTap: onTap,
        child: Center(
          child: Container(
            height: _height,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: SpotPalette.down(palette.glass),
              border: Border.all(color: palette.glassEdge),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                spacing: 7,
                children: [
                  SpotIcon(
                    SpotGlyph.exchange,
                    size: 14,
                    color: palette.text,
                    stroke: 2.4,
                  ),
                  Text(
                    text,
                    style: SpotText.sora(
                      12.5,
                      weight: FontWeight.w600,
                      color: palette.text,
                      spacing: -0.2,
                      line: 17,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O que a troca não mexe, ao lado do canal.
class PartnerSwapPromise extends StatelessWidget {
  const PartnerSwapPromise({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Positioned(
    left: SpotLook.textInset,
    top: 335,
    width: 188,
    child: Text(
      text,
      style: SpotText.sora(
        12.5,
        weight: FontWeight.w500,
        color: PartnerSwapLook.note(SpotPalette.of(context)),
        spacing: -0.25,
        line: 17,
      ),
    ),
  );
}

/// O banco e a plaquinha dele, num alvo só.
class PartnerSwapUndo extends StatelessWidget {
  const PartnerSwapUndo({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Positioned.fromRect(
    rect: PartnerSwapPlan.undo,
    child: SpotPressable(
      key: const Key('partner-swap-undo'),
      radius: 40,
      label: 'Desfazer a troca',
      onTap: onTap,
      child: const SizedBox.expand(),
    ),
  );
}
