/** Textos da tela de inscrições. No Rei/Rainha da Praia a inscrição é de UMA atleta, então nada
 *  ali pode falar de dupla ou equipe; nas outras modalidades o texto é o de sempre. */
export interface InscricoesWords {
  title: string;
  searchPlaceholder: string;
  searchLabel: string;
  listHead: string;
  csvHead: string;
  emptyTitle: string;
  emptyHint: string;
  notFoundHint: string;
  count(total: number): string;
}

const TEAMS: InscricoesWords = {
  title: 'Inscrições',
  searchPlaceholder: 'Buscar dupla, atleta, e-mail ou categoria',
  searchLabel: 'Buscar inscrição por dupla, atleta ou categoria',
  listHead: 'Atleta / equipe',
  csvHead: 'Dupla',
  emptyTitle: 'Nenhuma inscrição ainda',
  emptyHint: 'Assim que alguém se inscrever, a dupla aparece aqui.',
  notFoundHint: 'Busque pela dupla, pelo atleta (nome, apelido ou e-mail) ou pela categoria.',
  count: (total) => `${total} ${total === 1 ? 'inscrição' : 'inscrições'}`,
};

const ATHLETES: InscricoesWords = {
  title: 'Atletas',
  searchPlaceholder: 'Buscar atleta, e-mail ou categoria',
  searchLabel: 'Buscar atleta por nome, e-mail ou categoria',
  listHead: 'Atleta',
  csvHead: 'Atleta',
  emptyTitle: 'Sem atletas por enquanto',
  emptyHint: 'Cada atleta que se inscrever aparece aqui.',
  notFoundHint: 'Busque pelo nome, apelido, e-mail ou categoria.',
  count: (total) => `${total} ${total === 1 ? 'atleta' : 'atletas'}`,
};

export function inscricoesWords(athletesOnly: boolean): InscricoesWords {
  return athletesOnly ? ATHLETES : TEAMS;
}
