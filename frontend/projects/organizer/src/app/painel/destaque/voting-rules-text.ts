/** Texto da regra do destaque pra colar no regulamento do torneio (prêmio em dinheiro). */
export function votingRulesText(awardName: string): string {
  return (
    `Destaque da categoria (${awardName}): eleito por votação no app e no portal nexaGO. ` +
    'Vota qualquer conta nexaGO, uma vez por categoria; o voto é secreto. ' +
    'Atleta inscrito na categoria vale 3 votos nela; o público vale 1. ' +
    'Ninguém vota em si mesmo nem no parceiro. ' +
    'A votação abre quando a chave é publicada e fecha quando o placar da final é lançado. ' +
    'Contas criadas depois da abertura confirmam o celular por SMS; um voto por celular. ' +
    'Empate: vence quem tiver mais votos de atletas; depois, a melhor colocação na categoria. ' +
    'Persistindo o empate, o prêmio é dividido.'
  );
}
