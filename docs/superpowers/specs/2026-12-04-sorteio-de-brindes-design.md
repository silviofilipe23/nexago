# Sorteio de brindes — design e contrato

Aprovado pelo dono em 04/12/2026 (plano + protótipo no canvas do Claude Design, artboards
`sorteio-brindes/Brindes-portal-01-organizador` e `sorteio-brindes/Brindes-app-01-fluxo`).
Este arquivo é o contrato entre backend, portal do organizador e app. Quem mudar um nome
aqui muda nos três lados.

## O que é

O organizador cadastra brindes num torneio. Atletas entram na lista de cada brinde pelo app.
O organizador sorteia ao vivo num console; o ganhador recebe push e um código de retirada;
o organizador confirma a entrega ou sorteia de novo.

Decisões fechadas:

- Sorteio é **por torneio** (um doc por torneio), não por categoria.
- Cada brinde tem elegibilidade: `registered` (inscrição paga no torneio, fora da lista de
  espera: `isPaid === true && waitlist !== true`) ou `all` (qualquer conta nexaGO).
- Cada brinde pode ter **requisitos do apoiador** (seguir perfil, postar e marcar, comentar,
  texto livre). O atleta **declara** cada requisito para entrar na lista. Não há verificação
  automática: a organização confere na entrega e pode marcar "não cumpriu".
- Regras do sorteio: um brinde por atleta (padrão ligado), presença obrigatória (padrão ligado).
- Número da sorte por atleta, sequencial por torneio, mostrado no telão.
- Acaso no servidor com `crypto.randomInt`; registro encadeado por hash, imutável, público.
- Não existe desfazer: "ausente" e "não cumpriu" liberam a unidade e ficam no registro.
- Story do ganhador gerado **no aparelho** (1080×1920), duas variações: padrão e com foto de
  fundo (câmera ou galeria). A foto **não sobe** para o nexaGO.
- Fora desta entrega: aviso em massa para atletas da cidade, cartaz A4, portal web do atleta.

## Firestore

Base: `artifacts/{projectId}/public/data/` (mesmo padrão de `drawSessions`).

### `prizeDraws/{tournamentId}` — leitura pública, escrita só por callable

```
tournamentId: string
status: 'draft' | 'open' | 'live' | 'closed'     // open = ao menos um brinde publicado
rules: { onePrizePerAthlete: boolean, requirePresence: boolean }
drawAt: Timestamp | null                          // horário previsto, informativo
prizes: Prize[]
entrantCounts: { [prizeId]: number }              // FieldValue.increment no join/leave
nextLuckyNumber: number                           // começa em 1
log: LogEntry[]                                   // append-only
genesisHash: string, headHash: string
createdAt, updatedAt: Timestamp
```

```
Prize {
  id: string, name: string, quantity: number (>=1),
  sponsorName: string | null, imageUrl: string | null,
  eligibility: 'registered' | 'all',
  requirements: Requirement[],          // máx. 5
  status: 'draft' | 'published',
  awards: Award[]
}
Requirement {
  id: string,
  type: 'follow' | 'post_tag' | 'comment' | 'custom',
  handle: string | null,                // "@perfil", sem URL
  url: string | null,                   // link do post, para 'comment'
  text: string | null                   // obrigatório em 'custom'; observação nos demais
}
Award {
  index: number,                        // posição no array awards do brinde
  uid: string, displayName: string, photoUrl: string | null, luckyNumber: number,
  drawnAt: Timestamp,
  status: 'pending' | 'delivered' | 'absent' | 'unmet',
  resolvedAt: Timestamp | null,
  unmetRequirementId: string | null,
  checkedRequirementIds: string[]
}
LogEntry {
  index: number, at: Timestamp, hash: string,
  kind: 'drawn' | 'delivered' | 'absent' | 'unmet' | 'started' | 'closed',
  prizeId: string | null, awardIndex: number | null, uid: string | null,
  eligibleCount: number | null          // só em 'drawn'
}
```

Unidades restantes de um brinde = `quantity − awards com status pending|delivered`.
O código de retirada **não** fica neste doc (é público).

### `prizeDraws/{tournamentId}/entries/{uid}` — leitura: o próprio atleta e quem gerencia o torneio; escrita só por callable

```
uid, displayName, photoUrl: string | null
luckyNumber: number
instagramHandle: string | null
prizeIds: string[]                                // consultado com array-contains
declarations: { [prizeId]: { [requirementId]: Timestamp } }
wins: [{ prizeId, awardIndex, pickupCode }]       // pickupCode ex. "BR-7K2M"
createdAt, updatedAt
```

## Callables (região: `CLIENT_FACING_REGIONS`)

Organizador — todas com `assertCanManageTournament(db, uid, tournamentId)`:

