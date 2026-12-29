import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/shell_scroll_registry.dart';

/// Índice da aba ativa no [AthleteShellPage] (0 = Início … 4 = Loja ou
/// Comunidade — ver [athleteShellStoreTabIndex]).
final athleteShellTabIndexProvider = StateProvider<int>((ref) => 0);

/// Controllers de scroll das abas do shell do atleta.
final athleteShellScrollRegistryProvider = Provider<ShellScrollRegistry>((ref) {
  final registry = ShellScrollRegistry(5);
  ref.onDispose(registry.dispose);
  return registry;
});

/// Aba Início — a primeira da casca.
const athleteShellHomeTabIndex = 0;

/// Aba Jogar — hub de tudo que é jogar; o mapa de quadras mora dentro dela
/// (ver [JogarTabView]).
const athleteShellJogarTabIndex = 2;

/// O que a aba Jogar mostra: o hub com as portas ou o mapa de quadras.
enum JogarTabView { hub, courts }

/// Vista atual da aba Jogar. Começa no hub; os atalhos "Reservar" (Início,
/// banners, missões, menu do ícone) abrem direto no mapa por
/// [openCourtBookingTab].
final jogarTabViewProvider =
    StateProvider<JogarTabView>((ref) => JogarTabView.hub);

/// `ref.read` de qualquer lado (widget, provider ou container).
typedef ProviderReader = T Function<T>(ProviderListenable<T> provider);

/// Leva à aba Jogar já no mapa de quadras: quem toca em "Reservar" quer a
/// quadra, não o menu de jeitos de jogar.
void openCourtBookingTab(ProviderReader read) {
  read(jogarTabViewProvider.notifier).state = JogarTabView.courts;
  read(athleteShellTabIndexProvider.notifier).state = athleteShellJogarTabIndex;
}

/// Aba Agenda — timeline unificada.
const athleteShellAgendaTabIndex = 1;

/// Aba Competir / torneios.
const athleteShellCompeteTabIndex = 3;

/// Aba Comunidade — a última, enquanto a Loja está desligada.
const athleteShellCommunityTabIndex = 4;

/// Aba Loja: ocupa o lugar da Comunidade com `appConfig/store.enabled`
/// ligado. A Comunidade continua pela Home ("Ver todos" → `/comunidade`).
const athleteShellStoreTabIndex = 4;
