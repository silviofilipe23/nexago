# Sorteio nexaGO para atletas — design e contrato

Protótipo: canvas do Claude Design "NexaGO · Sorteio para atletas"
(`https://claude.ai/artifact/DgRhvwLzd2JBLwP8riLhtW`, artboard `Main`: B1–B3 backoffice,
W1 link aberto, A1–A3 app). Ficou num canvas próprio porque o canvas "NexaGO" bateu o teto
de 512 arquivos.

Este arquivo é o contrato entre backend, backoffice, portal do atleta e app. Quem mudar um
nome aqui muda nos quatro lados.

## O que é

A equipe nexaGO cria, no backoffice, um sorteio aberto à base inteira de atletas (não é o
sorteio de brindes, que é por torneio). Cada sorteio tem prêmios, prazo de inscrição,
requisitos e um link público. O atleta entra pelo app ou pelo portal; o sorteio roda no
servidor, ponderado pelas chances, com suplentes; o ganhador recebe push.

Decisões fechadas:

- **Requisitos automáticos** (o nexaGO confere, na entrada E de novo na hora do sorteio):
  cadastro completo, telefone verificado, esporte, cidade/UF, mínimo de torneios pagos,
  mínimo de reservas, conta criada até uma data.
- **Requisitos declarados** (seguir, postar e marcar, comentar, texto livre): o atleta
  confirma para entrar; a equipe confere na entrega e pode desclassificar.
- Requisitos **travam** quando o primeiro atleta entra (justiça com quem já entrou).
- **Link público** `https://atleta.nexago.com.br/sorteios/{raffleId}` abre sem login.
  Link pessoal de indicação: `?ref={refCode}`.
- **Indicação**: cada amigo que entra pelo link pessoal dá `ticketsPerReferral` chances
  extras ao dono do link, até `maxBonusTickets`. Só conta quem efetivamente entrou (ou seja,
  cumpriu os requisitos). Auto-indicação não conta.
- Sorteio **ponderado pelas chances**, sem reposição, com `crypto.randomInt`. Sorteia
  `soma(quantity)` ganhadores + `alternates` suplentes numa passada só. Quem perdeu requisito
  automático desde que entrou é pulado (fica no registro como `skipped`).
- **Sem desfazer**: desclassificar um ganhador grava o motivo e promove o próximo suplente.
- Nome público no resultado: primeiro nome + inicial do sobrenome ("Mariana S.").
- **Prêmios com foto**: um item só ou vários (até 10), cada um com quantidade, apoiador e
  foto opcional (`imageUrl`). Upload pelo backoffice em Storage `raffles/{raffleId}/{arquivo}`
  (leitura pública, escrita admin, imagem até 5 MB, nome único por envio). Sem `coverUrl`, as
  telas usam a foto do primeiro prêmio que tiver uma; com vários prêmios, mostram a galeria.
  Em rascunho novo (ainda sem `raffleId`) o backoffice salva o rascunho antes de enviar fotos.
- Fora desta entrega: aviso em massa para a base, agendamento automático do sorteio,
  verificação automática do Instagram.

## Modalidade de participação (`entryMode`, 08/12/2026)

- `signup` (padrão; sorteio sem o campo também é `signup`): o atleta se inscreve (`joinRaffle`),
  como descrito no resto deste contrato.
- `everyone`: vale para todos, sem inscrição. Concorre a base que o backoffice conta como
  **ativa** (`athlete-base-model.ts`: conta de atleta, cadastro válido, já entrou, não
  desativada, não robô, não marcada inativa) **com o app instalado**, 1 chance cada.
  - "App instalado" = ao menos um doc em `users/{uid}/tokens` (o app grava o token FCM a cada
    boot e apaga ao sair da conta; o envio de push apaga token inválido; os portais web não
    escrevem ali). É requisito implícito: não se configura e vale sempre nessa modalidade.
    **Na prática é "app instalado com notificações permitidas"**: o app só grava o token com a
    permissão de notificação do aparelho concedida (e apaga quando ela é negada); com só o push
    desligado nas preferências do app, ele não grava token novo mas mantém o existente. O app
    orienta o atleta a permitir as notificações quando o check volta falso.
  - Requisitos de perfil/conta (`profile_complete`, `phone_verified`, `sport`, `location`,
    `account_before`, `gender`) filtram a lista antes do sorteio; `min_tournaments`/`min_bookings` são
    conferidos só em quem for sorteado (pulado = `skipped` no registro).
  - Requisitos declarados não são aceitos (`upsertRaffle` recusa) e a indicação fica desligada.
  - Não há entradas nem número da sorte: `luckyNumber` de ganhadores/suplentes é `null`;
    `entrantCount`/`ticketCount` ficam 0; o total de concorrentes sai em `drawProof.entrantCount`.
  - `joinRaffle` recusa com `details.reason = 'no_signup_needed'`.
  - A modalidade só muda enquanto o sorteio é rascunho.