| Nome | Entrada | Efeito |
|---|---|---|
| `upsertPrizeDrawPrize` | `{tournamentId, prize: {id?, name, quantity, sponsorName?, imageUrl?, eligibility, requirements[], status}}` | Cria o doc do sorteio se não existir. Devolve `{prizeId}`. Com awards, só deixa mudar nome/foto/apoiador e aumentar `quantity`. |
| `deletePrizeDrawPrize` | `{tournamentId, prizeId}` | Só sem awards. |
| `updatePrizeDrawRules` | `{tournamentId, rules, drawAt?}` | Só antes de `live`. |
| `startPrizeDraw` | `{tournamentId}` | `status: live`, log `started`, push `prize_draw_started` a quem tem entrada. |
| `drawNextPrizeAward` | `{tournamentId, prizeId, expectedAwardIndex}` | Em transação. Idempotente pelo índice (`stale` se já existe). Devolve `{status: 'drawn'|'stale'|'exhausted'|'no_eligible', award?}`. Push `prize_draw_won` ao ganhador. |
| `resolvePrizeAward` | `{tournamentId, prizeId, awardIndex, outcome: 'delivered'|'absent'|'unmet', unmetRequirementId?, checkedRequirementIds?}` | Só a partir de `pending`. `unmet` exige `unmetRequirementId`. |
| `closePrizeDraw` | `{tournamentId}` | `status: closed`, log `closed`. |

Elegíveis em `drawNextPrizeAward`: entradas com o `prizeId`, menos quem já tem award nesse
brinde (qualquer status), menos — se `onePrizePerAthlete` — quem tem award `pending|delivered`
em qualquer brinde. Em brinde `registered`, reconferir a inscrição paga na hora do sorteio.

Atleta:

| Nome | Entrada | Efeito |
|---|---|---|
| `joinPrizeDraw` | `{tournamentId, prizeIds[], declaredRequirementIds: {[prizeId]: string[]}, instagramHandle?}` | Por brinde: publicado, sorteio não `closed`, elegibilidade ok, **todos** os requisitos declarados; brinde com requisito exige `instagramHandle`. Atribui `luckyNumber` na primeira entrada. Devolve `{luckyNumber, joined: string[], rejected: [{prizeId, reason}]}`. `reason`: `not_registered`, `missing_requirements`, `missing_instagram`, `not_published`, `closed`. |
| `leavePrizeDraw` | `{tournamentId, prizeId}` | Remove o brinde da entrada. Bloqueado se já tem award nele. |

O `instagramHandle` também é gravado no perfil do atleta para reaproveitar. Antes de criar
campo, procurar um campo de Instagram já existente no modelo de usuário e reusar; se não
houver, `users/{uid}.instagramHandle`.

Notificações (`deliverNotificationToUser`): tipos `prize_draw_started` e `prize_draw_won`,
`data: {tournamentId, url: '/torneios/{id}/brindes', webUrl: <rota do portal do atleta se existir>}`.

## Rotas

- App: `/torneios/:tournamentId/brindes` (lista), requisitos e story como sub-telas.
- Portal do organizador: `painel/eventos/:id/brindes` e `painel/eventos/:id/brindes/console`;
  públicas, sem guard: `brindes/:tournamentId` (telão) e `brindes/:tournamentId/comprovante`.

## Fora do contrato (decisão de cada lado, seguindo o padrão vizinho)

Upload da foto do brinde, componentes de UI, nomes de arquivos, estrutura de providers.

## Notas do backend (acréscimos, nenhum nome mudou)

- `LogEntry.index` é 1-based. Cadeia (`functions/src/prize-draw-log.ts`):
  `genesisHash = sha256("nexago:brindes:" + tournamentId)`;
  `hash = sha256([prevHash, index, kind, prizeId, awardIndex, uid, eligibleCount, at.toMillis()].join("\u0000"))`,
  com `null` escrito como `"\u0001"` e números em decimal; `prevHash` da 1ª entrada é o genesis.
  `headHash` = hash da última entrada (ou o genesis, sem log).
- `instagramHandle` (entrada e `users/{uid}.instagramHandle`) é gravado normalizado: `"@"` +
  minúsculas, só `[a-z0-9._]{1,30}`. `Requirement.handle` segue o mesmo formato.
- `drawNextPrizeAward` devolve `award` com `drawnAt`/`resolvedAt` em **milissegundos** (número),
  e `stale` vem com `currentIndex` (quantos awards o brinde já tem).
- `joinPrizeDraw` devolve `luckyNumber: null` quando nada entrou e o atleta ainda não tinha entrada.
- Push: `data.webUrl = /torneios/{id}` (o portal do atleta não tem tela de brindes);
  `prize_draw_won` leva também `prizeId`.
