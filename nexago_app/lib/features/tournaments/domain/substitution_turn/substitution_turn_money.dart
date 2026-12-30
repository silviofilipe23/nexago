import '../../../../core/formatting/app_currency_format.dart';
import 'substitution_turn_copy.dart';
import 'substitution_turn_facts.dart';
import 'substitution_turn_time.dart';

/// O que a tela diz do pagamento. `null`: nada.
SubstitutionTurnText? substitutionMoneyText(SubstitutionTurnCopy copy) {
  final facts = copy.facts;
  final fee = facts.entryFee;
  final value = fee == null ? null : formatBRL(fee);
  return switch (facts.money) {
    SubstitutionTurnMoney.silent => null,
    SubstitutionTurnMoney.paid when copy.stage.isWaiting => (
      title: value == null
          ? 'Inscrição paga, nada é cobrado de novo'
          : '$value pagos, nada é cobrado de novo',
      note: _between,
    ),
    SubstitutionTurnMoney.paid => (
      title: value == null ? 'Inscrição paga' : 'Inscrição paga, $value',
      note: 'Nada é cobrado de novo.',
    ),
    SubstitutionTurnMoney.partial => (
      title: 'Falta pagar uma parte',
      note: '$value no total da inscrição.',
    ),
    SubstitutionTurnMoney.unpaid => (
      title: 'Falta pagar a inscrição',
      note: '$value, com ou sem a troca.',
    ),
  };
}

const String _between = 'O acerto entre vocês é fora do app.';

/// A inscrição depois do aceite.
SubstitutionTurnText substitutionKeptText(SubstitutionTurnCopy copy) {
  final facts = copy.facts;
  final fee = facts.entryFee;
  final value = fee == null ? null : formatBRL(fee);
  final hold = facts.holdExpiresAt;
  final dueNote = copy.cast.leaving.isViewer
      ? 'O pagamento fica com a ${copy.cast.unit}.'
      : hold != null && !copy.isHoldOver
      ? 'Pague até ${substitutionWhenLabel(hold, copy.now)}.'
      : '$value no total.';
  return switch (facts.money) {
    SubstitutionTurnMoney.silent => (
      title: 'Inscrição mantida',
      note: 'A categoria continua a mesma.',
    ),
    SubstitutionTurnMoney.paid => (
      title: value == null
          ? 'Inscrição mantida e paga'
          : 'Inscrição mantida, $value pagos',
      note: _between,
    ),
    SubstitutionTurnMoney.partial => (
      title: 'Inscrição mantida, falta uma parte',
      note: dueNote,
    ),
    SubstitutionTurnMoney.unpaid => (
      title: 'Inscrição mantida, falta pagar',
      note: dueNote,
    ),
  };
}
