import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../../core/profiles/app_user_profile.dart';
import '../../../data/partner_search_service.dart';

/// A busca como a tela a vê num instante.
@immutable
class PartnerSeatSearchState {
  const PartnerSeatSearchState({
    this.text = '',
    this.answered,
    this.results = const [],
    this.isLoading = false,
    this.hasFailed = false,
  });

  final String text;

  /// O termo a que [results] responde; `null` sem resposta nenhuma.
  final String? answered;
  final List<AppUserProfile> results;

  /// Desde a tecla até a resposta, com a espera no meio: nesse tempo ninguém
  /// pode ler "nenhum atleta encontrado".
  final bool isLoading;
  final bool hasFailed;

  bool get isActive => answered != null || isLoading || hasFailed;
}

/// Busca atletas enquanto se digita: espera a pausa, ignora resposta velha e
/// não vai ao servidor abaixo do mínimo de letras.
class PartnerSeatSearch extends ValueNotifier<PartnerSeatSearchState> {
  PartnerSeatSearch(this._find) : super(const PartnerSeatSearchState());

  final Future<List<AppUserProfile>> Function(String query) _find;

  static const Duration debounce = Duration(milliseconds: 350);

  Timer? _pause;

  /// Só a última pergunta pode responder.
  int _turn = 0;
  bool _isDisposed = false;

  void type(String text) {
    if (text == value.text) return;
    _pause?.cancel();
    _turn++;
    final query = text.trim();
    if (!isPartnerQueryLongEnough(query)) {
      value = PartnerSeatSearchState(text: text);
      return;
    }
    if (query == value.answered) {
      value = PartnerSeatSearchState(
        text: text,
        answered: value.answered,
        results: value.results,
      );
      return;
    }
    value = PartnerSeatSearchState(
      text: text,
      answered: value.answered,
      results: value.results,
      isLoading: true,
    );
    _pause = Timer(debounce, () => _ask(query));
  }

  void retry() => _ask(value.text.trim());

  Future<void> _ask(String query) async {
    final turn = ++_turn;
    final text = value.text;
    value = PartnerSeatSearchState(
      text: text,
      answered: value.answered,
      results: value.results,
      isLoading: true,
    );
    try {
      final results = await _find(query);
      if (_isStale(turn)) return;
      value = PartnerSeatSearchState(
        text: text,
        answered: query,
        results: results,
      );
    } catch (_) {
      if (_isStale(turn)) return;
      value = PartnerSeatSearchState(text: text, hasFailed: true);
    }
  }

  bool _isStale(int turn) => _isDisposed || turn != _turn;

  @override
  void dispose() {
    _isDisposed = true;
    _pause?.cancel();
    super.dispose();
  }
}
