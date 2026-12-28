import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../domain/class_directory_logic.dart' show directoryLevelLabel;
import '../../../domain/class_trial_sheet.dart';
import '../palco/palco_glyph.dart';
import '../palco/palco_look.dart';
import 'trial_button.dart';
import 'trial_card_parts.dart';
import 'trial_card_type.dart';
import 'trial_error_band.dart';
import 'trial_option_card.dart';
import 'trial_seal.dart';
import 'trial_sheet_body.dart';
import 'trial_sheet_look.dart';

/// De onde o cartão da marcada cresce: o lugar do cartão curto escolhido.
typedef TrialBirth = ({double top, double height});

/// Cartão da marcada: verde com o certo ou âmbar à espera do centro.
class TrialBookedCard extends StatelessWidget {
  const TrialBookedCard({
    super.key,
    required this.booking,
    required this.today,
    required this.athleteLevel,
    required this.fresh,
    required this.birth,
  });

  final TrialBooking booking;
  final String today;
  final String? athleteLevel;

  /// Acabou de agendar: o selo entra animado e o leitor de tela anuncia.
  final bool fresh;

  /// `null` quando já nasce do tamanho cheio.
  final TrialBirth? birth;

  static const String _waiting = 'Aguardando confirmação do centro';
  static const String _confirmed = 'Experimental confirmada';

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final height = TrialCardType.of(context).booked;
    final o = booking.option;
    final pending = booking.pending;
    final card = TrialTallCard(
      option: o,
      today: today,
      metrics: TrialTallMetrics.full,
      height: height,
      light: pending ? TrialCardLight.pending : TrialCardLight.confirmed,
      tag: pending
          ? TrialTag(_waiting, fill: AppColors.pending, ink: PalcoLook.onTone)
          : TrialTag(
              trialLevelTag(o, athleteLevel),
              ink: colors.isDark
                  ? TrialSheetLook.onConfirmed
                  : PalcoLook.support(colors),
            ),
      place: pending
          ? [o.place, if (o.level.isNotEmpty) directoryLevelLabel(o.level)]
              .where((s) => s.isNotEmpty)
              .join(' · ')
          : null,
      seal: TrialSeal(pending: pending, fresh: fresh),
      semanticLabel: '${pending ? _waiting : _confirmed}. '
          '${trialOptionSemanticLabel(o, today: today, withSpots: false)}',
    );
    final from = birth;
    return Semantics(
      key: const Key('class-trial-booked'),
      container: true,
      liveRegion: fresh,
      child: SizedBox(
        height: height,
        child: from == null
            ? card
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: PalcoLook.motion(context, TrialSheetLook.grow),
                curve: TrialSheetLook.curve,
                child: card,
                builder: (_, t, child) => Padding(
                  padding: EdgeInsets.only(
                    top: from.top * (1 - t),
                    bottom:
                        (height - from.top - from.height).clamp(0.0, height) *
                            (1 - t),
                  ),
                  child: child,
                ),
              ),
      ),
    );
  }
}

/// Sob a marcada: os atalhos e o que acontece daqui para a frente.
class TrialBookedShortcuts extends StatelessWidget {
  const TrialBookedShortcuts({
    super.key,
    required this.booking,
    required this.asking,
    required this.error,
    required this.animated,
    required this.onDirections,
    required this.onCalendar,
    required this.onAskCancel,
  });

  final TrialBooking booking;

  /// Perguntando se desmarca mesmo.
  final bool asking;

  /// Por que não deu para desmarcar.
  final String? error;

  /// Entra depois do cartão, ao acabar de agendar.
  final bool animated;
  final VoidCallback onDirections;
  final VoidCallback onCalendar;

  /// `null` enquanto desmarca.
  final VoidCallback? onAskCancel;

