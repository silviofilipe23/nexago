import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/messages.dart';
import 'roda_style.dart';

/// Compositor flutuante: a pílula do texto e o botão de enviar, que só
/// acende quando há o que mandar.
class RodaComposer extends StatelessWidget {
  const RodaComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final style = rodaSora(16, 22, FontWeight.w600, colors.onSurface);
    final radius = BorderRadius.circular(30);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: colors.rodaLift,
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: Container(
                    constraints:
                        const BoxConstraints(minHeight: RodaMetrics.dock),
                    color: colors.isDark
                        ? const Color(0xFF26262B).withValues(alpha: 0.72)
                        : colors.rodaDock.withValues(alpha: 0.9),
                    child: Center(
                      heightFactor: 1,
                      child: TextField(
                        key: const Key('composer-field'),
                        controller: controller,
                        focusNode: focusNode,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: kMessageTextMax,
                        textCapitalization: TextCapitalization.sentences,
                        cursorColor: colors.brandText,
                        style: style,
                        decoration: InputDecoration(
                          counterText: '',
                          isDense: true,
                          filled: false,
                          hintText: hint,
                          hintMaxLines: 1,
                          hintStyle: style.copyWith(color: colors.rodaSoft),
                          contentPadding:
                              const EdgeInsets.fromLTRB(22, 19, 20, 19),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) =>
                _sendButton(context, value.text.trim().isNotEmpty),
          ),
        ],
      ),
    );
  }

  Widget _sendButton(BuildContext context, bool ready) {
    final colors = context.themeColors;
    final onTap = ready ? onSend : null;
    return Semantics(
      button: true,
      enabled: ready,
      label: 'Enviar',
      excludeSemantics: true,
      onTap: onTap,
      child: TextFieldTapRegion(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: ready ? 1 : 0),
          duration: RodaMotion.of(context, 260),
          builder: (context, t, _) => RodaPressable(
            key: const Key('composer-send'),
            shape: const CircleBorder(),
            color: Color.lerp(colors.rodaIdle, AppColors.brand, t)!,
            pressedColor: AppColors.brandPressed,
            onTap: onTap,
            child: SizedBox.square(
              dimension: RodaMetrics.dock,
              child: Icon(
                Icons.arrow_upward_rounded,
                size: 30,
                color: Color.lerp(
                    colors.onSurfaceMuted, ProfessorLinksStyle.onBrand, t),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Avisa a altura de [child] quando ela muda (o texto do compositor cresce e
/// a conversa sobe junto).
class RodaMeasure extends SingleChildRenderObjectWidget {
  const RodaMeasure({super.key, required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasure(onHeight);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMeasure).onHeight = onHeight;
}

class _RenderMeasure extends RenderProxyBox {
  _RenderMeasure(this.onHeight);

  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _last) return;
    _last = height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onHeight(height);
    });
  }
}
