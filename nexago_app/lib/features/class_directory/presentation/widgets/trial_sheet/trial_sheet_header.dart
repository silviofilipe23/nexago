import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../domain/class_directory.dart';
import '../imersiva/class_look.dart';
import '../imersiva/class_origin_mark.dart';
import '../palco/palco_glyph.dart';
import '../palco/palco_look.dart';
import '../palco/palco_text.dart';
import 'trial_sheet_look.dart';
import 'trial_sheet_route.dart' show TrialGrabMark;

/// Alça, marca do local, título com o estado e o fechar.
class TrialSheetHeader extends StatelessWidget {
  const TrialSheetHeader({
    super.key,
    required this.detail,
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.onClose,
  });

  final ClassProviderDetail detail;
  final String title;
  final String subtitle;
  final ClassOriginTone tone;

  /// `null` enquanto salva.
  final VoidCallback? onClose;

  static const double _markSize = 44;
  static const double _markCorner = 14;
  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TrialGrabMark(),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            TrialSheetLook.textInset,
            12,
            TrialSheetLook.gutter,
            14,
          ),
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TrialSheetLook.fixedScaler(context)),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: ClassOriginMark(
                    kind: detail.kind,
                    name: detail.name,
                    logoUrl: detail.logoUrl,
                    tone: tone,
                    size: _markSize,
                    corner: _markCorner,
                    letter: 14,
                  ),
                ),
                const SizedBox(width: _gap),
                Expanded(child: _texts(colors)),
                const SizedBox(width: _gap),
                _CloseButton(onTap: onClose),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _texts(AppThemeColors colors) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                maxLines: 1,
                style: SumulaType.sora(
                  18,
                  line: 24,
                  weight: FontWeight.w800,
                  spacing: -0.6,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
          PalcoFitText(
            subtitle,
            style: SumulaType.sora(
              12.5,
              line: 18,
              spacing: -0.1,
              color: PalcoLook.support(colors),
            ),
          ),
        ],
      );
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback? onTap;

  static const Key _key = Key('class-trial-close');
  static const String _label = 'Fechar';

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final face = CustomPaint(
      foregroundPainter: PalcoLook.edge(
        colors,
        radius: PalcoLook.minTarget / 2,
        top: 0.18,
        bottom: 0,
      ),
      child: Container(
        width: PalcoLook.minTarget,
        height: PalcoLook.minTarget,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color:
              colors.onSurface.withValues(alpha: colors.isDark ? 0.10 : 0.06),
          shape: BoxShape.circle,
        ),
        child: PalcoIcon(
          PalcoGlyph.close,
          size: 18,
          stroke: 2.6,
          color: colors.onSurface,
        ),
      ),
    );
    final tap = onTap;
    return tap == null
        ? Semantics(
            key: _key,
            container: true,
            button: true,
            enabled: false,
            label: _label,
            child: Opacity(opacity: TrialSheetLook.lockedOpacity, child: face),
          )
        : SumulaPressable(key: _key, label: _label, onTap: tap, child: face);
  }
}
