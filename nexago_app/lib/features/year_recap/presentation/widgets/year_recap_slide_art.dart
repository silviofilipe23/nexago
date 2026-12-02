import 'package:flutter/material.dart';

import '../../domain/year_recap.dart';
import '../../domain/year_recap_slides.dart';
import 'year_recap_activity_cards.dart';
import 'year_recap_people_cards.dart';

/// A arte 360×640 de uma tela da retrospectiva.
class YearRecapSlideArt extends StatelessWidget {
  const YearRecapSlideArt({
    super.key,
    required this.slide,
    required this.bundle,
  });

  final YearRecapSlide slide;
  final YearRecapBundle bundle;

  @override
  Widget build(BuildContext context) {
    return switch (slide) {
      YearRecapSlide.opening => YearRecapOpeningCard(bundle: bundle),
      YearRecapSlide.time => YearRecapTimeCard(bundle: bundle),
      YearRecapSlide.arena => YearRecapArenaCard(bundle: bundle),
      YearRecapSlide.tournaments => YearRecapTournamentsCard(bundle: bundle),
      YearRecapSlide.matches => YearRecapMatchesCard(bundle: bundle),
      YearRecapSlide.partner => YearRecapPartnerCard(bundle: bundle),
      YearRecapSlide.rival => YearRecapRivalCard(bundle: bundle),
      YearRecapSlide.evolution => YearRecapEvolutionCard(bundle: bundle),
      YearRecapSlide.style => YearRecapStyleCard(bundle: bundle),
      YearRecapSlide.summary => YearRecapSummaryCard(bundle: bundle),
    };
  }
}
