import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'season_button.dart';
import 'season_fit.dart';
import 'season_page_frame.dart';
import 'season_stage_cover.dart';
import 'season_stage_extras.dart';
import 'season_stage_offer.dart';
import 'season_style.dart';

/// Etapa com torneio publicado, por jogar ou em quadra.
class SeasonStageOpenPage extends StatelessWidget {
  const SeasonStageOpenPage({
    super.key,
    required this.page,
    required this.offer,
    required this.onAction,
    required this.onOpenTournament,
  });

  final LeagueStageOpenPage page;

  /// Nulo enquanto a inscrição carrega: esqueleto no lugar, sem botão.
  final LeagueStageOfferView? offer;
  final ValueChanged<LeagueStageAction> onAction;
  final ValueChanged<String> onOpenTournament;

  @override
  Widget build(BuildContext context) => SeasonFitBuilder(builder: _page);

  Widget _page(BuildContext context, SeasonFit fit) {
    final offer = this.offer;
    final coverGap = SeasonStageCover.gapBelow(context, fit);
    final category = offer?.category;
    final standing = page.standing;
    final hasOthers = page.otherTournaments.isNotEmpty;
    return SeasonPageFrame(
      fit: fit,
      // O fecho é a frase, salvo quando ainda vêm os outros torneios.
      tail: standing == null || hasOthers
          ? null
          : (textKey) => _note(standing, fit, textKey: textKey),
      footer: offer == null
          ? _ActionSkeleton(height: _buttonHeight(fit))
          : _ActionFooter(
              offer: offer,
              onAction: onAction,
              buttonHeight: _buttonHeight(fit),
            ),
      children: [
        // A capa absorve a sobra: a frase fica sempre junto do botão.
        Expanded(child: _cover(fit)),
        if (offer == null)
          SeasonInset(top: coverGap, child: const SeasonStageOfferSkeleton())
        else if (category != null)
          SeasonInset(
            top: coverGap,
            child: SeasonStageOffer(category: category),
          ),
        if (standing != null && hasOthers) _note(standing, fit),
        if (hasOthers)
          SeasonInset(
            top: fit.blockGap,
            child: SeasonOtherTournaments(
              tournaments: page.otherTournaments,
              onOpen: onOpenTournament,
            ),
          ),
      ],
    );
  }

  Widget _note(LeagueStageStandingNote note, SeasonFit fit, {Key? textKey}) =>
      SeasonInset(
        top: fit.blockGap,
        child: SeasonStandingNote(note: note, fit: fit, textKey: textKey),
      );

  static double _buttonHeight(SeasonFit fit) => fit.isCompact ? 52 : 56;

  Widget _cover(SeasonFit fit) {
    void open() => onOpenTournament(page.tournamentId);
    return SeasonStageCover(
      fit: fit,
      sport: page.sport,
      coverUrl: page.coverUrl,
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SeasonStageHeader(
            stageLabel: page.stageLabel,
            statusLabel: page.statusLabel,
            statusTone: page.statusTone,
            pulses: page.statusPulses,
          ),
          SizedBox(height: fit.isCompact ? 4 : 8),
          const Spacer(),
          // O toque atravessa até a capa.
          IgnorePointer(
            child: _Headline(headline: page.headline, fit: fit),
          ),
          SizedBox(height: fit.isRoomy ? 16 : 10),
          SeasonTournamentInfo(
            name: page.tournamentName,
            lines: [page.dateLine, page.placeLine],
            nameSize: fit.isCompact ? 20 : 22,
            nameLine: fit.isCompact ? 24 : 28,
            onTap: open,
          ),
        ],
      ),
    );
  }
}

/// "Faltam / 24 / dias"; o número encolhe com o cartão e puxa a unidade (e,
/// no compacto, o "Faltam") para o lado dele.
class _Headline extends StatelessWidget {
  const _Headline({required this.headline, required this.fit});

  /// Até aqui é número; acima, palavra ("Amanhã"), em corpo menor.
  static const int _numberLength = 3;

  final LeagueStageHeadline headline;
  final SeasonFit fit;

