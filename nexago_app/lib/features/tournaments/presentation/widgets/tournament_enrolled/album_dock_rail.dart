import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'album_palette.dart';

/// Trilho de categorias da base. A ativa vai para o centro, inclusive quando
/// a troca vem de fora (folha "Categorias", busca).
class AlbumDockRail extends StatefulWidget {
  const AlbumDockRail({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelect,
  });

  static const double height = 56;

  final List<EnrolledAlbumCategory> categories;
  final String selectedCategoryId;
  final ValueChanged<String> onSelect;

  @override
  State<AlbumDockRail> createState() => _AlbumDockRailState();
}

class _AlbumDockRailState extends State<AlbumDockRail> {
  static const double _centered = 0.5;

  final _controller = ScrollController();

  /// Uma chave por posição, para achar a ativa na hora de centralizar. Pelo id,
  /// duas categorias iguais derrubariam a tela.
  final _itemKeys = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _centerSelected(animate: false);
  }

  @override
  void didUpdateWidget(AlbumDockRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedCategoryId != widget.selectedCategoryId) {
      _centerSelected(animate: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Rola só o trilho: `Scrollable.ensureVisible` mexeria também na página.
  void _centerSelected({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final selected = widget.categories.indexWhere(
        (category) => category.id == widget.selectedCategoryId,
      );
      final target = _itemKeys[selected]?.currentContext?.findRenderObject();
      if (target == null) return;
      final still = !animate || MediaQuery.disableAnimationsOf(context);
      _controller.position.ensureVisible(
        target,
        alignment: _centered,
        duration: still ? Duration.zero : AppMotion.base,
        curve: AppMotion.curve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AlbumDockRail.height,
      // No tablet as pílulas começam na coluna de leitura, mas o trilho corre
      // de borda a borda: nada é cortado no meio da tela.
      child: NexaReadableInset(
        builder: (_, inset) => SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.md + inset),
          child: Row(
            spacing: AppSpacing.xs,
            children: [
              for (final (i, category) in widget.categories.indexed)
                _RailItem(
                  key: _itemKeys.putIfAbsent(i, GlobalKey.new),
                  category: category,
                  selected: category.id == widget.selectedCategoryId,
                  onTap: () => widget.onSelect(category.id),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  /// Nome comprido corta aqui para a vizinha continuar aparecendo.
  static const double _maxWidth = 260;
  static const double _checkSize = 16;
  static const double _lockSize = 14;

  /// O que o visto diz, para o leitor de tela.
  static const String _canEnterLabel = 'você pode jogar';

  final EnrolledAlbumCategory category;
  final bool selected;
  final VoidCallback onTap;

  /// Categoria que quem olha só acompanha: cadeado e tinta apagada.
  bool get _isLocked => category.group == EnrolledAlbumGroup.watching;

  String get _semanticLabel => [
    category.name,
    if (category.canEnter) _canEnterLabel,
    if (category.railStatus.isNotEmpty) category.railStatus,
  ].join(', ');

  Color _nameInk(AlbumPalette palette) {
    if (selected) return palette.pillInk;
    return _isLocked ? palette.inkSoft : palette.ink;
  }

  Color _statusInk(AlbumPalette palette) {
    if (selected) return palette.pillInkSoft;
    return _isLocked && category.railTone == EnrolledAlbumTone.muted
        ? palette.inkMuted
        : palette.tone(category.railTone);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return PosterPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: _semanticLabel,
      child: Container(
        height: AlbumDockRail.height,
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: selected ? palette.pill : null,
          borderRadius: AppRadii.lgAll,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _line(
              category.name,
              color: _nameInk(palette),
              weight: FontWeight.w700,
              size: 14,
            ),
            if (category.railStatus.isNotEmpty) ...[
              const SizedBox(height: 2),
              _status(palette),
            ],
          ],
        ),
      ),
    );
  }

  Widget _status(AlbumPalette palette) {
    final ink = _statusInk(palette);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        if (category.canEnter)
          Icon(
            Icons.check_rounded,
            size: _checkSize,
            color: selected ? palette.pillInk : palette.canEnter,
          )
        else if (_isLocked)
          Icon(Icons.lock_outline_rounded, size: _lockSize, color: ink),
        Flexible(
          child: _line(
            category.railStatus,
            color: ink,
            weight: FontWeight.w500,
            size: 13,
          ),
        ),
      ],
    );
  }

  Widget _line(
    String text, {
    required Color color,
    required FontWeight weight,
    required double size,
  }) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 18 / size,
        letterSpacing: size == 14 ? -0.3 : 0,
      ),
    );
  }
}
