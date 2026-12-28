import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../domain/athlete_shell_providers.dart';
import '../../domain/jogar/jogar_hub_logic.dart';

/// Azul do Bora Jogar e lilás das aulas: os outros jeitos de jogar já têm cor
/// no tema (laranja da marca, verde, amarelo).
const _boraJogarDark = Color(0xFF8DBBFF);
const _boraJogarLight = Color(0xFF2F6FBF);
const _classesDark = Color(0xFFC4A1FF);
const _classesLight = Color(0xFF6B45B5);

/// Como cada jeito de jogar aparece na aba Jogar.
class JogarDestinationInfo {
  const JogarDestinationInfo({
    required this.title,
    required this.description,
    required this.shortDescription,
    required this.icon,
  });

  final String title;

  /// Texto do tablet, onde o card tem espaço.
  final String description;

  /// Texto do celular: cabe em uma linha nos cards compactos e na lista.
  final String shortDescription;
  final IconData icon;
}

JogarDestinationInfo jogarDestinationInfo(JogarDestination d) => switch (d) {
      JogarDestination.courts => const JogarDestinationInfo(
          title: 'Reservar quadra',
          description: 'Arenas e horários perto de você',
          shortDescription: 'Arenas e horários perto de você',
          icon: Icons.event_available_rounded,
        ),
      JogarDestination.clubinho => const JogarDestinationInfo(
          title: 'Clubinho',
          description: 'Jogo aberto: entre na lista e jogue',
          shortDescription: 'Entre na lista',
          icon: Icons.groups_rounded,
        ),
      JogarDestination.boraJogar => const JogarDestinationInfo(
          title: 'Bora Jogar',
          description: 'Chame atletas para uma partida',
          shortDescription: 'Chame atletas',
          icon: Icons.waving_hand_rounded,
        ),
      JogarDestination.tournaments => const JogarDestinationInfo(
          title: 'Torneios e ligas',
          description: 'Chaves e suas competições ativas',
          shortDescription: 'Chaves e competições ativas',
          icon: Icons.emoji_events_rounded,
        ),
      JogarDestination.classes => const JogarDestinationInfo(
          title: 'Aulas e treinos',
          description: 'Turmas e particulares nas arenas',
          shortDescription: 'Turmas e particulares',
          icon: Icons.school_rounded,
        ),
      JogarDestination.peladas => const JogarDestinationInfo(
          title: 'Peladas',
          description: 'Seus jogos avulsos e placares',
          shortDescription: 'Jogos avulsos e placares',
          icon: Icons.scoreboard_outlined,
        ),
      JogarDestination.waitlist => const JogarDestinationInfo(
          title: 'Lista de espera',
          description: 'Aviso quando abrir um horário',
          shortDescription: 'Aviso quando abrir horário',
          icon: Icons.notifications_active_outlined,
        ),
      JogarDestination.schedulePlans => const JogarDestinationInfo(
          title: 'Planos de horário',
          description: 'Seu horário fixo toda semana',
          shortDescription: 'Horário fixo toda semana',
          icon: Icons.event_repeat_rounded,
        ),
      JogarDestination.favoriteArenas => const JogarDestinationInfo(
          title: 'Arenas favoritas',
          description: 'Reserve de novo em poucos toques',
          shortDescription: 'Reserve de novo em poucos toques',
          icon: Icons.favorite_border_rounded,
        ),
    };

/// Cor de cada jeito de jogar, legível nos dois temas.
Color jogarDestinationAccent(BuildContext context, JogarDestination d) {
  final colors = context.themeColors;
  return switch (d) {
    JogarDestination.courts ||
    JogarDestination.peladas ||
    JogarDestination.favoriteArenas =>
      colors.isDark ? AppColors.brand : colors.brandText,
    JogarDestination.clubinho || JogarDestination.schedulePlans => colors.win,
    JogarDestination.tournaments || JogarDestination.waitlist => colors.pending,
    JogarDestination.boraJogar =>
      colors.isDark ? _boraJogarDark : _boraJogarLight,
    JogarDestination.classes => colors.isDark ? _classesDark : _classesLight,
  };
}

/// Cor cheia do quadrado do ícone na lista "Mais jeitos de jogar". A mesma nos
/// dois temas: quem precisa de contraste é o ícone escuro por cima dela, não o
/// card.
Color jogarDestinationFill(JogarDestination d) => switch (d) {
      JogarDestination.courts ||
      JogarDestination.peladas ||
      JogarDestination.favoriteArenas =>
        AppColors.brand,
      JogarDestination.clubinho ||
      JogarDestination.schedulePlans =>
        AppColors.win,
      JogarDestination.tournaments ||
      JogarDestination.waitlist =>
        AppColors.pending,
      JogarDestination.boraJogar => _boraJogarDark,
      JogarDestination.classes => _classesDark,
    };

/// Abre o jeito de jogar. Reservar quadra troca a vista da própria aba (o
/// mapa mora nela); o resto empilha a tela que já existe.
void openJogarDestination(
  BuildContext context,
  WidgetRef ref,
  JogarDestination d,
) {
  switch (d) {
    case JogarDestination.courts:
      ref.read(jogarTabViewProvider.notifier).state = JogarTabView.courts;
    case JogarDestination.clubinho:
      context.pushNamed(AppRouteNames.clubSessionsDiscovery);
    case JogarDestination.boraJogar:
      context.pushNamed(AppRouteNames.friendlyMatchHub);
    case JogarDestination.tournaments:
      context.pushNamed(AppRouteNames.tournamentDiscoveryList);
    case JogarDestination.classes:
      context.pushNamed(AppRouteNames.classDirectory);
    case JogarDestination.peladas:
      context.pushNamed(
        AppRouteNames.athletePeladas,
        queryParameters: {
          'userId': ref.read(authProvider).valueOrNull?.uid ?? '',
        },
      );
    case JogarDestination.waitlist:
      context.pushNamed(AppRouteNames.athleteWaitlist);
    case JogarDestination.schedulePlans:
      context.push(AppRoutes.mySchedulePlans);
    case JogarDestination.favoriteArenas:
      context.pushNamed(AppRouteNames.favoriteArenas);
  }
}
