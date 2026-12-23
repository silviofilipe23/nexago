import 'package:flutter/material.dart';

import '../../../domain/enrolled_album/enrolled_album_search.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_search_bar.dart';
import 'album_search_results.dart';

/// A busca do torneio inteiro, por cima da página: guarda o texto, o foco e a
/// rolagem dos resultados. Digitar refaz só os resultados.
class AlbumSearchOverlay extends StatefulWidget {
  const AlbumSearchOverlay({
    super.key,
    required this.view,
    required this.isOpen,
    required this.onClose,
    required this.onOpenPerson,
    required this.onOpenEntry,
  });

  final EnrolledAlbumView view;
  final bool isOpen;
  final VoidCallback onClose;
  final ValueChanged<String> onOpenPerson;
  final ValueChanged<EnrolledAlbumSearchEntry> onOpenEntry;

  @override
  State<AlbumSearchOverlay> createState() => _AlbumSearchOverlayState();
}

class _AlbumSearchOverlayState extends State<AlbumSearchOverlay> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _query = ValueNotifier('');

  @override
  void didUpdateWidget(AlbumSearchOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Limpa ao abrir, e não ao fechar: o resultado não troca enquanto some.
    if (widget.isOpen && !oldWidget.isOpen) {
      _text.clear();
      _query.value = '';
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    _query.dispose();
    super.dispose();
  }

  void _search(String text) {
    if (text == _query.value) return;
    _query.value = text;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Sem soltar o foco, o teclado voltaria junto com a tela.
  void _openPerson(String uid) {
    _focus.unfocus();
    widget.onOpenPerson(uid);
  }

  /// Inscrição individual também abre o perfil, com a busca ainda por baixo.
  void _openEntry(EnrolledAlbumSearchEntry entry) {
    _focus.unfocus();
    widget.onOpenEntry(entry);
  }

  @override
  Widget build(BuildContext context) {
    return AlbumSearchScaffold(
      isOpen: widget.isOpen,
      controller: _text,
      focusNode: _focus,
      onChanged: _search,
      onCancel: widget.onClose,
      // Fechada, o scaffold não monta nada: a busca nem chega a rodar.
      child: ValueListenableBuilder<String>(
        valueListenable: _query,
        builder: (context, query, _) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: AlbumSearchResults(
            result: searchEnrolledAlbum(widget.view, query),
            controller: _scroll,
            onOpenPerson: _openPerson,
            onOpenEntry: _openEntry,
          ),
        ),
      ),
    );
  }
}