- `selected` (13/12/2026): a equipe escolhe no backoffice, numa lista da base ativa (a mesma de
  `getBackofficeAthleteBase`), quem participa. Sem inscrição: cada escolhido vira uma entrada
  `entries/{uid}` criada pela callable (`addedBy` = uid de quem escolheu), com número da sorte e
  1 chance. Por isso o sorteio, o console e `getRaffleEligibility` seguem o caminho do `signup`
  (concorre quem tem entrada; `participating` = tem entrada).
  - `upsertRaffle` recebe `participantUids` (a lista inteira, até 2.000) e acerta as entradas:
    cria as novas (números a partir do primeiro livre, em ordem alfabética do nome), apaga as que
    saíram e grava `entrantCount`/`ticketCount`/`nextLuckyNumber`. Uid sem `users/{uid}` recusa a
    lista antes de gravar. A lista muda em rascunho e aberto; rascunho que deixa de ser `selected`
    apaga as entradas da escolha.
  - `publishRaffle` exige ao menos um escolhido.
  - Requisitos declarados não são aceitos e a indicação fica desligada; os automáticos valem e
    são conferidos de novo em quem for sorteado (`skipped`).
  - `joinRaffle` recusa com `details.reason = 'invite_only'`.
  - Portal e app (13/12/2026): sem botão "Participar". O escolhido (tem entrada, `participating`)
    vê o número da sorte com o aviso "Você foi incluído neste sorteio pela equipe nexaGO."; quem
    não foi escolhido vê "Este sorteio é só para atletas convidados pela equipe nexaGO.", sem a
    lista de requisitos. A etiqueta da modalidade é "Atletas escolhidos". Cliente antigo lê o
    valor como `signup`: o escolhido vê a própria entrada e quem toca em participar recebe a
    recusa acima.

`getRaffleEligibility` devolve também `entryMode` e `participating: boolean`
(`signup`: tem entrada; `everyone`: cumpre tudo e tem cadastro concluído). Em `everyone`,
`checks` ganha um item extra `{requirementId: 'app_installed', met, progress: null}`, com o
rótulo "Ter o app nexaGO instalado" (CTA: baixar o app); `entry` é sempre `null`.

## Firestore

Base: `artifacts/{projectId}/public/data/`.

### `raffles/{raffleId}` — leitura pública fora de rascunho (rascunho: só admin); escrita só por callable

`raffleId`: 10 caracteres `[a-zA-Z0-9]` (link curto).

```
id: string
title: string                       // 3..80
description: string                 // 0..1000
coverUrl: string | null
status: 'draft' | 'open' | 'closed' | 'drawn' | 'cancelled'
entryMode?: 'signup' | 'everyone' | 'selected'   // ausente = 'signup'
closesAt: Timestamp                 // fim das inscrições
drawAt: Timestamp | null            // informativo ("resultado em…")
prizes: RafflePrize[]               // 1..10
requirements: RaffleRequirement[]   // 0..10
referral: { enabled: boolean, ticketsPerReferral: number (1..5), maxBonusTickets: number (1..50) }
alternates: number                  // 0..10 suplentes
entrantCount: number
ticketCount: number
nextLuckyNumber: number             // começa em 1
winners: RaffleWinner[]             // vazio até o sorteio
alternatesList: RaffleAlternate[]   // vazio até o sorteio
drawProof: { entriesDigest: string, entrantCount: number, ticketCount: number } | null
log: RaffleLogEntry[]               // append-only, hash encadeado
genesisHash: string, headHash: string
publishedAt, closedAt, drawnAt, cancelledAt: Timestamp | null
cancelReason: string | null
createdAt, updatedAt: Timestamp
```

