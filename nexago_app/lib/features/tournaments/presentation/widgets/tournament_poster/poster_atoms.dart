import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_models.dart';

/// Peças comuns da tela de detalhe do torneio (visual Pôster).

/// Cinza de apoio: mais claro que o `onSurfaceMuted` no escuro (o protótipo usa
/// #C2C2CA nas segundas linhas), o cinza do tema no claro.
Color posterSecondary(BuildContext context) {
  final colors = context.themeColors;
  return colors.isDark ? const Color(0xFFC2C2CA) : colors.onSurfaceMuted;
}

/// Toque com resposta de app: encolhe e apaga um pouco enquanto pressionado.
///
/// Sem [onTap] vira só o [child], fora da semântica de botão.
class PosterPressable extends StatefulWidget {
  const PosterPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.semanticLabel,
    this.selected,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Com rótulo, a semântica dos filhos é trocada por ele.
  final String? semanticLabel;

  /// Estado de seleção anunciado ao leitor de tela (cartão de categoria).
  final bool? selected;

  @override
  State<PosterPressable> createState() => _PosterPressableState();
}

class _PosterPressableState extends State<PosterPressable> {
  static const _pressedScale = 0.98;
  static const _pressedOpacity = 0.6;
  static const _duration = Duration(milliseconds: 120);

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    if (onTap == null) return widget.child;

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final label = widget.semanticLabel;
    return Semantics(
      button: true,
      label: label,
      selected: widget.selected,
      onTap: onTap,
      excludeSemantics: label != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        child: AnimatedScale(
          scale: _pressed && !reduceMotion ? _pressedScale : 1,
          duration: _duration,
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: _pressed ? _pressedOpacity : 1,
            duration: reduceMotion ? Duration.zero : _duration,
            curve: Curves.easeOut,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Título de seção (22/800). Com [onTap] ganha a seta e vira botão.
class PosterSectionHeader extends StatelessWidget {
  const PosterSectionHeader({
    super.key,
    required this.title,
    this.onTap,
    this.subtitle,
    this.semanticLabel,
  });

  final String title;
  final VoidCallback? onTap;
  final String? subtitle;

  /// Rótulo do botão ("Ver todas as categorias"); padrão: o título.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final subtitle = this.subtitle;

    final heading = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
                height: 28 / 22,
                letterSpacing: -0.4,
              ),
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 24,
              color: colors.onSurfaceMuted,
            ),
          ],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: PosterPressable(
              onTap: onTap,
              semanticLabel: onTap == null ? null : (semanticLabel ?? title),
              child: heading,
            ),
          ),
          if (subtitle != null && subtitle.isNotEmpty)
            Text(
              subtitle,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colors.onSurfaceMuted,
                height: 20 / 13,
              ),
            ),
        ],
      ),
    );
  }
}

/// Bloco arredondado de linhas (local, organizador, regulamento...). As
/// divisórias entram sozinhas entre as linhas.
class PosterRowGroup extends StatelessWidget {
  const PosterRowGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Material(
        color: colors.surfaceRaised,
        borderRadius: AppRadii.lgAll,
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 68),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: AppBorders.subtleSide(colors).color,
                  ),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Uma linha de [PosterRowGroup]: ícone (ou outro [leading] de 40), título,
/// segunda linha e o que vem à direita. Sem [trailing] e com [onTap] ganha a
/// seta.
class PosterRow extends StatelessWidget {
  const PosterRow({
    super.key,
    required this.title,
    this.icon,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.semanticLabel,
  }) : assert(icon == null || leading == null, 'use icon OU leading');

  static const double minHeight = 72;
  static const double leadingSize = 40;

  final String title;
  final IconData? icon;

  /// No lugar do ícone (logo do organizador), até 40 × 40.
  final Widget? leading;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final subtitle = this.subtitle;
    final icon = this.icon;

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            SizedBox.square(
              dimension: leadingSize,
              child:
                  leading ??
                  (icon == null
                      ? null
                      : Icon(icon, size: 22, color: posterSecondary(context))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 14,
                      color: colors.onSurface,
                      height: 20 / 14,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: colors.onSurfaceMuted,
                        height: 16 / 12,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            trailing ??
                (onTap == null
                    ? const SizedBox.shrink()
                    : Icon(
                        Icons.chevron_right_rounded,
                        size: 22,
                        color: colors.onSurfaceMuted,
                      )),
          ],
        ),
      ),
    );

    return PosterPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: row,
    );
  }
}

