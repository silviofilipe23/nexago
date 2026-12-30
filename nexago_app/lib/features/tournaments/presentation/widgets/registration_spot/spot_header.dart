import 'package:flutter/material.dart';

import '../../../../friendly_match/presentation/widgets/hub_ticket/ticket_balanced_text.dart';
import '../../../domain/registration_terms_copy.dart';
import '../../../domain/tournament_cover_art.dart';
import 'spot_atoms.dart';
import 'spot_glyph.dart';
import 'spot_look.dart';
import 'spot_photo.dart';
import 'spot_text.dart';

/// O botão à esquerda do cabeçalho.
enum SpotHeaderExit {
  /// Desfaz um passo.
  back,

  /// Sai do fluxo.
  close,

  /// Sem saída: a tela segue sozinha.
  none,
}

/// Voltar, o torneio e a capa dele.
class SpotHeader extends StatelessWidget {
  const SpotHeader({
    super.key,
    required this.name,
    required this.details,
    required this.cover,
    required this.width,
    required this.onBack,
    this.step,
    this.exit = SpotHeaderExit.back,
    this.backLabel = 'Voltar',
    this.detailsColor,
    this.onCover,
    this.coverLabel = '',
    this.hasSportArt = false,
    this.isSingleLine = false,
    this.target = SpotLook.minTarget,
  });

  final String name;

  /// O passo do wizard, em destaque antes de [details].
  final String? step;

  /// "16–17 Jan · Arena Areia Viva".
  final String details;
  final SpotCover cover;
  final double width;

  /// `null` com tudo travado.
  final VoidCallback? onBack;
  final SpotHeaderExit exit;

  /// O que o leitor de tela diz da seta.
  final String backLabel;

  /// Põe [details] em destaque, nesta cor.
  final Color? detailsColor;

  /// A capa abre alguma coisa; [coverLabel] diz o quê.
  final VoidCallback? onCover;
  final String coverLabel;

  /// Sem capa do organizador, mostra a arte do esporte no lugar dela.
  final bool hasSportArt;

  /// Nome e apoio numa linha cada, com reticências.
  final bool isSingleLine;

  /// O lado do alvo de toque da seta e da capa. O desenho não muda.
  final double target;

  bool get _hasCover =>
      cover.hasPhoto ||
      (hasSportArt && TournamentCoverArt.assetFor(cover.sport) != null);

  /// Acima disso o nome vai em corpo menor, com a etapa na linha de baixo.
  static const int _longName = 40;
  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Row(
      children: [
        _ExitSlot(
          isShown: exit != SpotHeaderExit.none,
          height: target,
          child: exit == SpotHeaderExit.back
              ? _ExitButton(
                  label: backLabel,
                  glyph: SpotGlyph.back,
                  onTap: onBack,
                  target: target,
                )
              : _ExitButton(
                  label: 'Fechar',
                  glyph: SpotGlyph.close,
                  onTap: onBack,
                  target: target,
                ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              _name(palette),
              if (details.isNotEmpty || step != null)
                Text.rich(
                  TextSpan(
                    children: [
                      if (step case final step?)
                        TextSpan(
                          text: step,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: palette.badge,
                          ),
                        ),
                      if (step != null && details.isNotEmpty)
                        const TextSpan(text: ' · '),
                      TextSpan(
                        text: details,
                        style: detailsColor == null
                            ? null
                            : TextStyle(
                                fontWeight: FontWeight.w700,
                                color: detailsColor,
                              ),
                      ),
                    ],
                  ),
                  maxLines: isSingleLine ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: SpotText.support(palette),
                ),
            ],
          ),
        ),
        if (_hasCover) ...[
          const SizedBox(width: _gap),
          if (onCover == null)
            ExcludeSemantics(child: SpotCoverThumb(cover: cover))
          else
            SpotPressable(
              key: const Key('spot-cover'),
              label: coverLabel,
              onTap: onCover,
              radius: SpotCoverThumb.radius,
              child: SizedBox.square(
                dimension: target,
                child: Center(child: SpotCoverThumb(cover: cover)),
              ),
            ),
        ],
      ],
    );
  }

  Widget _name(SpotPalette palette) {
    if (isSingleLine) {
      return Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: SpotText.sora(15, color: palette.text, spacing: -0.3, line: 20),
      );
    }
    final isLong = name.length > _longName;
    const side = SpotLook.minTarget + _gap;
    return _BalancedText(
      isLong ? name.replaceFirst(' · ', '\n') : name,
      maxLines: 3,
      width:
          width -
          (exit == SpotHeaderExit.none ? _ExitSlot.collapsed : side) -
          (_hasCover ? side : 0),
      style: SpotText.sora(
        isLong ? 13.5 : 15,
        color: palette.text,
        spacing: -0.3,
        line: isLong ? 18 : 20,
      ),
    );
  }
}

