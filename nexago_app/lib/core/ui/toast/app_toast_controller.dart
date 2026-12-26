import 'package:flutter/foundation.dart';

import 'app_toast.dart';

/// Fila dos avisos do app (desenho "Doca"): até [maxStack] cartões, o mais
/// novo na frente, e uma cápsula à parte para o aviso curto.
///
/// Só guarda estado. O relógio de cada aviso mora no `AppToastHost`, que é
/// quem tem ticker: sem host montado nada expira, e por isso o
/// `showAppSnackBar` cai no snackbar antigo quando [hasHost] é falso.
class AppToastController extends ChangeNotifier {
  AppToastController();

  /// Instância do app. Testes podem criar a própria.
  static final AppToastController instance = AppToastController();

  static const int maxStack = 3;

  static const Duration compactDuration = Duration(seconds: 3);
  static const Duration plainDuration = Duration(seconds: 5);
  static const Duration actionDuration = Duration(seconds: 8);

  int _nextId = 1;
  int _hosts = 0;
  List<AppToast> _stack = const [];
  AppToast? _pill;
  bool _expanded = false;
  final Set<int> _held = <int>{};
  final Set<int> _busy = <int>{};

  /// Cartões visíveis, o mais novo primeiro.
  List<AppToast> get stack => _stack;

  /// Aviso curto em cápsula, se houver.
  AppToast? get pill => _pill;

  /// Pilha aberta (todos os cartões legíveis) em vez de colapsada.
  bool get expanded => _expanded;

  bool get hasHost => _hosts > 0;

  bool get isEmpty => _stack.isEmpty && _pill == null;

  void attachHost() => _hosts++;

  void detachHost() {
    if (_hosts > 0) _hosts--;
    if (_hosts > 0 || isEmpty) return;
    // Sem host ninguém conta o tempo: não deixa aviso parado na fila. Sem
    // notificar, porque isto roda no `dispose` do host.
    _stack = const [];
    _pill = null;
    _held.clear();
    _busy.clear();
    _expanded = false;
  }

  /// Mostra um aviso e devolve o id dele. Pedir de novo um aviso que já está
  /// na tela leva o existente para a frente e recomeça o tempo.
  int show({
    required String title,
    AppToastTone tone = AppToastTone.info,
    String? body,
    AppToastAction? action,
    Duration? duration,
  }) {
    final trimmedBody = (body == null || body.trim().isEmpty) ? null : body;
    final draft = AppToast(
      id: _nextId,
      tone: tone,
      title: title,
      body: trimmedBody,
      action: action,
      duration: Duration.zero,
    );
    final resolved = duration ??
        (draft.isCompact
            ? compactDuration
            : action != null
                ? actionDuration
                : plainDuration);

    if (draft.isCompact) {
      final current = _pill;
      if (current != null && current.sameContentAs(draft)) {
        _pill = current.restarted(duration: resolved);
      } else {
        if (current != null) _forget(current.id);
        _pill = _withDuration(draft, resolved);
        _nextId++;
      }
      notifyListeners();
      return _pill!.id;
    }

    final existing = _stack.indexWhere((t) => t.sameContentAs(draft));
    final AppToast entry;
    if (existing >= 0) {
      entry = _stack[existing].restarted(action: action, duration: resolved);
      _busy.remove(entry.id);
    } else {
      entry = _withDuration(draft, resolved);
      _nextId++;
    }
    final next = <AppToast>[
      entry,
      for (final t in _stack)
        if (t.id != entry.id) t,
    ];
    for (final dropped in next.skip(maxStack)) {
      _forget(dropped.id);
    }
    _stack = List.unmodifiable(next.take(maxStack));
    _syncExpanded();
    notifyListeners();
    return entry.id;
  }

  void dismiss(int id) {
    if (_pill?.id == id) {
      _pill = null;
    } else if (_stack.any((t) => t.id == id)) {
      _stack = List.unmodifiable(_stack.where((t) => t.id != id));
    } else {
      return;
    }
    _forget(id);
    _syncExpanded();
    notifyListeners();
  }

  void dismissAll() {
    if (isEmpty) return;
    _stack = const [];
    _pill = null;
    _held.clear();
    _busy.clear();
    _expanded = false;
    notifyListeners();
  }

  void toggleExpanded() => setExpanded(!_expanded);

  void setExpanded(bool value) {
    final next = value && _stack.length > 1;
    if (next == _expanded) return;
    _expanded = next;
    notifyListeners();
  }

  /// Dedo em cima do aviso: o tempo para até soltar.
  void hold(int id) {
    if (!_contains(id)) return;
    if (_held.add(id)) notifyListeners();
  }

  void release(int id) {
    if (_held.remove(id)) notifyListeners();
  }

  /// Ação assíncrona em andamento: o aviso espera o resultado.
  void setBusy(int id, bool busy) {
    if (busy && !_contains(id)) return;
    final changed = busy ? _busy.add(id) : _busy.remove(id);
    if (changed) notifyListeners();
  }

  bool isBusy(int id) => _busy.contains(id);

  /// O tempo do aviso corre? Só o cartão da frente conta tempo, e só com a
  /// pilha fechada, sem dedo em cima e sem ação em andamento.
  bool isRunning(int id) {
    if (_held.contains(id) || _busy.contains(id)) return false;
    if (_pill?.id == id) return true;
    return !_expanded && _stack.isNotEmpty && _stack.first.id == id;
  }

  bool _contains(int id) => _pill?.id == id || _stack.any((t) => t.id == id);

  AppToast _withDuration(AppToast t, Duration d) => AppToast(
        id: t.id,
        tone: t.tone,
        title: t.title,
        body: t.body,
        action: t.action,
        duration: d,
      );

  void _forget(int id) {
    _held.remove(id);
    _busy.remove(id);
  }

  void _syncExpanded() {
    if (_stack.length < 2) _expanded = false;
  }
}
