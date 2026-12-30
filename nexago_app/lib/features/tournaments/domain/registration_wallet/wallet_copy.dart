import '../../../../core/formatting/app_currency_format.dart';
import '../registration_payment_method.dart';
import 'wallet_scene.dart';

/// Quem divide a inscrição.
enum WalletKind { individual, duo, solo, team }

/// Alguém do elenco. Sem perfil carregado, [name] fica nulo: a tela fala da
/// dupla ou da equipe, e nunca inventa um nome.
class WalletPerson {
  const WalletPerson({
    required this.name,
    required this.initials,
    this.photoUrl,
    this.isMe = false,
    this.hasPaid = false,
  });

  final String? name;
  final String initials;
  final String? photoUrl;
  final bool isMe;
  final bool hasPaid;

  String? get firstName {
    final parts = (name ?? '').trim().split(RegExp(r'\s+'));
    return parts.first.isEmpty ? null : parts.first;
  }
}

/// "Bia", "Bia e Ana", "Bia, Júlia e Ana".
String walletNames(List<String> names) => names.length < 2
    ? names.join()
    : '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}';

/// Os textos que dependem de quem está na inscrição.
class WalletCopy {
  const WalletCopy({
    required this.kind,
    required this.people,
    required this.tournamentName,
    required this.categoryName,
    this.teamName,
    this.dateLabel,
    this.venue,
  });

  final WalletKind kind;
  final List<WalletPerson> people;
  final String? teamName;
  final String tournamentName;
  final String categoryName;

  /// "16–17 Jan".
  final String? dateLabel;
  final String? venue;

  bool get isTeam => kind == WalletKind.team;

  WalletPerson? get me => people.where((p) => p.isMe).firstOrNull;
  List<WalletPerson> get others =>
      people.where((p) => !p.isMe).toList(growable: false);

  /// O primeiro nome da dupla, se for conhecido.
  String? get partner =>
      kind == WalletKind.duo ? others.firstOrNull?.firstName : null;

  /// De quem é o valor grande do cartão.
  String payingFor({required bool isFull}) => switch (kind) {
    WalletKind.individual => 'Sua inscrição',
    WalletKind.solo => isFull ? 'A dupla inteira' : 'Só a sua parte',
    WalletKind.team =>
      isFull
          ? (teamName == null
                ? 'A equipe inteira'
                : 'A equipe $teamName inteira')
          : (teamName == null
                ? 'Sua parte na equipe'
                : 'Sua parte na equipe $teamName'),
    WalletKind.duo =>
      isFull
          ? (partner == null ? 'A dupla inteira' : 'Sua parte e a de $partner')
          : (partner == null
                ? 'Sua parte na dupla'
                : 'Sua parte na dupla com $partner'),
  };

  /// A mesma coisa, curta, no verso do cartão.
  String chargeTitle({required bool isFull}) => switch (kind) {
    WalletKind.individual => 'Sua inscrição',
    _ when !isFull => 'Sua parte',
    WalletKind.team => fullOption,
    _ => fullOption,
  };

  static const String shareOption = 'Minha parte';
  String get fullOption => isTeam ? 'Equipe inteira' : 'Dupla inteira';

  /// Quem fica devendo a quem, quando uma pessoa paga por todas.
  String? settlementNote({required bool isFull, required int shareCents}) {
    switch (kind) {
      case WalletKind.individual:
        return null;
      case WalletKind.solo:
        return isFull
            ? 'Quem entrar depois não paga'
            : 'Quem entrar depois paga ${formatBRLFromCents(shareCents)}';
      case WalletKind.team:
        return isFull ? 'As outras partes vocês acertam fora do app' : null;
      case WalletKind.duo:
        if (!isFull) return null;
        return partner == null
            ? 'A outra parte vocês acertam fora do app'
            : 'A parte de $partner vocês acertam fora do app';
    }
  }

  /// Quem já pagou, no lugar da escolha de quanto.
  String alreadyPaid(int shareCents) {
    final paid = others.where((p) => p.hasPaid).toList();
    final amount = formatBRLFromCents(shareCents);
    if (paid.length == 1) {
      final name = paid.single.firstName;
      if (name != null) return '$name já pagou $amount';
      return isTeam ? 'Uma parte já foi paga' : 'A outra parte já foi paga';
    }
    return paid.isEmpty
        ? 'Uma parte já foi paga'
        : '${paid.length} partes já foram pagas';
  }

  String get onlyYouLeft => others.where((p) => !p.hasPaid).isEmpty
      ? 'Falta só você para confirmar.'
      : 'A inteira não dá mais para pagar.';

  /// "Bia e Mari".
  String? get pairLabel {
    if (isTeam) return teamName;
    final names = [
      others.firstOrNull?.firstName,
      me?.firstName,
    ].whereType<String>().toList();
    return names.length < 2 ? null : walletNames(names);
  }

  List<WalletPerson> get _missing =>
      others.where((p) => !p.hasPaid).toList(growable: false);

  String paidTitle({required bool isWholePaid}) =>
      kind == WalletKind.solo ? 'Sua vaga está paga' : 'Sua parte está paga';

