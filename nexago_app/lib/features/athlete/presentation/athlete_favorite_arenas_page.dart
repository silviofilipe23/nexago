import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/toast/app_toast_controller.dart';
import '../../arenas/domain/arena_list_item.dart';
import '../../arenas/domain/arena_search_providers.dart';
import '../../arenas/domain/arenas_providers.dart';
import '../../arenas/domain/slots_page_logic.dart';
import '../../arenas/presentation/arena_booking_navigation.dart';
import '../data/favorites_service.dart';
import '../domain/favorite_arenas/favorite_arena_card_view.dart';
import '../domain/favorites_providers.dart';
import 'favorite_arenas/favorite_arenas_header.dart';
import 'favorite_arenas/favorite_arenas_pile.dart';

/// Arenas favoritas do atleta (desenho "Carteira"): uma pilha de cartões em
/// que um abre no lugar. Com [slotFilters] (vinda da busca) cada cartão mostra
/// o próximo horário e a primeira arena com vaga já chega aberta.
class AthleteFavoriteArenasPage extends ConsumerStatefulWidget {
  const AthleteFavoriteArenasPage({super.key, this.slotFilters});

  final ArenaSearchSlotFilters? slotFilters;

  @override
  ConsumerState<AthleteFavoriteArenasPage> createState() =>
      _AthleteFavoriteArenasPageState();
}

