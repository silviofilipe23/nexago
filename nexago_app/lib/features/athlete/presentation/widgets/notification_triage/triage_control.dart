import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import 'triage_control_pop.dart';
import 'triage_news_reveal.dart';
import 'triage_news_style.dart';

/// Altura do controle (e do aviso de desfazer) com a fonte padrão.
const double kTriageControlHeight = 56;

/// Quanto a página reserva no fim da rolagem para o controle não cobrir a
/// última linha: a altura dele mais a folga de baixo e a de cima. A área
/// segura do aparelho é somada pela página.
const double kTriageControlReservedHeight = kTriageControlHeight + 32;

/// A pílula no alcance do polegar: filtrar as não lidas, ler tudo e, longe do
/// baralho, voltar a ele. Com tudo lido só resta "Limpar novidades".
class TriageFloatingControl extends StatelessWidget {
  const TriageFloatingControl({
    super.key,
    required this.triage,
    required this.showBackToTop,
    required this.onToggleUnread,
    required this.onReadAll,
    required this.onClearNews,
    required this.onBackToTop,
  });

  final NotificationTriage triage;

  /// A página rolou além do baralho.
  final bool showBackToTop;
  final VoidCallback onToggleUnread;
  final VoidCallback onReadAll;
  final VoidCallback onClearNews;
  final VoidCallback onBackToTop;

  @override
  Widget build(BuildContext context) => TriageControlPop(child: _pill());

  Widget? _pill() {
    if (triage.showsClearNews) {
      return _Pill(
        key: const ValueKey('clear'),
        children: [
          _ControlButton(
            key: const Key('triage-control-clear'),
            label: 'Limpar novidades',
            isQuiet: true,
            onTap: onClearNews,
          ),
        ],
      );
    }
    // Filtro ligado sem nada à vista: precisa continuar dando para desligar.
    final hasWork =
        triage.unreadOnly || triage.unreadCount > 0 || triage.deck.isNotEmpty;
    if (!hasWork) return null;
    return _Pill(
      key: const ValueKey('filters'),
      children: [
        TriageNewsReveal(
          axis: Axis.horizontal,
          isVisible: showBackToTop && triage.deck.isNotEmpty,
          child: _BackToTop(count: triage.deck.length, onTap: onBackToTop),
        ),
        // As fatias seguem a largura dos textos: só quebra quem não couber.
        Flexible(
          flex: 19,
          child: _ControlButton(
            key: const Key('triage-control-unread'),
            label: 'Só não lidas',
            count: triage.unreadCount,
            isOn: triage.unreadOnly,
            onTap: onToggleUnread,
          ),
        ),
        Flexible(
          flex: 12,
          child: _ControlButton(
            key: const Key('triage-control-read-all'),
            label: 'Ler tudo',
            onTap: triage.readAllCount == 0 ? null : onReadAll,
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kTriageControlHeight / 2),
          boxShadow: style.floatingShadow,
        ),
        child: Material(
          color: style.control,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kTriageControlHeight / 2),
            side: BorderSide(color: style.controlBorder),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kTriageControlHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      ),
    );
  }
}

class _BackToTop extends StatelessWidget {
  const _BackToTop({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 4),
    child: _ControlSurface(
      key: const Key('triage-control-top'),
      semanticLabel: 'Voltar ao que pede você: $count',
      color: AppColors.brand,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(11, 0, 14, 0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          const Icon(
            Icons.arrow_upward_rounded,
            size: 20,
            color: AppColors.black,
          ),
          Text(
            '$count',
            style: AppTypography.ui(
              fontWeight: FontWeight.w700,
              color: AppColors.black,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Botão de texto da pílula. Ligado ([isOn]), inverte as cores e ganha a marca.
class _ControlButton extends StatelessWidget {
  const _ControlButton({
    super.key,
    required this.label,
    required this.onTap,
    this.count = 0,
    this.isOn,
    this.isQuiet = false,
  });

  final String label;

  /// `null` = desabilitado.
  final VoidCallback? onTap;
  final int count;

  /// `null` quando não é de ligar e desligar.
  final bool? isOn;
  final bool isQuiet;

  @override
  Widget build(BuildContext context) {
    final colors = TriageNewsStyle.of(context).colors;
    final isOn = this.isOn ?? false;
    final ink = onTap == null
        ? colors.onSurfaceMuted.withValues(alpha: 0.6)
        : isOn
        ? colors.canvas
        : isQuiet
        ? colors.onSurfaceMuted
        : colors.onSurface;
    final isTight = MediaQuery.sizeOf(context).width < _tightWidth;
    return _ControlSurface(
      semanticLabel: count > 0 ? '$label, $count' : label,
      isToggled: this.isOn,
      color: isOn ? colors.onSurface : Colors.transparent,
      onTap: onTap,
      padding: EdgeInsets.symmetric(horizontal: isTight ? 10 : 16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TriageNewsReveal(
            axis: Axis.horizontal,
            isVisible: isOn,
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(Icons.check_rounded, size: 18, color: ink),
            ),
          ),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.ui(
                fontSize: isQuiet ? 14 : 15,
                fontWeight: isQuiet ? FontWeight.w500 : FontWeight.w600,
                color: ink,
                height: 1.15,
              ),
            ),
          ),
          if (count > 0)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                '$count',
                style: AppTypography.mono(fontSize: 14, color: ink),
              ),
            ),
        ],
      ),
    );
  }

  /// iPhone SE e afins.
  static const double _tightWidth = 360;
}

/// Fundo, toque e leitor de tela de um botão da pílula; alvo de 44.
class _ControlSurface extends StatelessWidget {
  const _ControlSurface({
    super.key,
    required this.semanticLabel,
    required this.color,
    required this.onTap,
    required this.padding,
    required this.child,
    this.isToggled,
  });

  static const double _target = 44;

  final String semanticLabel;
  final bool? isToggled;
  final Color color;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    toggled: isToggled,
    label: semanticLabel,
    onTap: onTap,
    excludeSemantics: true,
    child: Material(
      color: color,
      borderRadius: BorderRadius.circular(_target / 2),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: _target,
            minWidth: _target,
          ),
          child: Padding(
            padding: padding,
            child: Center(widthFactor: 1, heightFactor: 1, child: child),
          ),
        ),
      ),
    ),
  );
}
