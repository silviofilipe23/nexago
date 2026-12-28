import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/athlete_shell_providers.dart';
import '../arena_list_page.dart';
import 'jogar_hub_page.dart';

/// Aba Jogar: o hub com as portas e, atrás de "Reservar quadra", o mapa de
/// arenas. As duas vistas ficam na aba (sem rota empilhada) para os atalhos
/// "Reservar" de fora caírem direto no mapa com a barra de abas à vista.
///
/// O mapa só é montado na primeira visita: é uma view nativa pesada e muita
/// gente abre a aba para outra coisa. Depois fica vivo, e voltar a ele não
/// recarrega busca nem câmera.
class JogarTabPage extends ConsumerStatefulWidget {
  const JogarTabPage({super.key});

  @override
  ConsumerState<JogarTabPage> createState() => _JogarTabPageState();
}

class _JogarTabPageState extends ConsumerState<JogarTabPage> {
  bool _courtsVisited = false;

  void _backToHub() =>
      ref.read(jogarTabViewProvider.notifier).state = JogarTabView.hub;

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(jogarTabViewProvider);
    final showingCourts = view == JogarTabView.courts;
    _courtsVisited = _courtsVisited || showingCourts;
    final isCurrentTab =
        ref.watch(athleteShellTabIndexProvider) == athleteShellJogarTabIndex;

    // O voltar do Android, com o mapa à vista, volta ao hub em vez de fechar
    // o app. Nas outras abas a aba Jogar não segura o voltar.
    return PopScope(
      canPop: !(isCurrentTab && showingCourts),
      onPopInvokedWithResult: (didPop, _) {
        // O aviso chega a todas as abas: só age quem segurou o voltar.
        if (!didPop && isCurrentTab && showingCourts) _backToHub();
      },
      child: IndexedStack(
        index: showingCourts ? 1 : 0,
        children: [
          const JogarHubPage(),
          if (_courtsVisited)
            ArenaListPage(onBack: _backToHub)
          else
            const SizedBox.shrink(),
        ],
      ),
    );
  }
}
