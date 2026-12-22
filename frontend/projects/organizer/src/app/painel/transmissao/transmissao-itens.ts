import type { BroadcastControl, BroadcastGraphicId, BroadcastGraphics, BroadcastInterview } from '../data/broadcast-control';
import type { BroadcastControlPatch } from '../data/broadcast-control-repository';
import { LANCE_LABEL } from '../data/broadcast-lances';
import { INTERVALO_BADGE } from '../data/broadcast-intervalo';
import type { InterviewQueue } from '../data/interview-queue';
import type { TournamentMatch } from '../data/matches-repository';
import type { OrganizerTournament } from '../data/tournament.model';
import { categoriasComGrupos, gruposDaCategoria } from './transmissao-grupo';
import { BROADCAST_GRAPHICS, tournamentHasKoc } from './broadcast-graphics';

/** Cada linha da lista "Gráficos" do painel de Transmissão. As chaves de `BroadcastGraphicId`
 *  valem como são; o resto (Multi, Pré-jogo, Ranking, Grade, Entrevista, Resumo) é controle
 *  próprio, fora de `control.graphics`. */
export type TxItemKey = BroadcastGraphicId | 'multi' | 'bolao' | 'prejogo' | 'ranking' | 'grade' | 'intervalo' | 'telas' | 'lances' | 'atleta' | 'comentaristas' | 'grupo' | 'chave' | 'eventos' | 'interview' | 'summary';

export interface TxItem {
  key: TxItemKey;
  nome: string;
  on: boolean;
  /** Sem como ligar daqui (Pré-jogo/Ranking sem card; Entrevista sem tarja): o switch fica travado. */
  locked: boolean;
  /** Resumo em amarelo (ex.: "Monte o card primeiro"). */
  warn: boolean;
  resumo: string;
  /** Tem o botão "Mostrar agora" (Patrocinadores e Doação). */
  agora: boolean;
  /** Entra e sai sozinho (Momento decisivo) ou só por comando (Destaque eleito, fora da faixa
   *  de 12 s): o switch só autoriza — não conta como "no ar" nem aparece em "Ativos agora". */
  auto?: boolean;
  /** Dispara em vez de ligar/desligar (Lances, Atleta): sem switch "No ar". Lances, enquanto passa, entra em "Ativos agora" e no Esc. */
  disparo?: boolean;
  /** Toma a tela inteira (o placar sai): duas no ar se cobrem, então ligar uma tira a outra
   *  (`txTrocaDeTelaPatch`). Faixas (Multi-quadras e Próximos eventos em modo faixa) não contam. */
  tela?: boolean;
}

export interface TxGroup {
  label: string;
  itens: TxItem[];
}

export interface TxInput {
  control: BroadcastControl;
  tournament: OrganizerTournament | null;
  matches: readonly TournamentMatch[];
  queue: InterviewQueue;
  /** Tarja no ar agora (a tela decide pelo relógio). */
  interview: BroadcastInterview | null;
  /** Votação do destaque ligada no torneio (`votingOnFor`). Ausente = desligada. */
  votingOn?: boolean;
  /** Faixa do "Destaque eleito" (V3) passando agora (a tela decide pelo relógio). */
  votingWinnerOnAir?: boolean;
}

const KOC_ITEMS = BROADCAST_GRAPHICS.filter((g) => g.grupo === 'koc');
const GRAPHIC = (id: BroadcastGraphicId) => BROADCAST_GRAPHICS.find((g) => g.id === id)!;

/** Duração da contagem como "5:00". */
function intervaloClock(sec: number): string {
  return `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`;
}

