import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/layout/nexa_app_bar.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/ui/app_status_views.dart';
import '../domain/arena_club_providers.dart';
import 'widgets/arena_detail/arena_detail_club_section.dart';

/// Clubinhos abertos de todas as arenas (`/clubinhos`): a porta Clubinho da
/// aba Jogar. Cada card abre a sessão, onde o atleta entra na lista.
class ClubSessionsDiscoveryPage extends ConsumerWidget {
  const ClubSessionsDiscoveryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(openClubSessionsProvider);
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      appBar: NexaAppBar(title: const Text('Clubinhos abertos')),
      body: SafeArea(
        top: false,
        child: async.when(
          loading: () => const AppLoadingView(message: 'Buscando clubinhos…'),
          error: (e, _) => AppErrorView(
            title: 'Não foi possível carregar',
            message: friendlyErrorMessage(
              e,
              action: 'Não foi possível carregar os clubinhos',
              logReason: 'clubinhos:carregar',
            ),
            onRetry: () => ref.invalidate(openClubSessionsProvider),
          ),
          data: (sessions) {
            if (sessions.isEmpty) {
              return const AppEmptyView(
                icon: Icons.groups_outlined,
                title: 'Nenhum clubinho aberto',
                subtitle: 'Quando uma arena abrir um jogo aberto, ele '
                    'aparece aqui para você entrar na lista.',
              );
            }
            return NexaReadableInset(
              builder: (_, inset) => ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screenH + inset,
                  AppSpacing.sm,
                  AppSpacing.screenH + inset,
                  AppSpacing.xxxl,
                ),
                itemCount: sessions.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (_, i) =>
                    ClubSessionCard(session: sessions[i], showPlace: true),
              ),
            );
          },
        ),
      ),
    );
  }
}
