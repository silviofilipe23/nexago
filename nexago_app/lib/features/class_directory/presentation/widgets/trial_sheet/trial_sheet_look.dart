import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../imersiva/class_look.dart';
import '../palco/palco_look.dart';

/// Medidas, cores e movimento do desenho "Folha" (agendar experimental) que
/// não têm token. O que é igual ao detalhe do local vem do [PalcoLook].
abstract final class TrialSheetLook {
  TrialSheetLook._();

  static const double gutter = ClassLook.gutter;
  static const double textInset = ClassLook.textInset;

  /// A mesma coluna da folha de filtros da lista.
  static const double maxWidth = 560;

  /// Do alto da tela (abaixo do relógio) à folha, quando ela ocupa tudo.
  static const double topGap = 12;

  /// Do último botão ao pé da tela quando não há área segura.
  static const double minBottom = 16;

  static const double cardRadius = 28;
  static const double compactRadius = PalcoLook.cardRadius;
  static const double tileRadius = 20;
  static const double buttonRadius = PalcoLook.dockRadius;
  static const double chosenStroke = 1.5;

  /// Entre dois cartões, e entre eles e a faixa de erro.
  static const double cardGap = 10;

  /// Entre os blocos da folha.
  static const double blockGap = 12;
  static const double dockGap = 16;

  static const Curve curve = PalcoLook.curve;
  static const Duration open = Duration(milliseconds: 320);
  static const Duration close = Duration(milliseconds: 260);
  static const Duration resize = Duration(milliseconds: 260);
  static const Duration swap = Duration(milliseconds: 260);
  static const Duration grow = Duration(milliseconds: 300);
  static const Duration stamp = Duration(milliseconds: 480);
  static const Duration spin = Duration(milliseconds: 800);

  /// Régua e cartões enquanto a aula está sendo agendada.
  static const double lockedOpacity = 0.4;

  /// Véu sobre o detalhe do local, que continua atrás.
  static const Color barrier = Color(0x8F020203);

  /// Preenchimento da folha, do alto ao corpo: um degrau acima da do Palco,
  /// que fica por trás.
  static List<Color> surface(AppThemeColors c) => c.isDark
      ? const [Color(0xFF232327), Color(0xFF141417)]
      : [c.surfaceCard, c.canvas];

  /// Cartões de aula, de cima para baixo.
  static List<Color> card(AppThemeColors c) => c.isDark
      ? const [Color(0xFF27272C), Color(0xFF1D1D21)]
      : [c.surfaceCard, c.surfaceCard];

  /// Base do cartão tingido (escolhido, confirmado, aguardando).
  static Color tinted(AppThemeColors c) =>
      c.isDark ? const Color(0xFF1D1D1F) : c.surfaceCard;

  static Color dock(AppThemeColors c) =>
      c.isDark ? const Color(0xFF242328) : c.surfaceCard;

  /// Preenchimento e fio de um controle neutro (dia, seta, atalho, "Manter").
  static Color control(AppThemeColors c) =>
      c.isDark ? AppColors.white.withValues(alpha: 0.085) : c.surfaceCard;

  /// Bloco do esqueleto, enquanto os horários não chegam.
  static Color skeleton(BuildContext context) {
    final c = context.themeColors;
    return c.onSurface.withValues(alpha: c.isDark ? 0.085 : 0.07);
  }

  /// Etiqueta do nível sobre o cartão verde.
  static const Color onConfirmed = Color(0xFFD7EFE2);

  static Color divider(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.13 : 0.10);

  /// Desmarcar e erro. O vermelho do app é escuro demais para texto aqui.
  static Color danger(AppThemeColors c) =>
      c.isDark ? const Color(0xFFFF6B6B) : AppColors.liveLight;
  static Color onDanger(AppThemeColors c) =>
      c.isDark ? PalcoLook.onTone : AppColors.white;
  static Color dangerFill(AppThemeColors c) => c.isDark
      ? const Color(0xFF331A1D)
      : Color.alphaBlend(danger(c).withValues(alpha: 0.08), c.surfaceCard);
  static Color dangerEdge(AppThemeColors c) => danger(c).withValues(alpha: 0.4);
  static Color dangerSoft(AppThemeColors c) =>
      c.isDark ? const Color(0xFFE3C9CB) : PalcoLook.support(c);

  /// Teto da fonte do sistema no que tem altura contada.
  static TextScaler fixedScaler(BuildContext context) =>
      MediaQuery.textScalerOf(context)
          .clamp(maxScaleFactor: PalcoLook.maxFixedTextScale);
}

/// Entra subindo (ou de lado, em [from]) e acendendo. Troque a [key] para
/// repetir.
class TrialEnter extends StatelessWidget {
  const TrialEnter({
    super.key,
    required this.child,
    this.from = const Offset(0, 10),
    this.duration = TrialSheetLook.swap,
    this.enabled = true,
  });

  final Widget child;
  final Offset from;
  final Duration duration;

  /// Falso para aparecer pronto (primeira vez que a folha se monta).
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: PalcoLook.motion(context, duration),
      curve: TrialSheetLook.curve,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: from * (1 - t), child: child),
      ),
    );
  }
}
