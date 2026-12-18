import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Altura dos cards do "Agora": a foto precisa de espaço acima do texto.
const double kAthleteHomeNowHeroHeight = 440;

/// Os cards do "Agora" são foto com véu escuro: cores fixas em qualquer tema.
const Color kNowInk = Color(0xFFF5F5F7);
const Color kNowInkSoft = Color(0xFFC9C9D0);
const Color kNowNight = Color(0xFF050505);
const Color kNowWin = Color(0xFF2BD17E);
const Color kNowPending = Color(0xFFF4C543);
const Color kNowLive = Color(0xFFFF8A80);

/// Linha de cima do texto ("Próximo treino · turma").
final TextStyle kNowEyebrowStyle = AppTypography.ui(
  fontSize: 13,
  color: kNowInkSoft,
);

/// Título grande do card (nome da arena, da aula).
final TextStyle kNowTitleStyle = AppTypography.soraRegular(
  fontSize: 26,
  fontWeight: FontWeight.w700,
  color: kNowInk,
  letterSpacing: -0.4,
  height: 30 / 26,
);

/// Linha de apoio abaixo do título ("Quadra 3 · 2 de 4 jogadores").
final TextStyle kNowLineStyle = AppTypography.ui(
  fontSize: 15,
  fontWeight: FontWeight.w500,
  color: kNowInk,
);

/// Moldura comum dos cards do "Agora" (reserva, treino): foto, véu, etiqueta
/// no canto de cima, o "1 de 3" do outro lado e o texto embaixo. O toque no
/// card abre o detalhe; os botões do [body] tratam o próprio toque.
class AthleteHomeNowHeroFrame extends StatelessWidget {
  const AthleteHomeNowHeroFrame({
    super.key,
    required this.chip,
    required this.body,
    this.backgroundAsset,
    this.backgroundAlignment = Alignment.center,
    this.counterLabel,
    this.onTap,
    this.semanticLabel,
  });

  final Widget chip;
  final Widget body;
  final String? backgroundAsset;
  final Alignment backgroundAlignment;

  /// "1 de 3" quando há mais de um card.
  final String? counterLabel;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final asset = backgroundAsset;
    final card = ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        height: kAthleteHomeNowHeroHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppColors.surfaceCard),
            if (asset != null)
              Image.asset(
                asset,
                fit: BoxFit.cover,
                alignment: backgroundAlignment,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x80050505),
                    Color(0x00050505),
                    Color(0x73050505),
                    Color(0xF7050505),
                  ],
                  stops: [0, 0.26, 0.46, 0.78],
                ),
              ),
            ),
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child:
                  AthleteHomeNowTopRow(chip: chip, counterLabel: counterLabel),
            ),
            Positioned(left: 20, right: 20, bottom: 20, child: body),
          ],
        ),
      ),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// Etiqueta à esquerda e o "1 de 3" à direita, no topo do card.
class AthleteHomeNowTopRow extends StatelessWidget {
  const AthleteHomeNowTopRow({
    super.key,
    required this.chip,
    this.counterLabel,
  });

  final Widget chip;
  final String? counterLabel;

  @override
  Widget build(BuildContext context) {
    final counter = counterLabel;
    return Row(
      children: [
        Flexible(child: Align(alignment: Alignment.centerLeft, child: chip)),
        if (counter != null) ...[
          const SizedBox(width: 8),
          AthleteHomeNowCounter(label: counter),
        ],
      ],
    );
  }
}

/// Etiqueta do topo ("Amanhã · 07:00–08:30", "Check-in aberto").
/// Fundo do chip escuro do "Agora" (dia e hora): um grafite sólido, mais
/// claro que o topo de uma foto escura, para o chip não sumir nela.
const Color kNowChipDark = Color(0xE61E1E23);

/// Contorno do chip escuro: a borda clara marca o chip sobre foto escura;
/// sobre foto clara quem marca é o próprio fundo.
const Color kNowChipDarkBorder = Color(0x47FFFFFF);

class AthleteHomeNowChip extends StatelessWidget {
  const AthleteHomeNowChip({
    super.key,
    required this.label,
    this.background = kNowChipDark,
    this.foreground = kNowInk,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    // Só o chip escuro ganha contorno e sombra: os coloridos (check-in,
    // pagamento) já se destacam em qualquer foto.
    final dark = background == kNowChipDark;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: dark ? Border.all(color: kNowChipDarkBorder) : null,
        boxShadow: dark
            ? const [
                BoxShadow(
                  color: Color(0x59000000),
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.ui(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "1 de 3": em que card do "Agora" o atleta está.
class AthleteHomeNowCounter extends StatelessWidget {
  const AthleteHomeNowCounter({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home-now-counter'),
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x80000000),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: AppTypography.ui(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: kNowInk,
        ),
      ),
    );
  }
}

/// Bolinha + texto ("● Confirme sua presença").
class AthleteHomeNowStatusLine extends StatelessWidget {
  const AthleteHomeNowStatusLine({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.ui(fontSize: 14, color: color),
          ),
        ),
      ],
    );
  }
}

/// Botão dos cards do "Agora": laranja (o principal) ou translúcido.
class AthleteHomeNowButton extends StatelessWidget {
  const AthleteHomeNowButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = true,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? kNowNight : kNowInk;
    return Material(
      color: primary ? AppColors.brand : const Color(0x1FFFFFFF),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: loading ? null : onPressed,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 50,
          child: Center(
            child: loading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fg,
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.ui(
                        fontSize: 15,
                        fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Um ou dois botões lado a lado, com 8 entre eles.
class AthleteHomeNowActions extends StatelessWidget {
  const AthleteHomeNowActions({super.key, required this.buttons});

  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: buttons[i]),
        ],
      ],
    );
  }
}
