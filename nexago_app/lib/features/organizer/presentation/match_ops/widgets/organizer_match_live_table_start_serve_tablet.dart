part of 'organizer_match_live_table_start_serve.dart';

/// "Quem começa sacando?" no tablet (iPad).
///
/// Deitado: as duas duplas à esquerda (saque, 1º sacador pela foto e cor da
/// camisa no mesmo cartão) e, à direita, a quadra vista da mesa com o resumo
/// e o botão de começar. Em pé: duplas em cima, quadra no meio e a doca de
/// começar embaixo. O celular segue com os passos empilhados.
class _TabletStartServe extends StatelessWidget {
  const _TabletStartServe({required this.state, required this.landscape});

  final _LiveTableStartServeScreenState state;
  final bool landscape;

  @override
  Widget build(BuildContext context) {
    final widget = state.widget;
    final pairs = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _TabletPairCard(state: state, side: 'A', fill: landscape),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _TabletPairCard(state: state, side: 'B', fill: landscape),
        ),
      ],
    );
    final pairsSection = _TabletSection(
      title: landscape
          ? '1 · TOQUE NA DUPLA QUE SACA E NO 1º SACADOR'
          : '1 · DUPLA QUE SACA E 1º SACADOR',
      trailing: _TabletHint(
        landscape
            ? 'Toque na foto para definir quem saca primeiro'
            : 'Toque na foto para definir o 1º sacador',
      ),
      child: landscape ? Expanded(child: pairs) : IntrinsicHeight(child: pairs),
    );
    final courtSection = _TabletSection(
      title: '2 · LADO INICIAL (VISTA DA MESA)',
      trailing: _TabletSwapButton(state: state),
      child: landscape
          ? Expanded(child: _TabletCourt(state: state))
          : SizedBox(height: 192, child: _TabletCourt(state: state)),
    );

    return ColoredBox(
      color: context.themeColors.canvas,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TabletHeader(
                courtLabel: widget.courtLabel,
                onBack: widget.onBack,
                onDraw: widget.enabled ? state._draw : null,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: landscape
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 7, child: pairsSection),
                          const SizedBox(width: 24),
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: courtSection),
                                const SizedBox(height: 16),
                                _TabletStartDock(state: state, stacked: true),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  pairsSection,
                                  const SizedBox(height: 16),
                                  courtSection,
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _TabletStartDock(state: state, stacked: false),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Contorno dos cartões: no Modo Sol, tinta preta grossa como no resto da
/// mesa; no normal, a linha discreta (ou laranja, quando ativo).
BorderSide _tabletBorder(BuildContext context, {required bool active}) {
  if (MesaSun.isOn(context)) {
    return BorderSide(color: MesaSun.ink, width: active ? 3 : 2);
  }
  return active
      ? const BorderSide(color: AppColors.brand, width: 2)
      : BorderSide(
          color: context.themeColors.onSurface.withValues(alpha: 0.1),
        );
}

class _TabletHeader extends StatelessWidget {
  const _TabletHeader({
    required this.courtLabel,
    required this.onBack,
    required this.onDraw,
  });

