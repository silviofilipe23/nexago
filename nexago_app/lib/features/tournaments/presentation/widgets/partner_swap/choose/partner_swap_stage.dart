import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../../../domain/partner_swap/partner_swap_roster.dart';
import '../../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_photo.dart';
import '../../registration_spot/spot_well.dart';
import '../partner_swap_pieces.dart';
import '../partner_swap_shell.dart';
import 'partner_swap_plan.dart';
import 'partner_swap_seat.dart';
import 'partner_swap_stage_texts.dart';

/// O que se faz no palco; todas `null` com a tela travada.
@immutable
class PartnerSwapStageActions {
  const PartnerSwapStageActions({
    this.onPoint,
    this.onOtherLeaves,
    this.onReason,
    this.onSearch,
    this.onClear,
  });

  /// Alguém da equipe sai.
  final ValueChanged<String>? onPoint;

  /// Na dupla, troca quem sai; na equipe, volta a apontar.
  final VoidCallback? onOtherLeaves;
  final VoidCallback? onReason;
  final VoidCallback? onSearch;

  /// Tira do lugar quem ia entrar.
  final VoidCallback? onClear;
}

/// O palco: quem fica, o lugar e quem sai. As peças são as mesmas em todos os
/// momentos, e viajam de um para o outro.
class PartnerSwapStage extends StatelessWidget {
  const PartnerSwapStage({
    super.key,
    required this.moment,
    required this.roster,
    required this.copy,
    required this.cover,
    required this.actions,
    this.isNear = false,
    this.isLanding = false,
    this.hasFailed = false,
  });

  final PartnerSwapMoment moment;
  final PartnerSwapRoster roster;

  /// `null` só em [PartnerSwapMoment.point].
  final PartnerSwapCopy? copy;
  final SpotCover cover;
  final PartnerSwapStageActions actions;

  /// Alguém da bandeja está no ar, em cima do palco.
  final bool isNear;

  /// O disco de quem entra ainda está voando.
  final bool isLanding;
  final bool hasFailed;

  /// Quanto o palco aberto cresce com a fonte do aparelho.
  static const double _growth = 90;

  @override
  Widget build(BuildContext context) {
    final copy = this.copy;
    final isPoint = moment == PartnerSwapMoment.point || copy == null;
    final growth = moment == PartnerSwapMoment.open
        ? _growth * (SpotLook.systemScale(context).clamp(1.0, 1.45) - 1)
        : 0.0;
    return PartnerSwapScene(
      height:
          PartnerSwapPlan.height(moment, members: roster.members.length) +
          growth,
      children: isPoint
          ? _pointing()
          : _swapping(copy, growth, SpotPalette.of(context)),
    );
  }

  List<Widget> _pointing() {
    final grid = PartnerSwapGrid.of(roster.members.length);
    return [
      PartnerSwapGroove(
        key: const ValueKey('groove'),
        rect: grid.groove,
        radius: 92,
      ),
      for (final (i, person) in roster.members.indexed) ...[
        PartnerSwapPiece(
          key: ValueKey('piece-${person.userId}'),
          person: person,
          center: grid.centers[i],
          size: grid.size,
          label: _canLeave(person)
              ? '${person.name} sai da equipe'
              : '${person.name} fica na equipe',
          onTap: _canLeave(person) && actions.onPoint != null
              ? () => actions.onPoint?.call(person.userId)
              : null,
        ),
        PartnerSwapStageCaption(
          key: ValueKey('point-${person.userId}'),
          center: grid.centers[i].dx,
          top: grid.centers[i].dy + grid.size / 2 + 3,
          width: grid.size + 24,
          name: person.firstName,
          note: roster.isMe(person)
              ? 'Você fica'
              : _canLeave(person)
              ? null
              : 'Fica',
          size: 15,
        ),
      ],
      PartnerSwapStageTitle(
        lines: PartnerSwapCopy.pointTitle(roster),
        isWide: true,
      ),
    ];
  }

  bool _canLeave(PartnerSeatPerson person) =>
      roster.replaceable.contains(person.userId);