  static const double _noteGap = 14;
  static const double _halfGap = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final error = this.error;
    return TrialEnter(
      enabled: animated,
      duration: TrialSheetLook.grow,
      child: ConstrainedBox(
        // O que falta para somar a régua com a doca: agendar não muda a altura
        // da folha.
        constraints: BoxConstraints(
          minHeight: TrialSheetBody.controlsHeight(context) -
              TrialSheetLook.dockGap -
              TrialButtonSize.foot.height,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TrialSheetLook.gutter,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _tiles(context),
              const SizedBox(height: _noteGap),
              if (error != null)
                TrialErrorBand(message: error)
              else
                Semantics(
                  liveRegion: asking,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      trialBookedNote(booking, asking: asking),
                      style: SumulaType.sora(
                        12.5,
                        line: 18,
                        spacing: -0.1,
                        color: PalcoLook.support(colors),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tiles(BuildContext context) {
    final directions = _Tile(
      key: const Key('class-trial-directions'),
      label: 'Como chegar',
      glyph: PalcoGlyph.route,
      onTap: onDirections,
    );
    final calendar = _Tile(
      key: const Key('class-trial-calendar'),
      label: 'Pôr no calendário',
      glyph: PalcoGlyph.calendarPlus,
      onTap: onCalendar,
    );
    final second = booking.canCancel
        ? _Tile(
            key: const Key('class-trial-cancel'),
            label: 'Desmarcar experimental',
            glyph: PalcoGlyph.calendarRemove,
            danger: true,
            onTap: onAskCancel,
          )
        : calendar;
    // Confirmada que ainda se desmarca: o calendário ganha a linha dele.
    final below = [if (booking.canCancel && !booking.pending) calendar];
    if (TrialCardType.of(context).stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _halfGap,
        children: [directions, second, ...below],
      );
    }
    final pair = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _halfGap,
        children: [Expanded(child: directions), Expanded(child: second)],
      ),
    );
    if (below.isEmpty) return pair;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _halfGap,
      children: [pair, ...below],
    );
  }
}

/// Pé da marcada: ver nos treinos ou, desmarcando, a pergunta.
class TrialBookedFoot extends StatelessWidget {
  const TrialBookedFoot({
    super.key,
    required this.asking,
    required this.canceling,
    required this.onKeep,
    required this.onCancel,
    required this.onTrainings,
  });

  final bool asking;
  final bool canceling;
  final VoidCallback onKeep;
  final VoidCallback onCancel;
  final VoidCallback onTrainings;

  static const double _halfGap = 8;

  @override
  Widget build(BuildContext context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TrialSheetLook.fixedScaler(context)),
        child: asking ? _question() : _trainings(),
      );

  Widget _trainings() => TrialButton(
        key: const Key('class-trial-open-trainings'),
        label: 'Ver nos meus treinos',
        kind: TrialButtonKind.main,
        onTap: onTrainings,
      );

  Widget _question() => TrialEnter(
        key: const ValueKey('pergunta'),
        duration: PalcoLook.fade,
        child: Row(
          spacing: _halfGap,
          children: [
            Expanded(
              child: TrialButton(
                key: const Key('class-trial-keep'),
                label: 'Manter',
                kind: TrialButtonKind.quiet,
                size: TrialButtonSize.half,
                onTap: canceling ? null : onKeep,
              ),
            ),
            Expanded(
              child: TrialButton(
                key: const Key('class-trial-cancel-confirm'),
                label: canceling ? 'Desmarcando' : 'Desmarcar',
                kind: TrialButtonKind.danger,
                size: TrialButtonSize.half,
                busy: canceling,
                onTap: onCancel,
              ),
            ),
          ],
        ),
      );
}

/// Atalho com ícone; o que desfaz é só contorno, em vermelho.
class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.label,
    required this.glyph,
    required this.onTap,
    this.danger = false,
  });

  final String label;
  final PalcoGlyph glyph;
  final VoidCallback? onTap;
  final bool danger;

  static const double _minHeight = 60;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = danger ? TrialSheetLook.danger(colors) : colors.onSurface;
    final radius = BorderRadius.circular(TrialSheetLook.tileRadius);
    final face = CustomPaint(
      foregroundPainter: danger
          ? null
          : PalcoLook.edge(
              colors,
              radius: TrialSheetLook.tileRadius,
              top: 0.16,
              bottom: 0.05,
            ),
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
        decoration: BoxDecoration(
          color: danger ? null : TrialSheetLook.control(colors),
          border: danger
              ? Border.all(color: TrialSheetLook.dangerEdge(colors))
              : null,
          borderRadius: radius,
        ),
        child: Row(
          children: [
            PalcoIcon(glyph, size: 21, stroke: 2.1, color: ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: SumulaType.sora(
                  13,
                  line: 17,
                  weight: FontWeight.w700,
                  spacing: -0.3,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final tap = onTap;
    return tap == null
        ? Semantics(
            container: true,
            button: true,
            enabled: false,
            label: label,
            excludeSemantics: true,
            child: Opacity(opacity: TrialSheetLook.lockedOpacity, child: face),
          )
        : SumulaPressable(
            label: label,
            radius: TrialSheetLook.tileRadius,
            onTap: tap,
            child: face,
          );
  }
}
