import 'package:flutter/material.dart';

import '../../../../../core/profiles/app_user_profile.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../../widgets/follow_match_button.dart';
import 'focus_duo.dart';
import 'focus_glyph.dart';

/// Peças que o cartão de quadra e a fita da fila dividem na seção Arena.

/// Fonte do sistema grande a ponto de partir palavras no meio se o texto dividir
/// a linha com selo, hora ou sino: aí ele ganha a largura inteira.
bool focusArenaStacksText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 15;

/// O nome de um lado, ou `null` sem dupla definida.
///
/// Slot do mata-mata com origem conhecida mostra a origem ("Vencedor do jogo
/// 12"). Id cru do Firestore nunca chega à tela: equipe que não carregou vale o
/// mesmo que lado indefinido.
List<String>? focusArenaSideLines(
  TournamentMatch match,
  TournamentMatchCardTeamViewModel team, {
  required bool isA,
}) {
  final id = (isA ? match.teamAId : match.teamBId).trim();
  if (id.isEmpty || match.isVacantKingOfBeach) {
    final origin = safeMatchTeamDescription(
      isA ? match.teamADescription : match.teamBDescription,
    );
    return origin == null ? null : [origin.replaceAll(' / ', ' & ')];
  }
  final name = safeMatchTeamDescription(team.displayName);
  final lines = focusDuoLines(team.players, fallback: name ?? '');
  return lines.first.isEmpty ? null : lines;
}

/// Pílula ou círculo de 44 px dentro de um alvo de toque de 48. O círculo [big]
/// ocupa o alvo inteiro.
class FocusArenaButton extends StatelessWidget {
  const FocusArenaButton({
    super.key,
    required this.glyph,
    required this.color,
    required this.foreground,
    required this.semanticLabel,
    required this.onTap,
    this.label,
    this.tooltip,
    this.toggled,
    this.expand = false,
    this.big = false,
  });

  final FocusGlyph? glyph;

  /// Sem rótulo, só o ícone num círculo.
  final String? label;
  final Color color;
  final Color foreground;
  final String semanticLabel;
  final String? tooltip;
  final bool? toggled;
  final VoidCallback onTap;

  /// Ocupa a largura disponível.
  final bool expand;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final text = label;
    final inset = big && text == null ? 0.0 : 2.0;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (glyph case final glyph?)
          FocusGlyphIcon(
            glyph,
            size: 18,
            strokeWidth: big ? 2.25 : 2,
            color: foreground,
          ),
        if (glyph != null && text != null) SizedBox(width: big ? 8 : 6),
        if (text != null)
          Text(
            text,
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: big ? 15 : 13,
              fontWeight: big ? FontWeight.w800 : FontWeight.w700,
              color: foreground,
            ),
          ),
      ],
    );

    final button = Semantics(
      container: true,
      button: true,
      toggled: toggled,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: inset,
              horizontal: text == null ? inset : 0,
            ),
            child: Ink(
              height: 48 - inset * 2,
              width: expand
                  ? double.infinity
                  : text == null
                  ? 48 - inset * 2
                  : null,
              padding: EdgeInsets.symmetric(horizontal: text == null ? 0 : 14),
              decoration: BoxDecoration(
                color: color,
                borderRadius: AppRadii.pillAll,
              ),
              // Fonte grande do sistema: encolhe dentro da pílula em vez de
              // crescer por cima do vizinho.
              child: Center(
                widthFactor: expand || text == null ? null : 1,
                child: FittedBox(fit: BoxFit.scaleDown, child: content),
              ),
            ),
          ),
        ),
      ),
    );
    return tooltip == null
        ? button
        : Tooltip(message: tooltip!, excludeFromSemantics: true, child: button);
  }
}

/// O sino de uma partida: o [FollowMatchButton] com a cara do Focus. Some junto
/// com ele nas partidas que não dá para seguir, levando o próprio respiro.
class FocusArenaBell extends StatelessWidget {
  const FocusArenaBell({
    super.key,
    required this.match,
    required this.color,
    this.labeled = false,
    this.compactWhenFollowing = false,
    this.spokenMatch = '',
    this.leadingGap = AppSpacing.sm,
  });

  final TournamentMatch match;
  final Color color;

  /// Com "Seguir"/"Seguindo" ao lado do sino.
  final bool labeled;

  /// Já seguindo, o rótulo cumpriu o papel e devolve o espaço ao confronto: fica
  /// só o sino cheio, num círculo maior.
  final bool compactWhenFollowing;

  /// De que partida é o sino, para o leitor de tela ("Quadra 1 · Jogo 15"): numa
  /// lista, dez botões "Seguir partida" iguais não dizem nada.
  final String spokenMatch;
  final double leadingGap;

  @override
  Widget build(BuildContext context) {
    return FollowMatchButton(
      match: match,
      builder: (context, {required following, required onToggle}) {
        final compact = following && compactWhenFollowing;
        final action = compact
            ? 'Seguindo, toque para deixar de seguir'
            : following
            ? 'Deixar de seguir'
            : 'Seguir partida';
        return Padding(
          padding: EdgeInsets.only(left: leadingGap),
          child: FocusArenaButton(
            glyph: following ? FocusGlyph.bellOn : FocusGlyph.bell,
            big: compact,
            label: labeled && !compact
                ? (following ? 'Seguindo' : 'Seguir')
                : null,
            color: color,
            foreground: AppColors.onSurface,
            tooltip: action,
            toggled: following,
            semanticLabel: spokenMatch.isEmpty
                ? action
                : '$action. ${spokenMatch.replaceAll(' · ', ', ')}',
            onTap: onToggle,
          ),
        );
      },
    );
  }
}

/// Superfície tocável que abre a partida, com botões próprios dentro.
///
/// O conteúdo é lido de uma vez só, por [semanticLabel]; os botões continuam
/// nós separados. Quem monta o [child] exclui os textos da semântica.
class FocusArenaSurface extends StatelessWidget {
  const FocusArenaSurface({
    super.key,
    required this.semanticLabel,
    required this.color,
    required this.radius,
    required this.onTap,
    required this.child,
    this.borderColor,
  });

  final String semanticLabel;
  final Color color;
  final BorderRadius radius;
  final Color? borderColor;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      label: semanticLabel,
      onTap: onTap,
      child: Material(
        color: color,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: borderColor == null
              ? BorderSide.none
              : BorderSide(color: borderColor!, width: 2),
        ),
        child: InkWell(onTap: onTap, excludeFromSemantics: true, child: child),
      ),
    );
  }
}
