import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../tournament_poster/poster_atoms.dart';
import 'album_palette.dart';

/// O campo da busca, com "Cancelar" ao lado.
class AlbumSearchBar extends StatelessWidget {
  const AlbumSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onCancel,
  });

  static const double _height = 48;

  /// O campo tem altura fixa: acima disto o texto não caberia.
  static const double _maxTextScale = 1.3;

  final TextEditingController controller;
  final FocusNode focusNode;

  /// Avisa a cada letra e ao limpar (com texto vazio).
  final ValueChanged<String> onChanged;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.md,
        ),
        child: Row(
          spacing: AppSpacing.xs,
          children: [
            Expanded(
              child: _Field(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
              ),
            ),
            _cancel(context),
          ],
        ),
      ),
    );
  }

  Widget _cancel(BuildContext context) {
    return PosterPressable(
      semanticLabel: 'Cancelar',
      onTap: onCancel,
      child: Container(
        height: _height,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        alignment: Alignment.center,
        child: Text(
          'Cancelar',
          style: AppTypography.soraRegular(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AlbumPalette.of(context).ink,
            height: 20 / 15,
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  static const double _clearSize = 44;
  static const double _iconSize = 22;
  static const BorderRadius _radius = BorderRadius.all(Radius.circular(20));

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  void _clear() {
    controller.clear();
    onChanged('');
    focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    // Tocar na lupa ou na borda também leva ao campo.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: focusNode.requestFocus,
      child: Container(
        height: AlbumSearchBar._height,
        padding: const EdgeInsets.only(left: 14, right: 2),
        decoration: BoxDecoration(color: palette.disc, borderRadius: _radius),
        child: Row(
          children: [
            Icon(Icons.search_rounded, size: _iconSize, color: palette.inkSoft),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: _input(palette)),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (_, value, _) => value.text.isEmpty
                  ? const SizedBox(width: AppSpacing.md)
                  : _clearButton(palette),
            ),
          ],
        ),
      ),
    );
  }

  Widget _input(AlbumPalette palette) {
    TextStyle style(Color color) => AppTypography.soraRegular(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      color: color,
      height: 24 / 16,
    );
    return Semantics(
      label: 'Buscar por atleta ou equipe',
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        textCapitalization: TextCapitalization.words,
        autocorrect: false,
        enableSuggestions: false,
        cursorColor: palette.ink,
        style: style(palette.ink),
        decoration: InputDecoration(
          isCollapsed: true,
          filled: false,
          border: InputBorder.none,
          hintText: 'Atleta ou equipe',
          hintStyle: style(palette.inkMuted),
        ),
      ),
    );
  }

  Widget _clearButton(AlbumPalette palette) {
    return PosterPressable(
      semanticLabel: 'Limpar busca',
      onTap: _clear,
      child: SizedBox.square(
        dimension: _clearSize,
        child: Icon(
          Icons.close_rounded,
          size: _iconSize,
          color: palette.inkSoft,
        ),
      ),
    );
  }
}

/// A busca em tela cheia, por cima da página: a barra e, embaixo, os
/// resultados ([child]).
///
/// Fica sempre na pilha da página; [isOpen] a faz entrar e sair. Fechada, não
/// monta nada. Ao abrir, põe o foco no campo; o voltar do aparelho chama
/// [onCancel] em vez de sair da tela.
class AlbumSearchScaffold extends StatefulWidget {
  const AlbumSearchScaffold({
    super.key,
    required this.isOpen,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onCancel,
    required this.child,
  });

  final bool isOpen;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onCancel;

  /// Os resultados; rola por conta própria e ocupa o resto da tela.
  final Widget child;

  @override
  State<AlbumSearchScaffold> createState() => _AlbumSearchScaffoldState();
}

class _AlbumSearchScaffoldState extends State<AlbumSearchScaffold>
    with SingleTickerProviderStateMixin {
  static const double _rise = 12;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.base,
    reverseDuration: AppMotion.fast,
    value: widget.isOpen ? 1 : 0,
  );
  late final Animation<double> _progress = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.curve,
  );

  @override
  void initState() {
    super.initState();
    if (widget.isOpen) _focusField();
  }

  @override
  void didUpdateWidget(AlbumSearchScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isOpen == widget.isOpen) return;
    if (widget.isOpen) {
      _focusField();
    } else {
      widget.focusNode.unfocus();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = widget.isOpen ? 1 : 0;
    } else if (widget.isOpen) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  /// O campo só existe depois do primeiro quadro da busca aberta.
  void _focusField() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isOpen) widget.focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.isOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.isOpen) widget.onCancel();
      },
      child: AnimatedBuilder(
        animation: _progress,
        builder: (context, child) {
          if (!widget.isOpen && _controller.isDismissed) {
            return const SizedBox.shrink();
          }
          return IgnorePointer(
            ignoring: !widget.isOpen,
            child: Opacity(
              opacity: _progress.value,
              child: Transform.translate(
                offset: Offset(0, (1 - _progress.value) * _rise),
                child: child,
              ),
            ),
          );
        },
        child: _content(context),
      ),
    );
  }

  Widget _content(BuildContext context) {
    // Enquanto aberta, a página de trás some para o leitor de tela.
    return BlockSemantics(
      child: Material(
        color: AlbumPalette.of(context).canvas,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: MediaQuery.viewPaddingOf(context).top),
            NexaContentWidth(
              child: AlbumSearchBar(
                controller: widget.controller,
                focusNode: widget.focusNode,
                onChanged: widget.onChanged,
                onCancel: widget.onCancel,
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: widget.child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
