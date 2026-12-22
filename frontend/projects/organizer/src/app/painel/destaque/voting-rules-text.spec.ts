import { votingRulesText } from './voting-rules-text';

describe('votingRulesText', () => {
  it('devolve o texto do regulamento com o nome do prêmio', () => {
    expect(votingRulesText('Melhor jogador da competição')).toBe(
      'Destaque da categoria (Melhor jogador da competição): eleito por votação no app e no portal nexaGO. Vota qualquer conta nexaGO, uma vez por categoria; o voto é secreto. Atleta inscrito na categoria vale 3 votos nela; o público vale 1. Ninguém vota em si mesmo nem no parceiro. A votação abre quando a chave é publicada e fecha quando o placar da final é lançado. Contas criadas depois da abertura confirmam o celular por SMS; um voto por celular. Empate: vence quem tiver mais votos de atletas; depois, a melhor colocação na categoria. Persistindo o empate, o prêmio é dividido.',
    );
  });

  it('usa o nome do prêmio que o organizador escolheu', () => {
    expect(votingRulesText('Craque da Areia')).toContain('Destaque da categoria (Craque da Areia):');
  });
});
