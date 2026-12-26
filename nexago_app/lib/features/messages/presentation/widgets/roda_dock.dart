import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import 'roda_style.dart';

/// Doca flutuante da caixa: a pílula de busca e o "+". Com a busca aberta a
/// pílula cresce, mostra quantas conversas achou e o "+" vira "×".
class RodaDock extends StatelessWidget {
  const RodaDock({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.searching,
    required this.found,
    required this.onChanged,
    required this.onNew,
    required this.onCloseSearch,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool searching;

  /// Conversas que passam na busca e no filtro (`null` = ainda carregando).
  final int? found;
  final VoidCallback onChanged;
  final VoidCallback onNew;
  final VoidCallback onCloseSearch;

  static const double _maxTextScale = 1.4;

  static double heightOf(BuildContext context, {required bool searching}) {
    if (!searching) return RodaMetrics.dock;
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: _maxTextScale);
    return RodaMetrics.dock + 16 + scaler.scale(13.5) * 18 / 13.5;
  }

  static String foundLabel(int n) => switch (n) {
        0 => 'Nenhuma conversa',
        1 => '1 conversa',
        _ => '$n conversas',
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tight = MediaQuery.sizeOf(context).width < 360;
    final inputStyle = rodaSora(16, 21, FontWeight.w600, colors.onSurface);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: focusNode.requestFocus,
              child: AnimatedContainer(
                key: const Key('messages-dock'),
                duration: RodaMotion.of(context, 460),
                curve: RodaMotion.spring,
                height: heightOf(context, searching: searching),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: colors.rodaDock,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: colors.rodaLift,
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: 22,
                      right: 22,
                      bottom: 58,
                      child: AnimatedOpacity(
                        opacity: searching && found != null ? 1 : 0,
                        duration: RodaMotion.of(context, 240),
                        child: searching && found != null
                            ? Semantics(
                                liveRegion: true,
                                child: Text(
                                  foundLabel(found!),
                                  key: const Key('messages-search-count'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: rodaSora(13.5, 18, FontWeight.w700,
                                      colors.rodaSoft,
                                      spacing: 0),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                    Positioned(
                      left: 19,
                      bottom: 18,
                      child: ExcludeSemantics(
                        child: Icon(
                          Icons.search_rounded,
                          size: 24,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 52,
                      right: 0,
                      bottom: 0,
                      height: RodaMetrics.dock,
                      child: Center(
                        child: TextField(
                          key: const Key('messages-search'),
                          controller: controller,
                          focusNode: focusNode,
                          autocorrect: false,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) => onChanged(),
                          cursorColor: colors.brandText,
                          style: inputStyle,
                          decoration: InputDecoration(
                            isDense: true,
                            filled: false,
                            hintText: tight ? 'Buscar' : 'Buscar conversa',
                            hintMaxLines: 1,
                            hintStyle:
                                inputStyle.copyWith(color: colors.rodaSoft),
                            contentPadding:
                                const EdgeInsets.fromLTRB(0, 19, 20, 19),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _plus(context, colors),
        ],
      ),
    );
  }

  Widget _plus(BuildContext context, AppThemeColors colors) {
    final onTap = searching ? onCloseSearch : onNew;
    return Semantics(
      button: true,
      label: searching ? 'Fechar busca' : 'Nova mensagem',
      excludeSemantics: true,
      onTap: onTap,
      // Fora do campo: sem isto o toque tiraria o foco antes de agir.
      child: TextFieldTapRegion(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: searching ? 1 : 0),
          duration: RodaMotion.of(context, 380),
          curve: RodaMotion.ease,
          builder: (context, t, icon) => RodaPressable(
            key: Key(searching ? 'messages-search-close' : 'messages-new'),
            shape: const CircleBorder(),
            color: Color.lerp(AppColors.brand, colors.rodaButton, t)!,
            onTap: onTap,
            child: SizedBox.square(
              dimension: RodaMetrics.dock,
              child: Transform.rotate(
                angle: t * 0.785398,
                child: Icon(
                  Icons.add_rounded,
                  size: 32,
                  color: Color.lerp(
                      ProfessorLinksStyle.onBrand, colors.onSurface, t),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
