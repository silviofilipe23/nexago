import 'package:flutter/material.dart';

import '../../../../../core/profiles/app_user_profile.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';

/// As iniciais do professor: a avaliação não traz a foto.
class EvolutionAvatar extends StatelessWidget {
  const EvolutionAvatar(
    this.name, {
    super.key,
    required this.size,
    required this.fill,
    required this.ink,
  });

  final String name;
  final double size;
  final Color fill;
  final Color ink;

  static const double _share = 0.35;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
      child: Text(
        initialsFromDisplayName(name),
        textScaler: TextScaler.noScaling,
        style: ClassTicketText.sora(
          size * _share,
          weight: FontWeight.w800,
          color: ink,
        ).copyWith(fontSize: size * _share),
      ),
    ),
  );
}
