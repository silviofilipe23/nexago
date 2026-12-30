import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import 'wallet_glyph.dart';
import 'wallet_look.dart';

/// Um aviso curto. Com [onUndo], a resposta ainda não foi: dá para desfazer.
@immutable
class WalletNotice {
  const WalletNotice(this.text, {this.onUndo});

  final String text;
  final VoidCallback? onUndo;
}

/// Voltar, título e filtro. Enquanto há [notice], ele fica no lugar do título.
class WalletHeader extends StatelessWidget {
  const WalletHeader({
    super.key,
    required this.subtitle,
    required this.onBack,
    this.returnLabel,
    this.onReturn,
    this.filterInitials,
    this.filterName,
    this.onFilter,
    this.notice,
  });

  final String subtitle;
  final VoidCallback onBack;

  /// "Hoje": volta para o primeiro ingresso. `null` quando já está nele.
  final String? returnLabel;
  final VoidCallback? onReturn;

  /// O professor filtrado; `null` sem filtro.
  final String? filterInitials;
  final String? filterName;

  /// `null` com um professor só.
  final VoidCallback? onFilter;
  final WalletNotice? notice;

  static double heightOf(BuildContext context) {
    final text = WalletTextScale.of(context);
    return math.max(48, text.line(18, 24) + text.line(11, 16));
  }

