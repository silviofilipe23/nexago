import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../squad/application/squad_providers.dart';
import '../../../squad/domain/squad_models.dart';
import '../../../squad/domain/squad_repository.dart';
import '../../../squad/domain/squad_rules.dart';
import 'registration_wallet_page.dart';

/// O código de embaixador na carteira: a mesma conferência do `SquadCodeField`
/// (reserva e clubinho seguem com ele), só que fora da folha. A indicação por
/// link e o benefício do próprio embaixador valem com a folha fechada.
///
/// A cobrança confere tudo de novo: código digitado e não aplicado segue para
/// ela, que recusa com mensagem se não existir.
mixin RegistrationWalletSquad on ConsumerState<RegistrationWalletPage> {
  final squadCodeController = TextEditingController();

  SquadCodeCheck _applied = SquadCodeCheck.none;
  SquadCodeCheck _link = SquadCodeCheck.none;
  SquadOwnPerk? ownPerk;
  bool isCheckingCode = false;
  String? codeError;
  List<String> _athleteUids = const [];

  /// Indicação do NexaSquad vigente (código aplicado ou link/QR).
  SquadCodeCheck get squad => _applied.code != null ? _applied : _link;

  bool get hasAppliedCode => _applied.code != null;

  /// Digitado e ainda não conferido.
  String get draftCode =>
      hasAppliedCode ? '' : normalizeSquadCode(squadCodeController.text);

  /// Indicação que vale para a prévia. Código digitado e não aplicado é
  /// conferido só na cobrança — e ele vence o link —, então até lá não há
  /// desconto a prever.
  SquadCodeCheck get squadPreview =>
      squad.origin != 'code' && squadCodeController.text.trim().isNotEmpty
      ? SquadCodeCheck.none
      : squad;

  /// Código que vai na cobrança: o aplicado ou, sem ele, o que foi digitado
  /// (a cobrança confere). Vazio = a indicação por link, se houver, vale
  /// sozinha.
  String get squadCodeForCharge =>
      squad.origin == 'code' ? (squad.code ?? '') : squadCodeController.text;

  void startSquad() {
    squadCodeController.addListener(_onSquadCodeChanged);
    _loadLinkReferral();
  }

  void disposeSquad() {
    squadCodeController
      ..removeListener(_onSquadCodeChanged)
      ..dispose();
  }

  /// Digitar (ou apagar) um código muda a prévia do desconto.
  void _onSquadCodeChanged() {
    if (mounted) setState(() => codeError = null);
  }

  /// A inscrição pode chegar depois do primeiro frame (rota aberta direto):
  /// a consulta com `athleteUids` vazio não pega a autoindicação do parceiro.
  void onSquadAthletes(List<String> athleteUids) {
    if (listEquals(athleteUids, _athleteUids)) return;
    _athleteUids = List.unmodifiable(athleteUids);
    _loadLinkReferral();
  }

  /// Indicação por link/QR guardada na conta: uma consulta por checkout (e de
  /// novo quando os atletas da inscrição chegam).
  Future<void> _loadLinkReferral() async {
    if (widget.args.registrationId.isEmpty) return;
    try {
      final check = await _check('');
      if (!mounted) return;
      setState(() {
        ownPerk = check.ownPerk;
        _link = check.viaLink ? check : SquadCodeCheck.none;
      });
    } catch (_) {
      // Melhor esforço: sem a consulta, o checkout segue como antes.
    }
  }

  Future<SquadCodeCheck> _check(String code) => ref
      .read(squadRepositoryProvider)
      .checkCode(
        code: code,
        athleteUids: _athleteUids,
        registrationId: widget.args.registrationId,
        purpose: 'registration',
      );

  /// `true` quando o código foi aceito.
  Future<bool> applyCode() async {
    final code = normalizeSquadCode(squadCodeController.text);
    if (code.isEmpty || isCheckingCode) return false;
    setState(() {
      isCheckingCode = true;
      codeError = null;
    });
    try {
      final check = await _check(code);
      if (!mounted) return false;
      setState(() {
        isCheckingCode = false;
        _applied = check;
        ownPerk = check.ownPerk;
      });
      return true;
    } on SquadException catch (e) {
      if (!mounted) return false;
      setState(() {
        isCheckingCode = false;
        codeError = e.message;
      });
    } catch (_) {
      if (!mounted) return false;
      setState(() {
        isCheckingCode = false;
        codeError =
            'Não foi possível conferir o código agora. Ele será conferido ao '
            'gerar a cobrança.';
      });
    }
    return false;
  }

  /// Volta para a indicação por link, se houver.
  void removeCode() {
    squadCodeController.clear();
    setState(() {
      _applied = SquadCodeCheck.none;
      codeError = null;
    });
  }
}
