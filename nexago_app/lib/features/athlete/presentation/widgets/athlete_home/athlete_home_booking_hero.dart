import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/sports/sport_catalog.dart';
import '../../../../arenas/domain/my_booking_item.dart';
import '../../../domain/agenda/athlete_agenda_logic.dart';
import '../../../domain/athlete_booking_helpers.dart';
import '../../../domain/athlete_home_now_logic.dart';
import '../../../domain/athlete_profile_providers.dart';
import '../../../domain/sport_art_catalog.dart';
import '../booking_details/booking_details_team_providers.dart';
import '../booking_details/booking_invite_sheet.dart';
import 'athlete_home_hero.dart' show athleteHomeHeroAssetFor;
import 'athlete_home_now_hero.dart';

/// Texto de apoio das reservas que pedem chegar antes (check-in, pagar lá).
const String _arriveEarly = 'Leve um documento e chegue alguns minutos antes.';

/// Próxima reserva no "Agora": foto do esporte, quando e a situação no topo,
/// a arena em destaque e os dois botões do que fazer agora (pagar, fazer
/// check-in, convidar, como chegar). O toque no card abre os detalhes.
class AthleteHomeBookingHero extends ConsumerWidget {
  const AthleteHomeBookingHero({
    super.key,
    required this.booking,
    required this.onDetailsTap,
    this.onStoryTap,
    this.counterLabel,
    this.now,
  });

  final MyBookingItem booking;
  final VoidCallback onDetailsTap;

  /// "Postar no story"; `null` quando a reserva ainda não é compartilhável.
  final VoidCallback? onStoryTap;
  final String? counterLabel;
  final DateTime? now;

