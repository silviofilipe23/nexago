import 'package:flutter/material.dart';

/// Arte de fundo da chave de dupla eliminação em tela cheia.
const kFocusChaveBackgroundAsset =
    'assets/images/sports/match_detail_live_bg.webp';

/// Arte de fundo da tela de palpites: pôr do sol / celular / odds.
const kFocusPalpitesBackgroundAsset =
    'assets/images/sports/focus_palpites_bg.webp';

// O Modo Focus não usa foto desde o visual "Passe" (fundo preto chapado). Estes
// fundos ficaram para as telas FORA dele que os adotaram: a página de palpites e
// a da chave de dupla eliminação.

/// Foto + gradiente da tela de palpites (`/torneios/:id/palpites`).
class FocusPalpitesScreenBackground extends StatelessWidget {
  const FocusPalpitesScreenBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const FocusPhotoScreenBackground(
      asset: kFocusPalpitesBackgroundAsset,
      // Celular e bola no terço inferior — céu atrás do seletor.
      alignment: Alignment(0, 0.25),
    );
  }
}

/// Foto + gradiente da página da chave de dupla eliminação.
class FocusChaveScreenBackground extends StatelessWidget {
  const FocusChaveScreenBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const FocusPhotoScreenBackground(asset: kFocusChaveBackgroundAsset);
  }
}

/// Foto full-bleed + vinheta escura para legibilidade dos cards glass.
class FocusPhotoScreenBackground extends StatelessWidget {
  const FocusPhotoScreenBackground({
    super.key,
    required this.asset,
    this.alignment = const Alignment(0, -0.15),
  });

  final String asset;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          asset,
          fit: BoxFit.cover,
          alignment: alignment,
          errorBuilder: (_, __, ___) =>
              const ColoredBox(color: Color(0xFF0A0A0A)),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x99000000),
                Color(0x66000000),
                Color(0xB3000000),
                Color(0xF2050505),
              ],
              stops: [0, 0.18, 0.55, 1],
            ),
          ),
        ),
      ],
    );
  }
}