  @override
  Widget build(BuildContext context) {
    final filter = onFilter;
    final message = notice;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: WalletLook.margin),
      child: Row(
        children: [
          _RoundButton(
            key: const Key('training-classes-back'),
            label: 'Voltar',
            onTap: onBack,
            child: WalletIcon(
              WalletGlyph.back,
              size: 20,
              color: context.themeColors.onSurface,
              stroke: 2.4,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AnimatedSwitcher(
              duration: ClassTicketLook.motion(context, ClassTicketLook.swap),
              child: message == null
                  ? _title(context)
                  : WalletNoticeBar(key: ValueKey(message), notice: message),
            ),
          ),
          if (message == null && filter != null) ...[
            const SizedBox(width: 8),
            _filterButton(context, filter),
          ],
        ],
      ),
    );
  }

  Widget _title(BuildContext context) {
    final colors = context.themeColors;
    final goBack = onReturn;
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: _fit(
                  Text(
                    'Minhas aulas',
                    style: ClassTicketText.sora(
                      18,
                      color: colors.onSurface,
                      spacing: -0.36,
                      line: 24,
                    ),
                  ),
                ),
              ),
              _fit(
                Text(
                  subtitle.toUpperCase(),
                  style: ClassTicketText.mono(
                    11,
                    color: ClassTicketLook.support(colors),
                    line: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (goBack != null) ...[
          const SizedBox(width: 8),
          SumulaPressable(
            inkKey: const Key('training-classes-first'),
            label: 'Voltar para o primeiro ingresso',
            onTap: goBack,
            child: Container(
              height: ClassTicketLook.minTarget,
              constraints: const BoxConstraints(maxWidth: 128),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: WalletLook.selected(colors),
                borderRadius: BorderRadius.circular(99),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    WalletIcon(
                      WalletGlyph.returnTo,
                      size: 16,
                      color: WalletLook.onSelected(colors),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      returnLabel ?? '',
                      style: ClassTicketText.sora(
                        13,
                        color: WalletLook.onSelected(colors),
                        line: 18,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _filterButton(BuildContext context, VoidCallback onTap) {
    final colors = context.themeColors;
    final initials = filterInitials;
    return _RoundButton(
      key: const Key('training-classes-filter'),
      label: initials == null
          ? 'Filtrar por professor'
          : 'Filtro: $filterName. Trocar professor',
      isActive: initials != null,
      onTap: onTap,
      child: initials == null
          ? WalletIcon(
              WalletGlyph.filter,
              size: 20,
              color: colors.onSurface,
              stroke: 2.4,
            )
          : Text(
              initials,
              textScaler: TextScaler.noScaling,
              style: ClassTicketText.sora(
                13,
                color: colors.onSurface,
              ).copyWith(fontSize: 13),
            ),
    );
  }

  static Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.isActive = false,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SumulaPressable(
      label: label,
      onTap: onTap,
      child: Container(
        width: ClassTicketLook.minTarget,
        height: ClassTicketLook.minTarget,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: WalletLook.control(colors),
          shape: BoxShape.circle,
          border: Border.all(
            color: isActive ? AppColors.brand : WalletLook.controlEdge(colors),
            width: isActive ? 2 : 1,
          ),
        ),
        child: child,
      ),
    );
  }
}

class WalletNoticeBar extends StatelessWidget {
  const WalletNoticeBar({super.key, required this.notice});

  final WalletNotice notice;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final undo = notice.onUndo;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: EdgeInsets.fromLTRB(20, 2, undo == null ? 20 : 6, 2),
      decoration: BoxDecoration(
        color: WalletLook.control(colors),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: WalletLook.controlEdge(colors)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                notice.text,
                maxLines: undo == null ? 4 : 2,
                overflow: TextOverflow.ellipsis,
                style: ClassTicketText.sora(
                  14,
                  weight: FontWeight.w600,
                  color: colors.onSurface,
                  line: 18,
                ),
              ),
            ),
          ),
          if (undo != null)
            SumulaPressable(
              inkKey: const Key('training-classes-undo'),
              label: 'Desfazer',
              radius: 22,
              onTap: undo,
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: ClassTicketLook.minTarget,
                ),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'Desfazer',
                  style: ClassTicketText.sora(
                    14,
                    color: ClassTicketLook.accent(colors),
                    line: 18,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// As abas e, nas próximas, o botão que abre a lista ou volta para a pilha.
class WalletDock extends StatelessWidget {
  const WalletDock({
    super.key,
    required this.isHistory,
    required this.onHistory,
    this.isOpen = false,
    this.onToggleOpen,
  });

  final bool isHistory;
  final ValueChanged<bool> onHistory;

  /// A lista está aberta.
  final bool isOpen;
  final VoidCallback? onToggleOpen;

  static double heightOf(BuildContext context) =>
      math.max(WalletLook.dock, WalletTextScale.of(context).line(14, 20) + 24);

  static const double _toggleWidth = 108;
  static const double _pad = 4;

  @override
  Widget build(BuildContext context) {
    final toggle = onToggleOpen;
    return SizedBox(
      height: heightOf(context),
      child: Row(
        children: [
          Expanded(child: _tabs(context)),
          if (toggle != null) ...[
            const SizedBox(width: 8),
            _toggle(context, toggle),
          ],
        ],
      ),
    );
  }

  BoxDecoration _glass(AppThemeColors colors) => BoxDecoration(
    color: WalletLook.control(colors),
    borderRadius: BorderRadius.circular(99),
    border: Border.all(color: WalletLook.controlEdge(colors)),
    boxShadow: [
      BoxShadow(
        color: AppColors.black.withValues(alpha: colors.isDark ? 0.4 : 0.12),
        offset: const Offset(0, 6),
        blurRadius: 18,
      ),
    ],
  );

  Widget _tabs(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.all(_pad),
      decoration: _glass(colors),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: ClassTicketLook.motion(context, WalletLook.move),
            curve: WalletLook.curve,
            alignment: isHistory ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: WalletLook.selected(colors),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _tab(colors, 'Próximas', history: false),
              _tab(colors, 'Histórico', history: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tab(AppThemeColors colors, String label, {required bool history}) {
    final isOn = isHistory == history;
    return Expanded(
      child: SumulaPressable(
        inkKey: Key('training-classes-tab-${history ? 'history' : 'upcoming'}'),
        label: label,
        selected: isOn,
        onTap: () => onHistory(history),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: ClassTicketText.sora(
                  14,
                  color: isOn
                      ? WalletLook.onSelected(colors)
                      : ClassTicketLook.support(colors),
                  line: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggle(BuildContext context, VoidCallback onTap) {
    final colors = context.themeColors;
    return SumulaPressable(
      inkKey: const Key('training-classes-toggle'),
      label: isOpen ? 'Pilha: juntar os ingressos' : 'Todas: abrir a lista',
      onTap: onTap,
      child: Container(
        width: _toggleWidth,
        height: double.infinity,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: _glass(colors),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              WalletIcon(
                isOpen ? WalletGlyph.pile : WalletGlyph.all,
                size: 18,
                color: colors.onSurface,
                stroke: 2.2,
              ),
              const SizedBox(width: 9),
              Text(
                isOpen ? 'Pilha' : 'Todas',
                style: ClassTicketText.sora(
                  14,
                  color: colors.onSurface,
                  line: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