  /// [openSlots] são lugares da equipe que ainda não têm ninguém.
  String paidBody({
    required bool isWholePaid,
    required int shareCents,
    int openSlots = 0,
  }) {
    final amount = formatBRLFromCents(shareCents);
    if (kind == WalletKind.solo) {
      return isWholePaid
          ? 'A vaga não vence mais e quem entrar com você não paga. Falta '
                'escolher a dupla para confirmar a inscrição.'
          : 'A vaga não vence mais. Falta escolher a dupla e pagar os outros '
                '$amount.';
    }
    final names = _missing.map((p) => p.firstName).whereType<String>().toList();
    if (openSlots > 0 || names.length != _missing.length || names.isEmpty) {
      return isTeam
          ? 'A inscrição confirma quando toda a equipe pagar a sua parte.'
          : 'A inscrição confirma quando sua dupla pagar $amount. Até lá, a '
                'vaga é de vocês.';
    }
    return names.length == 1
        ? 'A inscrição confirma quando ${names.single} pagar $amount. Até lá, '
              'a vaga é de vocês.'
        : 'A inscrição confirma quando ${walletNames(names)} pagarem $amount '
              'cada.';
  }

  String get paidAction {
    if (kind == WalletKind.solo) return 'Convidar dupla';
    if (isTeam) return 'Chamar a equipe para pagar';
    return 'Chamar ${partner ?? 'sua dupla'} para pagar';
  }

  static const String confirmedTitle = 'Inscrição confirmada';

  String get confirmedBody {
    final who = pairLabel;
    final details = [
      who == null
          ? categoryName
          : '$who ${_isFeminine(categoryName) ? 'na' : 'no'} $categoryName',
      ?dateLabel,
      if (venue case final venue?) '${_isFeminine(venue) ? 'na' : 'em'} $venue',
    ].join(', ');
    return '$details.';
  }

  /// "na Dupla Mista", "na Arena Areia Viva".
  static bool _isFeminine(String name) => const {
    'dupla',
    'arena',
    'praia',
  }.contains(name.trim().split(RegExp(r'\s+')).first.toLowerCase());

  static const String expiredTitle = 'Prazo da vaga encerrado';
  static const String expiredBody =
      'Sua vaga foi liberada. Se ainda houver lugar na categoria, você pode '
      'se inscrever de novo.';
  static const String cancelledTitle = 'Reserva cancelada';
  static const String cancelledBody =
      'Nada foi cobrado. A vaga voltou para a categoria.';

  static const String chargeLapsed =
      'O código Pix venceu. Gere outro para pagar.';
  static const String checkoutLapsed =
      'O pagamento com cartão venceu. Abra outro para pagar.';

  /// O recado de quem manda o código para outra pessoa pagar.
  String codeMessage({required int totalCents, required String code}) =>
      'Pix da inscrição no $tournamentName\n'
      '$categoryName\n'
      'Valor: ${formatBRLFromCents(totalCents)}\n\n'
      'Pix Copia e Cola:\n$code';

  /// O recado para quem ainda falta pagar.
  String callMessage({required int shareCents, required String link}) =>
      'Minha parte na inscrição do $tournamentName já está paga. '
      '${isTeam ? 'Falta a sua' : 'Agora falta a sua'}: '
      '${formatBRLFromCents(shareCents)}.\n'
      '$categoryName\n\n'
      'Pague pelo app:\n$link';
}

/// O texto do botão que abre a cobrança.
String walletPayLabel(WalletCard card, {required int totalCents}) =>
    switch (card) {
      WalletCard.free => 'Confirmar grátis',
      WalletCard.pix => 'Gerar Pix de ${formatBRLFromCents(totalCents)}',
      WalletCard.card => 'Pagar ${formatBRLFromCents(totalCents)} no cartão',
    };

String walletGeneratingLabel(WalletCard card) => switch (card) {
  WalletCard.free => 'Confirmando',
  WalletCard.pix => 'Gerando o Pix',
  WalletCard.card => 'Abrindo o pagamento',
};

String walletCardName(WalletCard card) => switch (card) {
  WalletCard.free => 'NexaSquad',
  WalletCard.pix => 'Pix',
  WalletCard.card => 'Cartão de crédito',
};

/// O que o cartão da frente diz que fazer com ele.
String walletSwipeHint(
  WalletCard card, {
  required bool isPastPay,
  required bool isPastSwap,
  required bool canSwipe,
}) {
  if (isPastPay) {
    return card == WalletCard.free
        ? 'Solte para confirmar'
        : 'Solte para pagar';
  }
  if (isPastSwap) return 'Solte para trocar';
  return switch (card) {
    WalletCard.card => 'À vista',
    _ when !canSwipe => '',
    WalletCard.pix => 'Deslize para pagar',
    WalletCard.free => 'Deslize para confirmar',
  };
}

/// O que resta do documento na etiqueta: "789-09" (CPF) ou "0001-95" (CNPJ).
String walletDocumentTail(String digits) {
  const check = 2;
  const cpf = 11;
  if (digits.length < cpf) return '';
  final body = digits.length == cpf ? 3 : 4;
  final cut = digits.length - check;
  return '${digits.substring(cut - body, cut)}-${digits.substring(cut)}';
}

/// Só o meio aceito, dito no lugar da comparação entre os dois.
String? walletMethodNote(
  RegistrationPaymentMethod method, {
  required bool isOnlyMethod,
  required bool cardHasFee,
}) {
  if (method == RegistrationPaymentMethod.card) return null;
  if (isOnlyMethod) return 'Este torneio recebe só por Pix';
  return cardHasFee ? 'Sem taxas do cartão' : null;
}