```
RafflePrize { id, name (1..80), quantity (1..20), sponsorName: string | null, imageUrl: string | null }

RaffleRequirement {
  id: string,
  kind: 'profile_complete' | 'phone_verified' | 'sport' | 'location' |
        'min_tournaments' | 'min_bookings' | 'account_before' | 'gender' | // automáticos
        'follow' | 'post_tag' | 'comment' | 'custom',                   // declarados
  sports: string[] | null,     // 'sport': códigos de `sports/catalog.json` (ex. 'beachTennis'); casa com qualquer um das chaves de `users/{uid}.sportOnboarding.levelsBySport`
  state: string | null,        // 'location': UF, 2 letras
  city: string | null,         // 'location': opcional
  min: number | null,          // 'min_tournaments' | 'min_bookings': 1..50
  before: Timestamp | null,    // 'account_before': conta criada até
  handle: string | null,       // 'follow' | 'post_tag': "@perfil" normalizado
  url: string | null,          // 'comment': link do post
  text: string | null,         // 'custom': obrigatório; observação nos demais
  gender?: 'M' | 'F' | null    // 'gender' (08/12/2026): confere `users/{uid}.gender` ("Masculino"/"M"…,
                               // régua de `normalizeAthleteGenderBucket`); sem gênero no cadastro não passa.
                               // Ausente nos sorteios salvos antes.
}

RaffleWinner {
  slot: number,                // posição em winners
  prizeId: string,
  uid, publicName, photoUrl: string | null, luckyNumber: number | null, tickets,
  status: 'pending' | 'delivered' | 'disqualified',
  fromAlternate: boolean,
  reason: string | null,       // motivo da desclassificação
  resolvedAt: Timestamp | null
}
RaffleAlternate { uid, publicName, photoUrl, luckyNumber, tickets, promoted: boolean }

RaffleLogEntry {
  index (1-based), at: Timestamp, hash,
  kind: 'published' | 'closed' | 'drawn' | 'skipped' | 'delivered' | 'disqualified' | 'promoted' | 'cancelled',
  uid: string | null, prizeId: string | null, detail: string | null
}
```

Rótulos (PT, iguais nos três clientes):

| kind | Texto |
|---|---|
| profile_complete | Ter cadastro completo no nexaGO |
| phone_verified | Ter o telefone verificado |
| sport | Jogar {esportes, "ou"} |
| location | Morar em {cidade}/{UF} (ou "no {UF}") |
| min_tournaments | Ter jogado {min} torneio(s) pelo nexaGO |
| min_bookings | Ter feito {min} reserva(s) de quadra pelo nexaGO |
| account_before | Ter conta no nexaGO criada até {dd/mm/aaaa} |
| gender | Ser do gênero masculino/feminino no cadastro |
| follow | Seguir {handle} |
| post_tag | Postar e marcar {handle} |
| comment | Comentar no post ({url}) |
| custom | {text} |

`entriesDigest` = sha256 das linhas `"{uid}:{tickets}"` ordenadas por uid, unidas por `\n`.

Cadeia (`functions/src/raffle-log.ts`):
`genesisHash = sha256("nexago:sorteio:" + raffleId)`;
`hash = sha256([prevHash, index, kind, uid, prizeId, detail, at.toMillis()].join("\u0000"))`,
`null` como `"\u0001"`.

### `raffles/{raffleId}/entries/{uid}` — leitura: o próprio atleta e admin; escrita só por callable

```
uid, displayName, publicName, photoUrl: string | null
luckyNumber: number
tickets: number                     // 1 + bônus de indicação (com teto)
refCode: string                     // 6 caracteres [A-Z0-9], único no sorteio
referredBy: string | null           // uid de quem indicou
referralCount: number
instagramHandle: string | null
declarations: { [requirementId]: Timestamp }
addedBy?: string                    // só no `selected`: uid da equipe que escolheu o atleta
createdAt, updatedAt
```