  final String courtLabel;
  final VoidCallback onBack;
  final VoidCallback? onDraw;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sun = MesaSun.isOn(context);
    final court = courtLabel.trim();
    final accent = sun ? MesaSun.orangeText : colors.brandText;
    return Row(
      children: [
        Tooltip(
          message: 'Voltar',
          child: Material(
            color: sun ? MesaSun.white : colors.surfaceCard,
            shape: CircleBorder(side: _tabletBorder(context, active: false)),
            child: InkWell(
              onTap: onBack,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.brand,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'ANTES DO SET${court.isEmpty ? '' : ' · $court'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: accent,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Quem começa sacando?',
                style: AppTypography.soraRegular(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Material(
          key: const ValueKey('start-serve-draw'),
          color: sun ? MesaSun.white : colors.surfaceCard,
          shape: StadiumBorder(
            side: sun
                ? const BorderSide(color: MesaSun.ink, width: 2)
                : BorderSide(color: AppColors.brand.withValues(alpha: 0.4)),
          ),
          child: InkWell(
            onTap: onDraw,
            customBorder: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.casino_outlined, size: 18, color: accent),
                  const SizedBox(width: 8),
                  Text(
                    'Sortear saque',
                    style: AppTypography.soraRegular(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        const MesaSunToggleButton(),
      ],
    );
  }
}

class _TabletSection extends StatelessWidget {
  const _TabletSection({
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Flexible(
                flex: 3,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: MesaSun.isOn(context)
                        ? MesaSun.ink
                        : context.themeColors.onSurfaceMuted,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: trailing ?? const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}

class _TabletHint extends StatelessWidget {
  const _TabletHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.right,
      style: AppTypography.soraRegular(
        fontSize: 13,
        color: MesaSun.isOn(context)
            ? MesaSun.mute
            : context.themeColors.onSurfaceMuted,
      ),
    );
  }
}

/// Cartão de uma dupla: "Escolher saque", as fotos (toque = 1º sacador) e a
/// cor da camisa.
class _TabletPairCard extends StatelessWidget {
  const _TabletPairCard({
    required this.state,
    required this.side,
    required this.fill,
  });

  final _LiveTableStartServeScreenState state;
  final String side;

  /// Deitado, as fotos crescem até ocupar a altura do cartão.
  final bool fill;

  static const double _photoHeight = 208;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final team = state._team(side);
    final serving = state._serving == side;
    final enabled = state.widget.enabled;
    final slots = team.slots.take(4).toList();

    return Container(
      key: ValueKey('start-serve-pair-$side'),
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: _tabletBorder(context, active: serving),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  team.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _TabletServeButton(
                side: side,
                teamLabel: team.label,
                selected: serving,
                onTap: enabled ? () => state._select(side) : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _sized(
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < slots.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _TabletServerPortrait(
                      state: state,
                      side: side,
                      slot: slots[i],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _TabletKitPicker(state: state, side: side),
        ],
      ),
    );
  }

  Widget _sized(Widget photos) {
    if (!fill) return SizedBox(height: _photoHeight, child: photos);
    return Expanded(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 160),
        child: photos,
      ),
    );
  }
}

class _TabletServeButton extends StatelessWidget {
  const _TabletServeButton({
    required this.side,
    required this.teamLabel,
    required this.selected,
    required this.onTap,
  });

  final String side;
  final String teamLabel;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sun = MesaSun.isOn(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: '$teamLabel, ${selected ? 'saca primeiro' : 'recebe'}',
      excludeSemantics: true,
      child: Material(
        key: ValueKey('start-serve-pick-$side'),
        color: selected
            ? AppColors.brand
            : (sun ? MesaSun.white : colors.surfaceRaised),
        shape: StadiumBorder(
          side: sun
              ? const BorderSide(color: MesaSun.ink, width: 2)
              : (selected
                  ? BorderSide.none
                  : BorderSide(
                      color: colors.onSurface.withValues(alpha: 0.15),
                    )),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                widthFactor: 1,
                child: Text(
                  selected ? 'Saca 1º' : 'Escolher saque',
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppColors.black : colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabletServerPortrait extends StatelessWidget {
  const _TabletServerPortrait({
    required this.state,
    required this.side,
    required this.slot,
  });

  final _LiveTableStartServeScreenState state;
  final String side;
  final int slot;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final team = state._team(side);
    final selected = state._slot(side) == slot;
    final name = state._playerName(side, slot);
    final first = state._firstName(name);
    final player = team.playerForSlot(slot);
    final url = player?.profilePhotoUrl.trim() ?? '';
    final initials = (player?.initials.trim().isNotEmpty ?? false)
        ? player?.initials.trim() ?? ''
        : first.characters.first.toUpperCase();
    final kit = state._kit(side);
    final fallback = ColoredBox(
      color: kit.hex,
      child: Center(
        child: Text(
          initials,
          style: AppTypography.soraRegular(
            fontSize: 36,
            fontWeight: FontWeight.w700,
            color: kit.onHex,
          ),
        ),
      ),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: selected
          ? (MesaSun.isOn(context)
              ? const BorderSide(color: MesaSun.ink, width: 3)
              : const BorderSide(color: AppColors.brand, width: 2))
          : BorderSide(color: colors.onSurface.withValues(alpha: 0.1)),
    );

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: '$first, 1º sacador da dupla',
      excludeSemantics: true,
      child: Material(
        key: ValueKey('start-serve-server-$side-$slot'),
        color: colors.canvas,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: state.widget.enabled ? () => state._setSlot(side, slot) : null,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (url.isEmpty)
                fallback
              else
                CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  placeholder: (_, __) => fallback,
                  errorWidget: (_, __, ___) => fallback,
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.85),
                      Colors.black.withValues(alpha: 0.2),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              if (selected)
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brand,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '1º SACADOR',
                      style: AppTypography.soraRegular(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Text(
                  first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabletKitPicker extends StatelessWidget {
  const _TabletKitPicker({required this.state, required this.side});

  final _LiveTableStartServeScreenState state;
  final String side;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sun = MesaSun.isOn(context);
    final selected = state._kit(side);
    final enabled = state.widget.enabled;
    return Container(
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.onSurface.withValues(alpha: 0.1)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'COR DA CAMISA',
                  style: AppTypography.soraRegular(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: sun ? MesaSun.ink : colors.onSurfaceMuted,
                  ),
                ),
              ),
              Text(
                selected.label,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Seis cores numa linha, do cartão estreito (iPad mini deitado) ao
          // largo: a bolinha encolhe até caber.
          Row(
            children: [
              for (final color in KitColors.all)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Semantics(
                      inMutuallyExclusiveGroup: true,
                      checked: color.id == selected.id,
                      button: true,
                      label: 'Camisa ${color.label}',
                      excludeSemantics: true,
                      child: InkResponse(
                        key: ValueKey('kit-$side-${color.id}'),
                        onTap:
                            enabled ? () => state._pickKit(side, color) : null,
                        radius: 24,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: _TabletSwatch(
                            color: color,
                            selected: color.id == selected.id,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TabletSwatch extends StatelessWidget {
  const _TabletSwatch({required this.color, required this.selected});

  final KitColor color;
  final bool selected;

  static const double size = 36;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ring = MesaSun.isOn(context) ? MesaSun.ink : colors.onSurface;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? ring : Colors.transparent,
          width: 2,
        ),
      ),
      child: kitOutlinedCircle(context, color.hex, size - 8),
    );
  }
}

class _TabletSwapButton extends StatelessWidget {
  const _TabletSwapButton({required this.state});

  final _LiveTableStartServeScreenState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sun = MesaSun.isOn(context);
    final left = state._team(state._left).label;
    final right = state._team(state._left == 'A' ? 'B' : 'A').label;
    return Semantics(
      button: true,
      label: 'Inverter lados. Esquerda: $left. Direita: $right',
      excludeSemantics: true,
      child: Material(
        key: const ValueKey('start-serve-swap'),
        color: sun ? MesaSun.white : colors.surfaceCard,
        shape: StadiumBorder(side: _tabletBorder(context, active: false)),
        child: InkWell(
          onTap: state.widget.enabled ? state._swapLeft : null,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.swap_horiz_rounded,
                  size: 18,
                  color: sun ? MesaSun.orangeText : colors.brandText,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Inverter lados',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