class _AthleteFavoriteArenasPageState
    extends ConsumerState<AthleteFavoriteArenasPage> {
  static const Duration _undoDuration = Duration(seconds: 5);

  /// Altura do aviso com o respiro: a pilha sobe para ele não cobrir o pé.
  static const double _undoLift = 88;

  /// Removidas aqui e que o Firestore ainda não tirou da lista.
  final Set<String> _removedIds = <String>{};

  String? _openId;

  /// O atleta (ou a primeira vaga) já decidiu o que está aberto. Daí em diante
  /// horário que chega atrasado não abre cartão sozinho.
  bool _settled = false;

  /// A ação do último "Desfazer"; o aviso está na tela enquanto ela está na
  /// fila de avisos.
  AppToastAction? _undo;
  bool _undoVisible = false;

  final AppToastController _toasts = AppToastController.instance;

  @override
  void initState() {
    super.initState();
    _toasts.addListener(_syncUndo);
  }

  @override
  void dispose() {
    _toasts.removeListener(_syncUndo);
    super.dispose();
  }

  void _syncUndo() {
    final visible = _undoToastId() != null;
    if (visible != _undoVisible && mounted) {
      setState(() => _undoVisible = visible);
    }
  }

  int? _undoToastId() {
    final undo = _undo;
    if (undo == null) return null;
    for (final toast in _toasts.stack) {
      if (identical(toast.action, undo)) return toast.id;
    }
    return null;
  }

  void _open(String arenaId) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _openId = arenaId;
      _settled = true;
    });
  }

  void _close() => setState(() {
        _openId = null;
        _settled = true;
      });

  /// Tira o cartão na hora e oferece "Desfazer"; se a gravação falhar, ele
  /// volta.
  Future<void> _remove(ArenaListItem arena) async {
    final userId = ref.read(authProvider).valueOrNull?.uid;
    if (userId == null || userId.isEmpty) {
      showAppSnackBar(context, 'Faça login para favoritar arenas.',
          isError: true);
      return;
    }
    if (!_removedIds.add(arena.id)) return;
    unawaited(HapticFeedback.lightImpact());
    setState(() {
      _openId = null;
      _settled = true;
    });

    final service = ref.read(favoritesServiceProvider);
    // O aviso sobrevive à tela: "Desfazer" precisa funcionar depois do voltar.
    final host = Navigator.of(context, rootNavigator: true).context;
    final undo = AppToastAction(
      label: 'Desfazer',
      onPressed: () => unawaited(
        _restore(host, userId: userId, arenaId: arena.id, service: service),
      ),
    );
    _undo = undo;
    showAppSnackBar(
      context,
      'Removida das favoritas',
      duration: _undoDuration,
      action: undo,
    );

    try {
      await service.toggleFavoriteArena(
        userId: userId,
        arenaId: arena.id,
        isFavorite: true,
      );
    } catch (_) {
      if (identical(_undo, undo)) {
        final toastId = _undoToastId();
        if (toastId != null) _toasts.dismiss(toastId);
      }
      if (mounted) setState(() => _removedIds.remove(arena.id));
      if (host.mounted) _showFailure(host);
    }
  }

  Future<void> _restore(
    BuildContext host, {
    required String userId,
    required String arenaId,
    required FavoritesService service,
  }) async {
    if (mounted) {
      setState(() {
        _removedIds.remove(arenaId);
        _openId = arenaId;
        _settled = true;
      });
    }
    try {
      await service.toggleFavoriteArena(
        userId: userId,
        arenaId: arenaId,
        isFavorite: false,
      );
    } catch (_) {
      if (host.mounted) _showFailure(host);
    }
  }

  void _showFailure(BuildContext host) => showAppSnackBar(
        host,
        'Não foi possível atualizar favoritos agora.',
        isError: true,
      );

  void _handleBack() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    openDiscoverReservarTab(context, ref: ref);
  }

  void _reserve(FavoriteArenaCardView card) {
    final slot = card.slot;
    if (slot == null) return;
    openArenaBookingSlots(
      context,
      arena: card.arena,
      slot: slot,
      date: slotDayOnly(widget.slotFilters?.date ?? slot.date),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Mantém a sessão carregada para o toque no coração.
    ref.watch(authProvider);
    ref.listen(favoriteArenasProvider, (_, next) {
      // O Firestore alcançou a tela: daqui em diante vale a lista dele.
      final arenas = next.valueOrNull;
      if (arenas == null) return;
      final ids = {for (final arena in arenas) arena.id};
      _removedIds.removeWhere((id) => !ids.contains(id));
    });
    final favoritesAsync = ref.watch(favoriteArenasProvider);
    final slotFilters = widget.slotFilters;
    final results = slotFilters == null
        ? null
        : ref.watch(arenaSearchResultsProvider(slotFilters)).valueOrNull;

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: favoritesAsync.when(
        loading: () => _status(
          const AppLoadingView(message: 'Carregando favoritas...'),
        ),
        error: (e, _) => _status(
          AppErrorView(
            title: 'Não foi possível carregar',
            message: e.toString().replaceFirst('Exception: ', ''),
            onRetry: () {
              ref.invalidate(favoriteArenaIdsProvider);
              ref.invalidate(partnerArenasStreamProvider);
            },
          ),
        ),
        data: (arenas) => _pile(arenas, results),
      ),
    );
  }

  /// Carregando ou erro, com o cabeçalho no lugar.
  Widget _status(Widget child) => SafeArea(
        top: false,
        child: NexaReadableInset(
          builder: (_, inset) => Column(
            children: [
              FavoriteArenasHeader(onBack: _handleBack, inset: inset),
              Expanded(child: child),
            ],
          ),
        ),
      );

  Widget _pile(
    List<ArenaListItem> arenas,
    List<ArenaSearchResult>? results,
  ) {
    final filters = widget.slotFilters;
    final resultOf = {
      for (final result in results ?? const <ArenaSearchResult>[])
        result.arena.id: result,
    };
    final cards = [
      for (final arena in arenas)
        if (!_removedIds.contains(arena.id))
          FavoriteArenaCardView.from(
            arena,
            result: resultOf[arena.id],
          ),
    ];
    // A busca de horários pode chegar depois da lista. A primeira vaga abre
    // uma vez só: se ela for ocupada com a tela aberta, o cartão não troca.
    if (!_settled) {
      _openId = initialOpenFavoriteArena(cards);
      _settled = _openId != null;
    }
    return FavoriteArenasPile(
      cards: cards,
      openId: _openId,
      footLift: _undoVisible ? _undoLift : 0,
      search: filters == null
          ? null
          : favoriteArenasSearchLabel(filters, today: DateTime.now()),
      onOpen: _open,
      onClose: _close,
      onRemove: (card) => _remove(card.arena),
      onOpenArena: (card) => openArenaDetail(context, card.arena),
      onReserve: _reserve,
      onSearch: _handleBack,
      onBack: _handleBack,
    );
  }
}