## Callables (região: `CLIENT_FACING_REGIONS`)

Admin — `callerCanAccessBackoffice` (claim `admin` ou `superAdmin`):

| Nome | Entrada | Efeito |
|---|---|---|
| `upsertRaffle` | `{raffleId?, entryMode?, title, description, coverUrl?, closesAt (ms), drawAt? (ms), prizes: [{id?, name, quantity, sponsorName?, imageUrl?}], requirements: [{id?, kind, sports?, state?, city?, min?, beforeMs?, handle?, url?, text?}], referral, alternates, participantUids? (só no `selected`)}` | Cria (rascunho) ou edita. Aberto: muda texto, capa, prêmios (nome, foto, apoiador, aumentar quantidade), estende `closesAt`, `drawAt`; requisitos/indicação/suplentes só sem participante. Devolve `{raffleId}`. |
| `publishRaffle` | `{raffleId}` | `draft → open`. Exige `closesAt` no futuro e 1+ prêmio. Log `published`. |
| `closeRaffle` | `{raffleId}` | `open → closed` antes do prazo. Log `closed`. |
| `cancelRaffle` | `{raffleId, reason}` | Qualquer status menos `drawn`. Log `cancelled`. |
| `drawRaffle` | `{raffleId}` | `open` com prazo vencido, ou `closed` → `drawn`. Sorteia ganhadores e suplentes, grava `drawProof`, log `closed` (se vier de open) + `skipped`* + `drawn` por ganhador. Push `raffle_won`. Devolve `{winners, alternates}`. |
| `resolveRaffleWinner` | `{raffleId, slot, outcome: 'delivered' \| 'disqualified', reason?}` | Só a partir de `pending`. `disqualified` exige `reason` e promove o próximo suplente não usado para o mesmo prêmio (log `disqualified` + `promoted`, push `raffle_won`). |

Atleta:

| Nome | Entrada | Efeito |
|---|---|---|
| `getRaffleEligibility` | `{raffleId}` | `{checks: [{requirementId, met: boolean \| null, progress: string \| null}], eligible: boolean, entry: Entry \| null}`. `met: null` = declarado (o cliente pergunta). `eligible` considera só os automáticos. |
| `joinRaffle` | `{raffleId, declaredRequirementIds: string[], instagramHandle?, ref?}` | Confere status/prazo, requisitos automáticos, todos os declarados; `follow`/`post_tag`/`comment` exigem `instagramHandle` (também gravado em `users/{uid}.instagramHandle`). Idempotente: quem já entrou recebe a entrada existente. Devolve `{entry, alreadyJoined}`. Erros (`failed-precondition`, `details.reason`): `not_open`, `closed`, `requirements_unmet` (com `details.unmet: string[]`), `missing_declarations`, `missing_instagram`. |

Notificação (`deliverNotificationToUser`): tipo `raffle_won`,
`data: {raffleId, url: '/sorteios/{id}', webUrl: '/sorteios/{id}'}`.

## Rotas

- Portal do atleta: `/sorteios/:raffleId` **pública** (sem `authGuard`), lê o doc público;
  com sessão, mostra os requisitos do atleta (`getRaffleEligibility`) e entra (`joinRaffle`).
  Sem sessão, "Quero participar" vai para o cadastro/login com `redirect` de volta e o `ref`
  preservado. `/sorteios` lista os abertos (com login).
- App: `/sorteios` (lista) e `/sorteios/:raffleId` (detalhe); deep link de
  `atleta.nexago.com.br/sorteios/*` (Android manifest + `resolveAppDeepLinkPath`). O AASA do
  iOS **não** ganha `/sorteios/*` neste PR: reivindicar antes do app com a rota estar nas lojas
  entregaria o link a um app que não sabe abri-lo.
- Backoffice: `/painel/sorteios` (lista), `/painel/sorteios/novo`, `/painel/sorteios/:id` (editor), `/painel/sorteios/:id/console` — o backoffice inteiro vive sob `/painel`.