/// Avatares redondos sobrepostos (dupla, equipe, adversárias).
class PosterAvatarStack extends StatelessWidget {
  const PosterAvatarStack({
    super.key,
    required this.avatars,
    this.size = 48,
    this.overlap = 4,
    this.maxCount = 4,
    this.ringColor,
  });

  final List<PosterAvatar> avatars;
  final double size;

  /// Quanto um avatar entra no anterior.
  final double overlap;
  final int maxCount;

  /// Cor do anel que separa os avatares; padrão: o fundo da tela. Sobre foto,
  /// passe a cor do que está atrás.
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final shown = avatars.take(maxCount).toList(growable: false);
    if (shown.isEmpty) return const SizedBox.shrink();
    final ring = ringColor ?? context.themeColors.canvas;
    final step = size - overlap;

    return ExcludeSemantics(
      child: SizedBox(
        width: size + (shown.length - 1) * step,
        height: size,
        child: Stack(
          children: [
            for (var i = 0; i < shown.length; i++)
              Positioned(
                left: i * step,
                child: _PosterAvatarCircle(
                  avatar: shown[i],
                  size: size,
                  ring: ring,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PosterAvatarCircle extends StatelessWidget {
  const _PosterAvatarCircle({
    required this.avatar,
    required this.size,
    required this.ring,
  });

  static const double _ringWidth = 3;

  final PosterAvatar avatar;
  final double size;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final url = avatar.photoUrl?.trim() ?? '';
    final initials = Text(
      avatar.initials,
      maxLines: 1,
      style: AppTypography.soraRegular(
        fontSize: size >= 44 ? 13 : 11,
        color: colors.onSurface,
        height: 16 / 13,
      ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
      padding: const EdgeInsets.all(_ringWidth),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.surfaceSheet,
          border: Border.fromBorderSide(AppBorders.baseSide(colors)),
        ),
        child: ClipOval(
          child: url.isEmpty
              ? Center(child: initials)
              : CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  memCacheWidth: (size * 3).round(),
                  placeholder: (_, __) => Center(child: initials),
                  errorWidget: (_, __, ___) => Center(child: initials),
                ),
        ),
      ),
    );
  }
}

/// Botão em pílula da tela: laranja (texto preto) para a ação principal,
/// branco/escuro do tema para a secundária.
class PosterPillButton extends StatelessWidget {
  const PosterPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = true,
    this.height = 56,
    this.expand = false,
    this.leading,
  });

  final String label;
  final VoidCallback? onTap;

  /// Sinal antes do texto (o ponto do "ao vivo"). Decorativo: o leitor de
  /// tela ouve só o [label].
  final Widget? leading;

  /// Laranja. Falso = contraste do tema (branco no escuro, preto no claro).
  final bool primary;
  final double height;

  /// Ocupa a largura disponível.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final fill = primary ? AppColors.brand : colors.onSurface;
    final ink = primary ? AppColors.black : colors.canvas;

    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: fill,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: height,
            width: expand ? double.infinity : null,
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: height >= 56 ? 24 : 20),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading case final leading?) ...[
                    leading,
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    style: AppTypography.soraRegular(
                      fontSize: height >= 56 ? 16 : 14,
                      color: ink,
                      height: 20 / 16,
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

/// Folha de baixo da tela: alça, título, fechar e conteúdo rolável.
///
/// [builder] devolve o conteúdo (sem padding lateral: a folha já dá 20). Com
/// [ownsLayout] ele cuida da rolagem e das margens, para fixar algo no topo.
Future<T?> showPosterSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  bool ownsLayout = false,
  double maxHeightFactor = 0.85,
}) {
  final colors = context.themeColors;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surfaceSheet,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (sheetContext) => _PosterSheetFrame(
      title: title,
      ownsLayout: ownsLayout,
      maxHeightFactor: maxHeightFactor,
      child: Builder(builder: builder),
    ),
  );
}

class _PosterSheetFrame extends StatelessWidget {
  const _PosterSheetFrame({
    required this.title,
    required this.ownsLayout,
    required this.maxHeightFactor,
    required this.child,
  });

  final String title;
  final bool ownsLayout;
  final double maxHeightFactor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final media = MediaQuery.of(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: media.size.height * maxHeightFactor,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.28),
                borderRadius: AppRadii.pillAll,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                        height: 28 / 22,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 22,
                    color: posterSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: ownsLayout
                ? child
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      4,
                      20,
                      28 + media.viewPadding.bottom,
                    ),
                    child: child,
                  ),
          ),
        ],
      ),
    );
  }
}
