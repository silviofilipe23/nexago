import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../arenas/domain/booking_story.dart';
import '../../../../arenas/domain/my_booking_item.dart';
import '../../../../arenas/domain/my_bookings_providers.dart';
import '../../../../arenas/presentation/booking_story_page.dart';
import '../../../../athlete_training/application/athlete_training_providers.dart';
import '../../../../athlete_training/domain/athlete_training.dart';
import '../../../../athlete_training/presentation/widgets/athlete_training_home_entry.dart';
import '../../../../professor_links/application/professor_links_providers.dart';
import '../../../../tournaments/domain/athlete_tournament_day_providers.dart';
import '../../../domain/athlete_booking_helpers.dart';
import '../../../domain/athlete_home_now_logic.dart';
import 'athlete_home_booking_hero.dart';
import 'athlete_home_focus_card.dart';
import 'athlete_home_now_hero.dart';

/// Pontinho do carrossel: o da vez é mais largo e laranja.
const double _dotSize = 6;
const double _dotActiveWidth = 18;
const Color _dotIdle = Color(0xFF3A3A42);

/// "Agora" da Início: o Modo Focus, a próxima reserva e o próximo treino num
/// card só, que desliza para o lado ("1 de 3"), do mais urgente ao menos.
/// Embaixo, os pontinhos e o que vem depois. Sem nada marcado, some sem
/// deixar vão — os atalhos já levam a reservar e aos treinos.
class AthleteHomeNowCarousel extends ConsumerStatefulWidget {
  const AthleteHomeNowCarousel({super.key, required this.onBookingDetails});

  /// Abre os detalhes da reserva (pagar, check-in, equipe).
  final void Function(MyBookingItem booking) onBookingDetails;

  @override
  ConsumerState<AthleteHomeNowCarousel> createState() =>
      _AthleteHomeNowCarouselState();
}

class _AthleteHomeNowCarouselState
    extends ConsumerState<AthleteHomeNowCarousel> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final focus = ref.watch(athleteFocusHomeTargetProvider).valueOrNull;
    final bookings = ref.watch(myBookingsStreamProvider).valueOrNull ?? [];
    final booking = findNextAthleteBooking(bookings, now: now);

    TrainingSession? training;
    var trainingNow = now;
    if (ref.watch(athleteHasTrainingsProvider)) {
      trainingNow = ref.watch(professorLinksClockProvider)();
      training = nextTraining(
        ref.watch(athleteTrainingsProvider) ?? const [],
        trainingNow,
      );
    }

    final slides = orderHomeNowSlides(
      hasFocus: focus != null,
      hasBooking: booking != null,
      bookingUrgent: booking != null && homeBookingIsUrgent(booking),
      hasTraining: training != null,
      trainingNeedsPresence:
          training != null && homeTrainingNeedsPresence(training, trainingNow),
    );
    if (slides.isEmpty) return const SizedBox.shrink();

    final count = slides.length;
    final page = _page.clamp(0, count - 1);
    final teasers = [
      for (final slide in slides)
        switch (slide) {
          AthleteHomeNowSlide.focus => 'Modo Focus hoje',
          AthleteHomeNowSlide.booking => homeNowTeaser(
              'reserva',
              parseBookingStart(booking!) ?? now,
              now,
              time: booking.startTime,
            ),
          AthleteHomeNowSlide.training =>
            homeNowTeaser('treino', training!.startAt, trainingNow),
        },
    ];

    Widget cardFor(int index) {
      final counter = count > 1 ? '${index + 1} de $count' : null;
      return switch (slides[index]) {
        AthleteHomeNowSlide.focus => AthleteHomeFocusCard(
            key: const ValueKey('now-focus'),
            padded: false,
            counterLabel: counter,
          ),
        AthleteHomeNowSlide.booking => AthleteHomeBookingHero(
            key: const ValueKey('now-booking'),
            booking: booking!,
            now: now,
            counterLabel: counter,
            onDetailsTap: () => widget.onBookingDetails(booking),
            onStoryTap: isBookingStoryShareable(booking.rawStatus)
                ? () => openBookingStory(
                      context,
                      BookingStoryArgs.fromBooking(booking),
                    )
                : null,
          ),
        AthleteHomeNowSlide.training => AthleteTrainingHomeEntry(
            key: const ValueKey('now-training'),
            counterLabel: counter,
          ),
      };
    }

    const pagePadding = EdgeInsets.symmetric(horizontal: AppSpacing.screenH);
    if (count == 1) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          0,
          AppSpacing.screenH,
          AppSpacing.sectionGap,
        ),
        child: cardFor(0),
      );
    }

    final later = homeNowLaterLine(teasers, page);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sectionGap),
      child: Semantics(
        container: true,
        label: 'Agora: $count cards, deslize para ver os outros',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: kAthleteHomeNowHeroHeight,
              child: PageView.builder(
                key: const Key('home-now-carousel'),
                controller: _controller,
                itemCount: count,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) =>
                    Padding(padding: pagePadding, child: cardFor(i)),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: pagePadding,
              child: _Pager(count: count, page: page, later: later),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pontinhos + "Depois: reserva amanhã 07:00 · treino terça".
class _Pager extends StatelessWidget {
  const _Pager({required this.count, required this.page, this.later});

  final int count;
  final int page;
  final String? later;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final idle =
        colors.isDark ? _dotIdle : colors.onSurface.withValues(alpha: 0.18);
    final later = this.later;
    return Row(
      key: const Key('home-now-pager'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: i == page ? _dotActiveWidth : _dotSize,
            height: _dotSize,
            decoration: BoxDecoration(
              color: i == page ? AppColors.brand : idle,
              borderRadius: BorderRadius.circular(_dotSize / 2),
            ),
          ),
        ],
        if (later != null) ...[
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              later,
              key: const Key('home-now-later'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.ui(
                fontSize: 12,
                color: colors.onSurfaceMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