  Future<void> _openMaps() async {
    final query = Uri.encodeComponent(booking.arenaName);
    await launchUrl(
      Uri.parse('https://www.google.com/maps/search/?api=1&query=$query'),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = now ?? DateTime.now();
    final start = parseBookingStart(booking) ?? clock;
    final status = homeBookingHeroStatusOf(booking.rawStatus);
    final statusLabel = homeBookingStatusLabel(status);
    final when = homeBookingWhenLabel(booking, start, clock);
    final court = booking.courtName?.trim() ?? '';
    final sport = SportCatalog.labelOf(booking.sport) ?? '';

    final profile = ref.watch(athleteProfileProvider).valueOrNull;
    final background = SportArtCatalog.assetFor(booking.sport) ??
        athleteHomeHeroAssetFor(
          profile?.gender,
          sport: profile?.primarySportFirestoreId ?? profile?.sport,
        );

    // A situação vai na etiqueta quando pede ação; senão a etiqueta é o
    // horário e a situação desce para a linha de cima do texto.
    final urgentChip = switch (status) {
      HomeBookingHeroStatus.checkInOpen => (kNowWin, kNowNight),
      HomeBookingHeroStatus.pendingPayment ||
      HomeBookingHeroStatus.processing ||
      HomeBookingHeroStatus.payAtArena =>
        (kNowPending, kNowNight),
      _ => null,
    };

    final team = urgentChip == null
        ? ref.watch(bookingDetailsTeamProvider(booking.id)).valueOrNull
        : null;
    final canInvite = team != null && team.viewerIsOwner && team.openSlots > 0;

    final line = switch (status) {
      HomeBookingHeroStatus.checkInOpen ||
      HomeBookingHeroStatus.payAtArena =>
        _arriveEarly,
      HomeBookingHeroStatus.pendingPayment ||
      HomeBookingHeroStatus.processing =>
        [court, sport].where((s) => s.isNotEmpty).join(' · '),
      _ => [
          court,
          if (team != null && team.totalSlots > 0)
            '${team.confirmedCount} de ${team.totalSlots} jogadores',
        ].where((s) => s.isNotEmpty).join(' · '),
    };

    final buttons = _buttons(
      context,
      status: status,
      canInvite: canInvite,
      onInvite: canInvite
          ? () => showBookingInviteSheet(
                context,
                bookingId: booking.id,
                arenaName: booking.arenaName,
                startAt: start,
                openSlots: team.openSlots,
                playingUids: {
                  if (team.ownerUid != null) team.ownerUid!,
                  ...team.participantUids,
                },
              )
          : null,
    );

    return AthleteHomeNowHeroFrame(
      key: const Key('home-next-booking'),
      backgroundAsset: background,
      backgroundAlignment: const Alignment(0.6, 0),
      counterLabel: counterLabel,
      onTap: onDetailsTap,
      semanticLabel: 'Reserva: ${booking.arenaName}, $when. Ver detalhes',
      chip: urgentChip == null
          ? AthleteHomeNowChip(label: when)
          : AthleteHomeNowChip(
              label: statusLabel,
              background: urgentChip.$1,
              foreground: urgentChip.$2,
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (urgentChip == null)
            Text(
              [
                '● $statusLabel',
                if (sport.isNotEmpty) sport,
              ].join(' · '),
              key: const Key('home-booking-status'),
              style: kNowEyebrowStyle.copyWith(
                color: status == HomeBookingHeroStatus.confirmed
                    ? kNowWin
                    : kNowInkSoft,
              ),
            )
          else
            Text(when, style: kNowEyebrowStyle),
          const SizedBox(height: 6),
          Text(
            booking.arenaName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: kNowTitleStyle,
          ),
          if (line.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              line,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: line == _arriveEarly
                  ? kNowEyebrowStyle.copyWith(fontSize: 14)
                  : kNowLineStyle,
            ),
          ],
          const SizedBox(height: 16),
          AthleteHomeNowActions(buttons: buttons),
        ],
      ),
    );
  }

  List<Widget> _buttons(
    BuildContext context, {
    required HomeBookingHeroStatus status,
    required bool canInvite,
    required VoidCallback? onInvite,
  }) {
    final maps = AthleteHomeNowButton(
      key: const Key('home-booking-maps'),
      label: 'Como chegar',
      onPressed: _openMaps,
      primary: false,
    );
    final details = AthleteHomeNowButton(
      key: const Key('home-booking-details'),
      label: 'Detalhes',
      onPressed: onDetailsTap,
      primary: false,
    );
    switch (status) {
      // Pagar e fazer check-in acontecem nos detalhes (o check-in confere a
      // localização lá), como na Agenda.
      case HomeBookingHeroStatus.pendingPayment ||
            HomeBookingHeroStatus.processing:
        return [
          AthleteHomeNowButton(
            key: const Key('home-booking-pay'),
            label:
                agendaRentalPaymentButtonLabel(booking.amountReais) ?? 'Pagar',
            onPressed: onDetailsTap,
          ),
          maps,
        ];
      case HomeBookingHeroStatus.checkInOpen:
        return [
          AthleteHomeNowButton(
            key: const Key('home-booking-checkin'),
            label: 'Fazer check-in',
            onPressed: onDetailsTap,
          ),
          maps,
        ];
      case HomeBookingHeroStatus.payAtArena:
        return [
          AthleteHomeNowButton(
            key: const Key('home-booking-maps'),
            label: 'Como chegar',
            onPressed: _openMaps,
          ),
          details,
        ];
      case HomeBookingHeroStatus.confirmed || HomeBookingHeroStatus.other:
        if (canInvite) {
          return [
            AthleteHomeNowButton(
              key: const Key('home-booking-invite'),
              label: 'Convidar',
              onPressed: onInvite,
            ),
            maps,
          ];
        }
        final story = onStoryTap;
        return [
          AthleteHomeNowButton(
            key: const Key('home-booking-maps'),
            label: 'Como chegar',
            onPressed: _openMaps,
          ),
          if (story != null)
            AthleteHomeNowButton(
              key: const Key('home-next-booking-story'),
              label: 'Postar no story',
              onPressed: story,
              primary: false,
            )
          else
            details,
        ];
    }
  }
}