/// O botão e a folga dele até o nome. Sem saída, os dois se recolhem e o nome
/// encosta na margem do texto.
class _ExitSlot extends StatelessWidget {
  const _ExitSlot({
    required this.isShown,
    required this.height,
    required this.child,
  });

  final bool isShown;
  final double height;
  final Widget child;

  static const double _open = SpotLook.minTarget + SpotHeader._gap;
  static const double collapsed = SpotLook.textInset - SpotLook.margin;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: isShown ? 1 : 0),
    duration: SpotLook.motion(context, SpotLook.merge),
    curve: SpotLook.curve,
    builder: (_, t, child) => SizedBox(
      width: collapsed + (_open - collapsed) * t,
      height: height,
      child: t == 0
          ? null
          : Opacity(
              opacity: t,
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: height,
                maxWidth: height,
                child: child,
              ),
            ),
    ),
    child: IgnorePointer(
      ignoring: !isShown,
      child: ExcludeSemantics(excluding: !isShown, child: child),
    ),
  );
}

class _ExitButton extends StatelessWidget {
  const _ExitButton({
    required this.label,
    required this.glyph,
    required this.onTap,
    required this.target,
  });

  final String label;
  final double target;
  final SpotGlyph glyph;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    const size = SpotLook.minTarget;
    return SpotPressable(
      key: const Key('spot-back'),
      label: label,
      onTap: onTap,
      child: SizedBox.square(
        dimension: target,
        child: Center(
          child: CustomPaint(
            foregroundPainter: palette.edge(
              size / 2,
              top: palette.plateEdge,
              bottom: palette.glassEdge,
            ),
            child: Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.isDark
                    ? palette.text.withValues(alpha: 0.08)
                    : palette.glass.first,
              ),
              child: SpotIcon(
                glyph,
                size: glyph == SpotGlyph.close ? 19 : 22,
                color: palette.text,
                stroke: 2.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O passo, a variante e o que está em jogo nela.
class SpotHeading extends StatelessWidget {
  const SpotHeading({super.key, required this.copy, required this.width});

  final RegistrationTermsCopy copy;
  final double width;

  static const String _step = 'CONDIÇÕES';

  /// Título que cabe numa linha só na largura do celular.
  static const int _shortTitle = 28;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final isShort = copy.title.length < _shortTitle;
    final body = copy.body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          children: [
            Text('$_step · ', style: SpotText.eyebrow(palette.quiet)),
            Text(
              copy.eyebrow,
              style: SpotText.eyebrow(
                copy.isInvite ? palette.match : palette.badge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: _BalancedText(
            copy.title,
            width: width,
            style: SpotText.sora(
              isShort ? 24 : 27,
              weight: FontWeight.w800,
              color: palette.text,
              spacing: isShort ? -1 : -1.1,
              line: isShort ? 30 : 31,
            ),
          ),
        ),
        if (body != null) ...[
          const SizedBox(height: 6),
          _BalancedText(
            body,
            width: width,
            style: SpotText.support(palette, px: 13),
          ),
        ],
      ],
    );
  }
}

/// Texto que quebra em linhas parecidas dentro de [width], sem deixar uma
/// palavra sozinha embaixo.
class _BalancedText extends StatelessWidget {
  const _BalancedText(
    this.text, {
    required this.style,
    required this.width,
    this.maxLines,
  });

  final String text;
  final TextStyle style;
  final double width;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: TicketBalancedText.widthFor(
        context,
        text: text,
        style: style,
        available: width,
        maxLines: maxLines,
      ),
    ),
    child: Text(
      text,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: style,
    ),
  );
}