/** Grupos da lista, na ordem da tela. O King of the Court só entra em torneio que o usa. */
export function txGroupsOf(x: TxInput): TxGroup[] {
  const { control: c, tournament: t } = x;
  const graphic = (id: BroadcastGraphicId, resumo: string, extra: Partial<TxItem> = {}): TxItem => ({
    key: id,
    nome: GRAPHIC(id).nome,
    on: c.graphics[id],
    locked: false,
    warn: false,
    resumo,
    agora: GRAPHIC(id).controle === 'chave+agora',
    ...extra,
  });
  const courtName = (id: string | null) => (id ? ((t?.courts ?? []).find((q) => q.id === id)?.name ?? 'Nenhuma') : 'Nenhuma');
  const categoryName = (id: string | null) => (id ? ((t?.categories ?? []).find((k) => k.id === id)?.name ?? 'Todas') : 'Todas');
  const grupoResumo = (): string => {
    if (!c.grupo.on) return 'Desligado';
    const comGrupos = categoriasComGrupos(x.matches, t?.categories ?? []);
    const categoria = comGrupos.find((k) => k.id === c.grupo.categoryId) ?? comGrupos[0];
    const nome = categoria?.name ?? 'Sem categoria';
    if (c.grupo.mode === 'todos') return `Todos os grupos · ${nome}`;
    const letra = c.grupo.group ?? (categoria ? gruposDaCategoria(x.matches, categoria.id)[0] : undefined);
    return `${letra ? `Grupo ${letra}` : 'Primeiro grupo'} · ${nome}`;
  };
  const chaveResumo = (): string => {
    if (!c.chave.on) return 'Desligado';
    return (t?.categories ?? []).find((k) => k.id === c.chave.categoryId)?.name ?? 'Automática';
  };
  const telasResumo = (): string => {
    if (!c.telas.on) return 'Desligado';
    if (c.telas.tela === 'fim') return 'Fim';
    const { startedAt, durationSec } = c.telas;
    const left = startedAt ? Math.ceil((startedAt.getTime() + durationSec * 1000 - Date.now()) / 1000) : 0;
    return left > 0 ? `Início · ${intervaloClock(left)}` : `Início · ${Math.round(durationSec / 60)} min`;
  };
  const semPatrocinador = (t?.sponsors ?? []).length === 0;

  const prejogoCard = c.prejogo.card;
  const rankingCard = c.ranking.card;
  const eventosCard = c.eventos.card;
  const groups: TxGroup[] = [
    {
      label: 'Partida',
      itens: [
        graphic('scoreboard', 'Canto inferior esquerdo'),
        graphic('decisivo', c.graphics.decisivo ? 'Automático · set point, match point e tie-break' : 'Desligado', { auto: true }),
        {
          key: 'multi',
          nome: 'Multi-quadras',
          on: c.multi.on,
          locked: false,
          warn: false,
          resumo: `${c.multi.mode === 'full' ? 'Tela cheia' : 'Faixa'} · destaque: ${courtName(c.multi.focusCourtId)}`,
          agora: false,
          tela: c.multi.mode === 'full',
        },
        {
          key: 'bolao',
          nome: 'Bolão ao vivo',
          on: c.bolao.on,
          locked: false,
          warn: false,
          resumo: c.bolao.on ? 'Palpites da partida da quadra' : 'Desligado',
          agora: false,
        },
        {
          key: 'lances',
          nome: 'Lances',
          on: false,
          locked: false,
          warn: false,
          resumo: c.lances.tipo ? `Último: ${LANCE_LABEL[c.lances.tipo]}` : 'Dispare a vinheta de um lance',
          agora: false,
          disparo: true,
        },
        {
          key: 'atleta',
          nome: 'Atleta',
          on: false,
          locked: false,
          warn: false,
          resumo: c.atleta.card ? `No ar: ${c.atleta.card.name}` : 'Mostre o card de um atleta',
          agora: false,
          disparo: true,
        },
        {
          key: 'comentaristas',
          nome: 'Comentaristas',
          on: false,
          locked: false,
          warn: false,
          resumo: c.comentaristas.pessoas.length > 0 ? `${c.comentaristas.pessoas.length} ${c.comentaristas.pessoas.length === 1 ? 'pessoa' : 'pessoas'} na cabine` : 'Cadastre quem está no microfone',
          agora: false,
          disparo: true,
        },
      ],
    },
  ];
  if (x.votingOn) {
    groups.push({
      label: 'Votação do destaque',
      itens: [
        graphic('votingCall', GRAPHIC('votingCall').descricao),
        // O "Mostrar agora" do destaque é por categoria, no painel de configurações.
        // A chave só autoriza: conta como "no ar" só enquanto a faixa passa.
        graphic('votingWinner', GRAPHIC('votingWinner').descricao, { agora: false, auto: !x.votingWinnerOnAir }),
      ],
    });
  }
  if (t && tournamentHasKoc(t, x.matches)) {
    groups.push({ label: 'King of the Court', itens: KOC_ITEMS.map((g) => graphic(g.id, g.descricao)) });
  }
  groups.push(
    {
      label: 'Apresentação',
      itens: [
        {
          key: 'prejogo',
          nome: 'Pré-jogo',
          on: c.prejogo.on,
          locked: !prejogoCard && !c.prejogo.on,
          warn: !prejogoCard,
          resumo: prejogoCard ? `${prejogoCard.a.names.join(' / ')} × ${prejogoCard.b.names.join(' / ')}` : 'Monte o card primeiro',
          agora: false,
          tela: true,
        },
        {
          key: 'ranking',
          nome: 'Ranking Top 10',
          on: c.ranking.on,
          locked: !rankingCard && !c.ranking.on,
          warn: !rankingCard,
          resumo: rankingCard ? `Ranking ${rankingCard.categoryLabel}` : 'Monte o card primeiro',
          agora: false,
          tela: true,
        },
        {
          key: 'grade',
          nome: 'Grade do dia',
          on: c.grade.on,
          locked: false,
          warn: false,
          resumo: c.grade.categoryId ? `Destaque: ${categoryName(c.grade.categoryId)}` : 'Programação das quadras · todas as categorias',
          agora: false,
          tela: true,
        },
        {
          key: 'intervalo',
          nome: 'Intervalo',
          on: c.intervalo.on,
          locked: false,
          warn: false,
          resumo: c.intervalo.on
            ? `${INTERVALO_BADGE[c.intervalo.mode]} · ${c.intervalo.durationSec > 0 ? intervaloClock(c.intervalo.durationSec) : 'sem contagem'}`
            : 'Desligado',
          agora: false,
          tela: true,
        },
        {
          key: 'telas',
          nome: 'Início e fim',
          on: c.telas.on,
          locked: false,
          warn: false,
          resumo: telasResumo(),
          agora: false,
          tela: true,
        },
        {
          key: 'grupo',
          nome: 'Tabela do grupo',
          on: c.grupo.on,
          locked: false,
          warn: false,
          resumo: grupoResumo(),
          agora: false,
          tela: true,
        },
        {
          key: 'chave',
          nome: 'Chaves',
          on: c.chave.on,
          locked: false,
          warn: false,
          resumo: chaveResumo(),
          agora: false,
          tela: true,
        },
        {
          key: 'eventos',
          nome: 'Próximos eventos',
          on: c.eventos.on,
          locked: !eventosCard && !c.eventos.on,
          warn: !eventosCard,
          resumo: !eventosCard
            ? 'Monte o card primeiro'
            : c.eventos.on
              ? `${c.eventos.mode === 'full' ? 'Tela cheia' : 'Faixa'} · ${eventosCard.items.length} ${eventosCard.items.length === 1 ? 'evento' : 'eventos'}`
              : 'Desligado',
          agora: false,
          tela: c.eventos.mode === 'full',
        },
      ],
    },
    {
      label: 'Entrevista',
      itens: [
        {
          key: 'interview',
          nome: 'Entrevista',
          on: x.interview != null,
          locked: x.interview == null,
          warn: false,
          resumo: `Fila · ${x.queue.items.length}${x.interview ? ' · Tarja no ar' : ''}`,
          agora: false,
        },
      ],
    },
    {
      label: 'Encerramento',
      itens: [
        graphic('champions', GRAPHIC('champions').descricao),
        {
          key: 'summary',
          nome: 'Resumo da partida',
          on: c.summaryOn,
          locked: false,
          warn: false,
          resumo: c.summaryOn ? 'Ligado à mão' : 'Entra sozinho ao fim da partida',
          agora: false,
          tela: true,
        },
      ],
    },
    {
      label: 'Patrocínio',
      itens: [
        graphic('sponsors', semPatrocinador ? 'Nenhum patrocinador cadastrado' : GRAPHIC('sponsors').descricao, { warn: semPatrocinador }),
        graphic('donation', GRAPHIC('donation').descricao),
      ],
    },
  );
  return groups;
}

