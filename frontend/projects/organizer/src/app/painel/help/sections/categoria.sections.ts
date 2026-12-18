import type { HelpSection } from '../help-content';
import { CATEGORY_BASE } from '../help-routes';

const EVENTOS = '/painel/eventos';
const where = (tela: string) => `Meus eventos › torneio › categoria › ${tela}`;
const OPERA = 'Dono, gestor e administrador do evento';

/** Categoria: equipes, chave, sorteio e jogos de uma categoria. */
export const CATEGORIA_SECTIONS: readonly HelpSection[] = [
  {
    id: 'equipes',
    group: 'categoria',
    title: 'Equipes da categoria',
    icon: 'users',
    area: 'evento',
    path: EVENTOS,
    menuRoutes: [`${CATEGORY_BASE}/duplas`],
    where: where('Equipes'),
    roles: OPERA,
    summary: 'Duplas e equipes inscritas na categoria, com vagas, pagas, pendentes e o qualify.',
    keywords: ['duplas', 'inscritas', 'qualify', 'nivel', 'exportar lista'],
    topics: [
      {
        id: 'lista-duplas',
        title: 'Lista e exportação',
        body: '“Exportar lista” copia as duplas para colar num grupo. “Sortear chave” leva à geração da chave, que exige ao menos 2 duplas confirmadas (pagas, fora da espera e completas).',
      },
      {
        id: 'qualify',
        title: 'Principal e qualify',
        body: '“Distribuir por nível” e “Trocar com…” movem duplas entre a chave principal e o qualify. O valor pago fica como está e os atletas movidos são avisados.',
      },
      {
        id: 'promover-nivel',
        title: 'Promover nível do atleta',
        body: 'O nível só sobe: depois de aplicar, nem você nem o atleta conseguem desfazer. Vale na hora para as categorias que ele pode disputar.',
      },
    ],
  },
  {
    id: 'cabecas',
    group: 'categoria',
    title: 'Cabeças de chave e gerar chave',
    icon: 'flag',
    area: 'evento',
    path: EVENTOS,
    menuRoutes: [`${CATEGORY_BASE}/seeds`],
    where: where('Cabeças de chave (antes da chave existir)'),
    roles: OPERA,
    summary: 'Defina o sistema de disputa e a ordem das cabeças de chave e publique a chave da categoria.',
    keywords: ['cabeça de chave', 'seeds', 'gerar chave', 'publicar chave', 'sistema de disputa'],
    topics: [
      {
        id: 'sistema',
        title: 'Sistema de disputa',
        body: 'Grupos + mata-mata, eliminatória simples, dupla eliminatória, King of the Court ou todos contra todos (os dois últimos pedem ao menos 3 duplas). Configure grupos, quantos classificam e, no KOC, o tamanho e a duração das baterias.',
      },
      {
        id: 'semeadura',
        title: 'Ordem das cabeças',
        body: 'Arraste ou use ↑↓, “Embaralhar” ou “Ordenar por nível”. Confira a prévia, use “Sortear de novo” se quiser e clique em “Publicar chave”.',
      },
      {
        id: 'regerar',
        title: 'Regerar chave com resultados',
        body: 'Regerar apaga os placares e a classificação já lançados, sem como recuperar.',
      },
    ],
  },
  {
    id: 'sorteio',
    group: 'categoria',
    title: 'Sorteio ao vivo',
    icon: 'tv',
    area: 'evento',
    path: EVENTOS,
    menuRoutes: [`${CATEGORY_BASE}/sorteio`],
    where: where('Sorteio ao vivo (antes da chave existir)'),
    roles: OPERA,
    summary: 'Sorteio da chave transmitido num telão público, com potes, restrições e comprovante auditável.',
    keywords: ['sorteio de chave', 'potes', 'comprovante'],
    topics: [
      {
        id: 'sessao',
        title: 'Criar a sessão',
        body: '“Criar sessão de sorteio” congela o elenco (nome, foto, cidade, nível). Se as inscrições confirmadas mudarem depois, o sorteio não começa e é preciso recriar. A data da transmissão é opcional e faz o telão contar o tempo desde 24h antes.',
      },
      {
        id: 'potes',
        title: 'Potes, ritmo e restrições',
        body: 'Edite potes e cabeças, escolha o ritmo (manual, automático ou híbrido) e as restrições: cabeças em grupos diferentes, potes por ranking e evitar mesma cidade no grupo (relaxada sozinha se travar).',
      },
      {
        id: 'console-sorteio',
        title: 'Console do sorteio',
        body: '“Sortear próxima”, pausar ou retomar o automático e, no fim, “Publicar chave”. Não existe desfazer uma revelação: só anular a sessão inteira, e o comprovante da anulação fica público com o motivo.',
      },
      {
        id: 'telao-sorteio',
        title: 'Telão e comprovante',
        body: '“Abrir telão” mostra o sorteio sem login; “Comprovante” abre o registro público com a cadeia de revelações.',
      },
    ],
  },
  {
    id: 'grupos',
    group: 'categoria',
    title: 'Fase de grupos',
    icon: 'grid',
    area: 'evento',
    path: EVENTOS,
    menuRoutes: [`${CATEGORY_BASE}/grupos`],
    where: where('Grupos'),
    roles: OPERA,
    summary: 'Tabelas de cada grupo, confrontos e classificação geral entre grupos.',
    keywords: ['grupo', 'tabela', 'classificacao', 'saldo'],
    topics: [
      {
        id: 'tabelas',
        title: 'Tabelas e confrontos',
        body: 'Sets, pontos feitos e sofridos, saldo e pontos (2 por vitória) de cada equipe, com os confrontos do grupo. O item só aparece em categoria com fase de grupos.',
      },
    ],
  },
  {
    id: 'chaveamento',
    group: 'categoria',
    title: 'Chaveamento',
    icon: 'bracket',
    area: 'evento',
    path: EVENTOS,
    menuRoutes: [`${CATEGORY_BASE}/chave`],
    where: where('Chaveamento'),
    roles: OPERA,
    summary: 'A árvore do mata-mata da categoria, com zoom, avisos de mudança e o pódio.',
    keywords: ['chave', 'mata-mata', 'bracket', 'arvore'],
    topics: [
      {
        id: 'arvore',
        title: 'Árvore da chave',
        body: 'Acompanhe as rodadas com zoom e compartilhe o pódio quando a final acabar.',
      },
      {
        id: 'avisos-chave',
        title: 'Avisos de mudança',
        body: 'O painel avisa quando a classificação dos grupos ou o qualify mudou depois de a chave existir, ou quando a chave não segue mais a configuração da categoria. “Gerar chave de novo” apaga as rodadas e o que foi lançado.',
      },
    ],
  },
  {
    id: 'jogos',
    group: 'categoria',
    title: 'Jogos & placares',
    icon: 'whistle',
    area: 'evento',
    path: EVENTOS,
    menuRoutes: [`${CATEGORY_BASE}/jogos`],
    where: where('Jogos & placares'),
    roles: OPERA,
    summary: 'Todas as partidas da categoria: lançar placar, mesa ao vivo ponto a ponto, W.O. e overlay do OBS.',
    keywords: ['placar', 'partida', 'mesa', 'ao vivo', 'w.o.', 'sumula', 'resultado'],
    topics: [
      {
        id: 'lancar-placar',
        title: 'Lançar o placar',
        body: 'Na súmula, escolha “Melhor de”, adicione os sets (com tie-break) e clique em “Salvar placar”. Com a vitória completa, a chave avança sozinha. Só dá para lançar com as duas equipes definidas.',
      },
      {
        id: 'mesa-ao-vivo',
        title: 'Mesa ao vivo',
        body: '“Iniciar partida” deixa o jogo ao vivo no portal e no app, ponto a ponto: escolha quem saca, some e tire pontos, troque de lado e peça tempo técnico (1 min) ou médico (5 min). “Tirar do ao vivo” descarta o placar e o histórico ponto a ponto, sem volta.',
      },
      {
        id: 'wo',
        title: 'W.O. e reversão',
        body: '“Declarar W.O.” elimina a outra equipe e avança a chave na hora. “Reverter W.O.” volta a partida para agendada e tira o vencedor da fase seguinte; é recusado se a próxima partida já começou.',
      },
      {
        id: 'koc',
        title: 'Mesa do King of the Court',
        body: 'Ordene a fila, inicie a rodada (o cronômetro começa e a fila trava), lance os pontos do trono, remova por lesão e encerre a rodada. No fim, homologue a tabela.',
      },
      {
        id: 'overlay-quadra',
        title: 'Overlay e telão da quadra',
        body: '“Overlay” abre o placar da quadra para o OBS e a mesa ao vivo tem os links do telão e do painel de LED da quadra.',
      },
    ],
  },
];
