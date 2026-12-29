import 'tournament_discovery_models.dart';

/// Textos do passo 3 (condições da inscrição) por variante.
///
/// Puro de propósito: as variantes (dupla obrigatória, dupla com reserva solo,
/// equipe trio+, individual, convite recebido) são regra de produto, e regra
/// testada em módulo puro não some quando alguém mexe no layout.
class RegistrationTermsCopy {
  const RegistrationTermsCopy({
    required this.eyebrow,
    required this.title,
    required this.ctaLabel,
    required this.ctaHint,
    required this.guarantee,
    required this.allowsSolo,
    this.body,
    this.secondaryLabel,
    this.registersDirectly = false,
    this.isInvite = false,
  });

  final String eyebrow;
  final String title;

  /// `null` quando o título e os botões já dizem tudo.
  final String? body;
  final String ctaLabel;

  /// O que acontece depois do botão principal.
  final String ctaHint;

  /// A promessa no pé da vaga: quando se cobra ou, na individual, quando ela
  /// fica reservada.
  final String guarantee;

  /// A categoria aceita guardar a vaga sem parceiro definido.
  final bool allowsSolo;

  /// Rótulo da ação secundária (`null` = sem ação secundária).
  final String? secondaryLabel;

  /// Categoria individual: o botão principal JÁ inscreve (não há parceiro).
  final bool registersDirectly;

  /// Variante de convite recebido: o botão principal abre o convite.
  final bool isInvite;

  /// [guarantee] fala de cobrança (ganha o cadeado).
  bool get guardsMoney => !registersDirectly;
}

const _pairGuarantee = 'Nada é cobrado enquanto a dupla não estiver formada';
const _teamGuarantee = 'Nada é cobrado enquanto o elenco não estiver completo';
const _pairHint = 'Convide agora e pague após o aceite';
const _inviteHint = 'Abre o convite para você responder';

/// O que "Guardar minha vaga" faz. [closesLabel] é o fim das inscrições;
/// `null` sem prazo, ou quando ele já passou.
String registrationTermsSoloHint(String? closesLabel) => closesLabel == null
    ? 'Convide depois, com as inscrições abertas'
    : 'Convide depois, até $closesLabel';

/// A regra do nível, ao tocar no próprio lugar. Sem nível conhecido, ou com um
/// que não cabe, ela diz o que falta em vez de confirmar.
String registrationTermsLevelRule(
  String categoryName, {
  required bool fitsCategory,
}) => fitsCategory
    ? 'Nível compatível com $categoryName'
    : 'O nível precisa caber na categoria $categoryName';

RegistrationTermsCopy registrationTermsCopy({
  required TournamentCategoryOffer category,
  required bool requireFormedPair,
  required bool hasReceivedInvite,
  String? inviterName,

  /// O convite RECEBIDO é de equipe (`TournamentPartnerInvite.isTeamInvite`).
  /// Checado ANTES de `category.teamSize` no ramo de convite porque é o
  /// convite — não a categoria — quem diz se é elenco: uma categoria sem
  /// `teamSize` preenchido (dado legado/ausente) ainda pode ter um convite
  /// de equipe válido.
  bool isTeamInvite = false,
}) {
  if (hasReceivedInvite) {
    final who = (inviterName ?? '').trim();
    if (isTeamInvite) {
      return RegistrationTermsCopy(
        eyebrow: 'CONVITE RECEBIDO',
        title: who.isEmpty
            ? 'Você foi convidado para este elenco'
            : '$who te chamou para o elenco',
        body:
            'Ao aceitar, você entra no elenco e a vaga fica reservada — o '
            'pagamento abre em seguida.',
        ctaLabel: 'Aceitar convite',
        ctaHint: _inviteHint,
        guarantee: _teamGuarantee,
        allowsSolo: false,
        isInvite: true,
      );
    }
    return RegistrationTermsCopy(
      eyebrow: 'CONVITE RECEBIDO',
      title: who.isEmpty
          ? 'Você foi convidado para esta categoria'
          : '$who quer jogar com você',
      body:
          'Ao aceitar, vocês ficam com a vaga reservada e o pagamento abre '
          'em seguida.',
      ctaLabel: 'Aceitar convite',
      ctaHint: _inviteHint,
      guarantee: _pairGuarantee,
      allowsSolo: false,
      isInvite: true,
    );
  }

  final teamSize = category.teamSize;
  // Individual vem antes de "dupla obrigatória": não existe parceiro, então a
  // regra do torneio de exigir dupla formada não se aplica (o servidor também
  // a ignora — multiesporte fase 4).
  if (teamSize == 1) {
    return const RegistrationTermsCopy(
      eyebrow: 'INDIVIDUAL',
      title: 'Esta categoria é individual',
      ctaLabel: 'Fazer minha inscrição',
      ctaHint: 'Reserva a vaga e abre o pagamento',
      guarantee: 'A vaga fica reservada assim que você se inscreve',
      allowsSolo: false,
      registersDirectly: true,
    );
  }
  if (teamSize != null && teamSize > 2) {
    return RegistrationTermsCopy(
      eyebrow: 'EQUIPE',
      title: 'Esta categoria é disputada em equipe de $teamSize',
      body:
          'Você monta o elenco e convida os integrantes. A inscrição fecha '
          'quando o elenco estiver completo.',
      ctaLabel: 'Montar meu elenco',
      ctaHint: 'Convide agora e pague depois',
      guarantee: _teamGuarantee,
      allowsSolo: false,
    );
  }

  if (requireFormedPair) {
    return const RegistrationTermsCopy(
      eyebrow: 'DUPLA OBRIGATÓRIA',
      title: 'Este torneio só aceita inscrição com dupla',
      body: 'O organizador não abre vaga individual nesta categoria.',
      ctaLabel: 'Definir meu parceiro',
      ctaHint: _pairHint,
      guarantee: _pairGuarantee,
      allowsSolo: false,
    );
  }

  return const RegistrationTermsCopy(
    eyebrow: 'DUPLA',
    title: 'Escolha com quem você joga',
    ctaLabel: 'Escolher meu parceiro',
    ctaHint: _pairHint,
    guarantee: _pairGuarantee,
    allowsSolo: true,
    secondaryLabel: 'Guardar minha vaga sem parceiro',
  );
}
