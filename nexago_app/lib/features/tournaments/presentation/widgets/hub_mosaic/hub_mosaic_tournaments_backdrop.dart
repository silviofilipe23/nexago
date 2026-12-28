import 'package:flutter/material.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/compete_hub/compete_hub_menu_card.dart';

/// Fundo da peça de torneios: igual nos dois temas, como a foto.
const Color hubMosaicTournamentsBase = Color(0xFF0E0A08);

/// A arte (2:3) ocupa 70% da largura à direita e sobe 15% da altura dela,
/// para as alças do troféu aparecerem ao lado do título.
const double _photoWidthFactor = 0.7;
const double _photoRatio = 1.5;
const double _photoRise = 0.15;
const double _photoOpacity = 0.82;

/// O troféu à direita com dois véus: um da esquerda (título e número) e um de
/// baixo (a faixa de torneios).
class HubMosaicTournamentsBackdrop extends StatelessWidget {
  const HubMosaicTournamentsBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth;
          final photoWidth =
              maxWidth.isFinite ? maxWidth * _photoWidthFactor : 0.0;
          final photoHeight = photoWidth * _photoRatio;
          return Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: hubMosaicTournamentsBase),
              if (photoWidth > 0)
                Positioned(
                  right: 0,
                  top: -photoHeight * _photoRise,
                  width: photoWidth,
                  height: photoHeight,
                  child: Image(
                    // No tamanho exibido, não nos 1024x1536 do arquivo.
                    image: ResizeImage(
                      const AssetImage(CompeteHubArt.tournaments),
                      width:
                          (photoWidth * MediaQuery.devicePixelRatioOf(context))
                              .round(),
                    ),
                    fit: BoxFit.cover,
                    opacity: const AlwaysStoppedAnimation(_photoOpacity),
                  ),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      hubMosaicTournamentsBase,
                      Color(0x8C0E0A08),
                      Color(0x1A0E0A08),
                    ],
                    stops: [0.32, 0.62, 1],
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x590E0A08),
                      Color(0x1A0E0A08),
                      Color(0xEB0E0A08),
                    ],
                    stops: [0, 0.4, 0.82],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