  List<Widget> _swapping(
    PartnerSwapCopy copy,
    double growth,
    SpotPalette palette,
  ) {
    final entering = copy.entering;
    final isSearch = moment == PartnerSwapMoment.search;
    return [
      if (moment == PartnerSwapMoment.open)
        Positioned.fromRect(
          key: const ValueKey('channel'),
          rect:
              PartnerSwapPlan.channel.topLeft &
              Size(
                PartnerSwapPlan.channel.width,
                PartnerSwapPlan.channel.height + growth,
              ),
          child: const PartnerSwapChannel(),
        ),
      if (entering != null)
        PartnerSwapBench(key: const ValueKey('bench'), moment: moment),
      PartnerSwapGroove(
        key: const ValueKey('groove'),
        rect: PartnerSwapPlan.groove(moment),
      ),
      if (entering == null || isLanding)
        PartnerSwapEmptySeat(
          key: const ValueKey('empty-seat'),
          moment: moment,
          cover: cover,
          isNear: isNear,
          label: '${copy.title.join(' ')} Buscar por nome',
          onTap: actions.onSearch,
        ),
      ..._staying(copy),
      if (entering != null) _entering(copy, entering, palette),
      _leaving(copy, hasEntering: entering != null),
      if (!isSearch) ..._labels(copy, entering),
      if (isSearch)
        PartnerSwapSmallTitle(
          key: const ValueKey('small-title'),
          text: copy.searchTitle,
        )
      else
        PartnerSwapStageTitle(key: const ValueKey('title'), lines: copy.title),
    ];
  }

  List<Widget> _staying(PartnerSwapCopy copy) {
    final spot = PartnerSwapPlan.stayingAt(moment);
    final spots = partnerSwapCluster(
      copy.staying.length,
      spot.center,
      spot.size,
    );
    return [
      for (final (i, place) in spots.indexed)
        PartnerSwapPiece(
          key: ValueKey('piece-${copy.staying[i].userId}'),
          person: copy.staying[i],
          center: place.center,
          size: place.size,
          light: copy.isTeam ? null : AppColors.brand,
          label: '${copy.staying[i].name} fica. ${copy.otherLeaves}',
          onTap: moment == PartnerSwapMoment.search
              ? null
              : actions.onOtherLeaves,
        ),
    ];
  }

  Widget _entering(
    PartnerSwapCopy copy,
    PartnerSeatPerson person,
    SpotPalette palette,
  ) {
    final spot = PartnerSwapPlan.seatAt(moment);
    final onClear = moment == PartnerSwapMoment.search ? null : actions.onClear;
    return PartnerSwapPiece(
      key: ValueKey('piece-${person.userId}'),
      person: person,
      center: spot.center,
      size: spot.size,
      isHidden: isLanding,
      ring: hasFailed ? palette.error : SpotLitHole.ring,
      label:
          '${person.name} no lugar de ${copy.leaving.firstName}. '
          'Tirar do lugar',
      onTap: onClear,
      onPulled: onClear,
    );
  }

  Widget _leaving(PartnerSwapCopy copy, {required bool hasEntering}) {
    final spot = PartnerSwapPlan.leavingAt(moment, hasEntering: hasEntering);
    final canTap = !hasEntering && moment != PartnerSwapMoment.search;
    return PartnerSwapPiece(
      key: ValueKey('piece-${copy.leaving.userId}'),
      person: copy.leaving,
      center: spot.center,
      size: spot.size,
      turn: spot.turn,
      isOut: true,
      label: canTap
          ? '${copy.leaving.name} sai. Dizer o motivo'
          : '${copy.leaving.name} sai',
      onTap: canTap ? actions.onReason : null,
    );
  }

  List<Widget> _labels(PartnerSwapCopy copy, PartnerSeatPerson? entering) => [
    PartnerSwapStageCaption(
      key: const ValueKey('caption-staying'),
      center: PartnerSwapPlan.staying.center.dx,
      top: 271,
      width: 148,
      name: copy.stayingLabel,
    ),
    if (entering != null)
      PartnerSwapStageCaption(
        key: const ValueKey('caption-entering'),
        center: 262,
        top: 271,
        width: 196,
        name: entering.name,
        note: entering.levelLabel,
      ),
    if (actions.onOtherLeaves case final onTap?)
      PartnerSwapOtherLeaves(
        key: const ValueKey('other-leaves'),
        text: copy.otherLeaves,
        onTap: onTap,
      ),
    if (entering == null) ...[
      PartnerSwapPromise(key: const ValueKey('promise'), text: copy.promise),
      PartnerSwapPlate(
        key: const ValueKey('plate'),
        text: copy.leavingPlate,
        center: const Offset(320, 144),
      ),
    ] else ...[
      PartnerSwapPlate(
        key: const ValueKey('plate'),
        text: 'Desfazer',
        center: const Offset(334, 108),
        glyph: SpotGlyph.undo,
      ),
      if (actions.onClear case final onClear?)
        PartnerSwapUndo(key: const ValueKey('undo'), onTap: onClear),
    ],
  ];
}