export function txItemsOf(groups: readonly TxGroup[]): TxItem[] {
  return groups.flatMap((g) => g.itens);
}

/** Telas cheias no ar agora. Mais de uma = uma cobrindo a outra. */
export function txTelasNoAr(items: readonly TxItem[]): TxItem[] {
  return items.filter((i) => i.tela === true && i.on);
}

/** Patch que liga ou desliga UM item de chave, com o resto do estado dele preservado. Disparos
 *  (Lances, Atleta, Comentaristas) e a tarja de entrevista não têm chave: devolve `{}`. */
export function txChavePatch(c: BroadcastControl, key: TxItemKey, on: boolean): BroadcastControlPatch {
  switch (key) {
    case 'multi':
      return { multi: { ...c.multi, on } };
    case 'bolao':
      return { bolao: { ...c.bolao, on } };
    case 'prejogo':
      return { prejogo: { ...c.prejogo, on } };
    case 'ranking':
      return { ranking: { ...c.ranking, on } };
    case 'grade':
      return { grade: { ...c.grade, on } };
    case 'intervalo':
      return { intervalo: { ...c.intervalo, on } };
    case 'telas':
      return { telas: { ...c.telas, on } };
    case 'grupo':
      return { grupo: { ...c.grupo, on } };
    case 'chave':
      return { chave: { ...c.chave, on } };
    case 'eventos':
      return { eventos: { ...c.eventos, on } };
    case 'summary':
      return { summaryOn: on };
    case 'interview':
    case 'lances':
    case 'atleta':
    case 'comentaristas':
      return {};
    default: {
      const graphics: Partial<BroadcastGraphics> = {};
      graphics[key] = on;
      return { graphics };
    }
  }
}

