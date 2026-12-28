import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

/// Quanto o cabeçalho recua à direita, além do recuo da peça, para o nome não
/// encostar nos três pontos do menu.
const double hubMosaicTitleMoreInset = 20;

/// Fundos próprios das peças de "gente e extras", nos dois temas: no escuro,
/// os degradês do desenho; no claro, o mesmo tom diluído na superfície.
abstract final class HubMosaicExtraFills {
  static const double _lightTint = 0.14;

  static LinearGradient blog(HubMosaicPalette palette) => _fill(
        palette,
        top: const Color(0xFF2A2140),
        bottom: const Color(0xFF1A1528),
        tone: AppColors.squad,
      );

  static LinearGradient benefitsClub(HubMosaicPalette palette) => _fill(
        palette,
        top: const Color(0xFF2A230F),
        bottom: const Color(0xFF17140B),
        tone: AppColors.pending,
      );

  /// Dourado cheio do sorteio e as tintas que vão por cima dele: iguais nos
  /// dois temas, como o laranja da marca.
  static const Color raffle = AppColors.pending;
  static const Color onRaffleMuted = Color(0xFF3D2F05);

  static LinearGradient _fill(
    HubMosaicPalette palette, {
    required Color top,
    required Color bottom,
    required Color tone,
  }) {
    final light = Color.alphaBlend(
      tone.withValues(alpha: _lightTint),
      palette.tileTop,
    );
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: palette.isDark ? [top, bottom] : [light, light],
    );
  }
}

/// Texto que usa quantas linhas couberem na altura que sobrou (até
/// [maxLines]): com a letra do sistema maior, perde linha em vez de estourar.
class HubMosaicExtraFittedText extends StatelessWidget {
  const HubMosaicExtraFittedText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines = 3,
  });

  final String text;

  /// Precisa de `fontSize` e `height`: é deles que sai a altura da linha.
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final fontSize =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14);
    final lineHeight = fontSize * (style.height ?? 1.2);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fitting = constraints.maxHeight.isFinite
            ? (constraints.maxHeight / lineHeight + 0.05).floor()
            : maxLines;
        return Text(
          text,
          maxLines: fitting.clamp(1, maxLines),
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}

/// O Hub é montado no boot, atrás da Início (`IndexedStack` do shell). A
/// peça que lê uma prévia do Firestore só começa a ler quando a aba aparece
/// pela primeira vez; depois disso segue lendo, para não recarregar a cada
/// troca de aba.
mixin HubMosaicExtraSeen<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool _seen = false;

  /// Chamar dentro do `build`.
  bool wasSeen(BuildContext context) => _seen = _seen || Visibility.of(context);
}