  bool get _isNumber => headline.value.length <= _numberLength;

  @override
  Widget build(BuildContext context) {
    final lead = headline.lead.isEmpty ? null : _lead();
    final unit = headline.unit.isEmpty ? null : _unit();
    return MergeSemantics(
      child: switch (fit) {
        SeasonFit.roomy => _column([?lead, _value(), ?unit]),
        SeasonFit.normal => _column([
          ?lead,
          _row([Flexible(child: _value()), ?unit]),
        ]),
        SeasonFit.compact => _row([?lead, Flexible(child: _value()), ?unit]),
      },
    );
  }

  Widget _column(List<Widget> children) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);

  Widget _row(List<Widget> children) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 8,
    children: children,
  );

  Widget _value() {
    final (size, line, spacing) = switch ((fit, _isNumber)) {
      (SeasonFit.roomy, true) => (104.0, 92.0, -6.0),
      (SeasonFit.normal, true) => (80.0, 72.0, -4.6),
      (SeasonFit.compact, true) => (52.0, 48.0, -3.0),
      (SeasonFit.roomy, false) => (60.0, 64.0, -2.8),
      (SeasonFit.normal, false) => (52.0, 56.0, -2.4),
      (SeasonFit.compact, false) => (40.0, 44.0, -1.8),
    };
    // O desenho do algarismo tem folga à esquerda: puxa para a margem.
    return Transform.translate(
      offset: Offset(_isNumber ? -2 : -1, 0),
      child: SeasonGiantText(
        value: headline.value,
        size: size,
        line: line,
        spacing: spacing,
      ),
    );
  }

  Widget _lead() => Padding(
    padding: EdgeInsets.only(bottom: fit.isCompact ? 2 : 0),
    child: Text(
      headline.lead,
      style: SeasonStyle.text(
        13,
        20,
        weight: FontWeight.w600,
        color: SeasonStyle.photoSecondary,
      ),
    ),
  );

  /// Ao lado do número, desce até a linha de base dele.
  Widget _unit() => Padding(
    padding: EdgeInsets.only(
      bottom: switch (fit) {
        SeasonFit.roomy => 0,
        SeasonFit.normal => 4,
        SeasonFit.compact => 2,
      },
    ),
    child: Text(
      headline.unit,
      style: SeasonStyle.text(
        20,
        24,
        weight: FontWeight.w800,
        color: AppColors.white,
        spacing: -0.4,
      ),
    ),
  );
}

class _ActionFooter extends StatelessWidget {
  const _ActionFooter({
    required this.offer,
    required this.onAction,
    required this.buttonHeight,
  });

  final LeagueStageOfferView offer;
  final ValueChanged<LeagueStageAction> onAction;
  final double buttonHeight;

  @override
  Widget build(BuildContext context) {
    final status = offer.myStatus;
    final action = offer.action;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (status != null) ...[
          _MyStatus(label: status, tone: offer.myStatusTone),
          const SizedBox(height: 8),
        ],
        SeasonButton(
          label: action.label,
          look: action.isPrimary
              ? SeasonButtonLook.primary
              : SeasonButtonLook.neutral,
          minHeight: buttonHeight,
          onTap: () => onAction(action),
        ),
      ],
    );
  }
}

/// Situação da inscrição de quem olha, no tom dela.
class _MyStatus extends StatelessWidget {
  const _MyStatus({required this.label, required this.tone});

  final String label;
  final SpotlightTone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: spotlightToneOnPhoto(tone).withValues(alpha: 0.12),
        borderRadius: AppRadii.mdAll,
      ),
      child: SeasonNoticeLine(
        icon: tone == SpotlightTone.win
            ? Icons.check_circle_rounded
            : Icons.schedule_rounded,
        label: label,
        weight: FontWeight.w700,
        color: spotlightToneColor(context, tone),
      ),
    );
  }
}

/// Guarda o lugar do botão, para a página não pular quando a oferta chega.
class _ActionSkeleton extends StatelessWidget {
  const _ActionSkeleton({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TickerMode(
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: NexaSkeleton(height: height, radius: AppRadii.pillAll),
    ),
  );
}