/** Junta patches de chave numa escrita só. As chaves de `graphics` se SOMAM — um espalhamento
 *  simples ficaria só com as do último patch. */
export function txJuntaPatches(patches: readonly BroadcastControlPatch[]): BroadcastControlPatch {
  return patches.reduce<BroadcastControlPatch>((acc, p) => {
    const graphics = acc.graphics || p.graphics ? { graphics: { ...acc.graphics, ...p.graphics } } : {};
    return { ...acc, ...p, ...graphics };
  }, {});
}

/** Troca de tela: ao ligar a tela cheia `key`, o patch que tira do ar as OUTRAS telas cheias —
 *  vai na mesma escrita, então o ar passa de uma pra outra sem ficar com as duas empilhadas.
 *  Vazio quando `key` não é tela cheia ou não há outra no ar. */
export function txTrocaDeTelaPatch(c: BroadcastControl, items: readonly TxItem[], key: TxItemKey): BroadcastControlPatch {
  if (items.find((i) => i.key === key)?.tela !== true) return {};
  const outras = txTelasNoAr(items).filter((i) => i.key !== key);
  return txJuntaPatches(outras.map((i) => txChavePatch(c, i.key, false)));
}

/** Atalho de teclado de cada linha da lista: 1–9 pras nove primeiras e A, B, C… pras que passam
 *  disso — a ordem da lista define a tecla. `null` além do Z. */
export function txAtalhoOf(index: number): string | null {
  if (index < 0) return null;
  if (index < 9) return String(index + 1);
  const letra = index - 9;
  return letra < 26 ? String.fromCharCode(65 + letra) : null;
}

/** Inverso de `txAtalhoOf`: a tecla apertada (dígito ou letra, qualquer caixa) vira o índice na lista. */
export function txIndexOfAtalho(key: string): number | null {
  if (/^[1-9]$/.test(key)) return Number(key) - 1;
  if (/^[a-zA-Z]$/.test(key)) return 9 + key.toUpperCase().charCodeAt(0) - 65;
  return null;
}
