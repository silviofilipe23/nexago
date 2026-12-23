import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'album_palette.dart';

/// Topo da tela, por cima da rolagem: voltar, buscar e, no meio, o nome da
/// tela que dá lugar ao da categoria quando o título grande sai de vista.
class AlbumTopBar extends StatelessWidget {
  const AlbumTopBar({
    super.key,
    required this.onBack,
    this.onSearch,
    this.category,
    this.deadlineLine,
    this.collapse = 0,
  });

  /// Altura abaixo da área segura.
  static const double contentHeight = 60;

  static const String screenTitle = 'Equipes inscritas';

  static const double _buttonSize = 44;

  /// A barra tem altura fixa: acima disto as duas linhas não caberiam.
  static const double _maxTextScale = 1.3;

  final VoidCallback onBack;

  /// Nulo esconde o botão de busca (lista escondida, torneio sem categoria).
  final VoidCallback? onSearch;

  /// Categoria na tela; sem ela o meio fica sempre no nome da tela.
  final EnrolledAlbumCategory? category;
  final String? deadlineLine;

  /// 0 com o título grande à vista, 1 com ele fora.
  final double collapse;

  /// Altura total, com a área segura de cima.
  static double heightOf(BuildContext context) =>
      MediaQuery.viewPaddingOf(context).top + contentHeight;

  @override
  Widget build(BuildContext context) {
    final onSearch = this.onSearch;
    final fill = category == null ? 0.0 : collapse.clamp(0.0, 1.0);
    final onDark = AlbumPalette.of(context).isDark;
    return _BarSurface(
      fill: fill,
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top),
        child: NexaContentWidth(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: _maxTextScale,
            child: Container(
              height: contentHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenH,
              ),
              child: Row(
                children: [
                  SpotlightGlassButton(
                    icon: Icons.arrow_back_rounded,
                    semanticLabel: 'Voltar',
                    onTap: onBack,
                    onPhoto: onDark,
                    size: _buttonSize,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: IgnorePointer(child: _titles(fill))),
                  const SizedBox(width: AppSpacing.md),
                  if (onSearch == null)
                    const SizedBox.square(dimension: _buttonSize)
                  else
                    SpotlightGlassButton(
                      icon: Icons.search_rounded,
                      semanticLabel: 'Buscar atleta ou equipe',
                      onTap: onSearch,
                      onPhoto: onDark,
                      size: _buttonSize,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Um texto some antes de o outro entrar: no meio do caminho eles nunca se
  /// embaralham.
  Widget _titles(double fill) {
    final category = this.category;
    return Stack(
      alignment: Alignment.center,
      children: [
        _BarTitles(
          title: screenTitle,
          subtitle: deadlineLine,
          visibility: (1 - fill * 2).clamp(0.0, 1.0),
          direction: -1,
        ),
        if (category != null)
          _BarTitles(
            title: category.name,
            subtitle: category.countLine,
            visibility: (fill * 2 - 1).clamp(0.0, 1.0),
            direction: 1,
            monoSubtitle: true,
          ),
      ],
    );
  }
}

/// Fundo e fio da barra. Transparente, deixa o toque passar para a rolagem;
/// o desfoque só existe quando há fundo.
class _BarSurface extends StatelessWidget {
  const _BarSurface({required this.fill, required this.child});

  static const double _blur = 20;
  static const double _fillAlpha = 0.9;

  final double fill;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    final line = palette.hairline;
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: palette.canvas.withValues(alpha: _fillAlpha * fill),
        border: Border(
          bottom: BorderSide(color: line.withValues(alpha: line.a * fill)),
        ),
      ),
    );
    return Stack(
      children: [
        if (fill > 0)
          Positioned.fill(
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: _blur * fill,
                  sigmaY: _blur * fill,
                ),
                child: surface,
              ),
            ),
          ),
        child,
      ],
    );
  }
}

class _BarTitles extends StatelessWidget {
  const _BarTitles({
    required this.title,
    required this.subtitle,
    required this.visibility,
    required this.direction,
    this.monoSubtitle = false,
  });

  static const double _travel = 8;

  final String title;
  final String? subtitle;

  /// 0 some da tela e do leitor de tela.
  final double visibility;

  /// Para onde o texto sai: -1 sobe, 1 desce.
  final double direction;
  final bool monoSubtitle;

  @override
  Widget build(BuildContext context) {
    if (visibility == 0) return const SizedBox.shrink();
    final subtitle = this.subtitle ?? '';
    final dy = MediaQuery.disableAnimationsOf(context)
        ? 0.0
        : (1 - visibility) * _travel * direction;
    return Opacity(
      opacity: visibility,
      child: Transform.translate(
        offset: Offset(0, dy),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Semantics(header: true, child: _line(title, _titleStyle(context))),
            if (subtitle.isNotEmpty) _line(subtitle, _subtitleStyle(context)),
          ],
        ),
      ),
    );
  }

  TextStyle _titleStyle(BuildContext context) => AppTypography.soraRegular(
    fontSize: 15,
    color: AlbumPalette.of(context).ink,
    height: 20 / 15,
    letterSpacing: -0.3,
  );

  TextStyle _subtitleStyle(BuildContext context) {
    final color = AlbumPalette.of(context).inkSoft;
    return monoSubtitle
        ? AppTypography.mono(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: color,
            height: 20 / 13,
          )
        : AppTypography.soraRegular(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: color,
            height: 20 / 13,
          );
  }

  Widget _line(String text, TextStyle style) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: style,
  );
}
