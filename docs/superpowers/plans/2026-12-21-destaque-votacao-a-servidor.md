# Votação do destaque · Parte A: servidor, rules e índices — plano

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cloud Functions, rules e índices que abrem, recebem, recontam, fecham e anunciam a votação do destaque por categoria.

**Architecture:** Regras puras num módulo testado (`tournament-voting-logic.ts`); I/O em três módulos finos (dados, callables, ciclo de vida). Cada voto é um documento; uma função agendada reconta a cada minuto e faz as transições por tempo; o fechamento pela final e a abertura pela chave publicada entram como ganchos nas funções que já existem.

**Tech Stack:** TypeScript, firebase-functions v2 (`onCall`, `onSchedule`), Firestore Admin, `node:test`, `@firebase/rules-unit-testing`.

**Spec:** `docs/superpowers/specs/2026-12-21-destaque-da-categoria-votacao-design.md`

Planos irmãos (consomem as interfaces daqui): B `2026-12-21-destaque-votacao-b-painel-telao-overlay.md`, C `2026-12-21-destaque-votacao-c-portal-atleta.md`, D `2026-12-21-destaque-votacao-d-app.md`. A Parte A vem primeiro.

## Global Constraints

- Peso: atleta da categoria = **3**; público = **1**. Fixo, sem configuração.
- Parcial pública só na fase `open`, em % inteiros dos pontos (top 3 + "outros"). Fora de `open`, o documento público **não leva número nenhum**.
- Reta final = a partida final da categoria (`isFinalMatchType`) tem `teamAId` e `teamBId` preenchidos.
- Rede de segurança: fecha em `tournamentOverAtMs(endAt)` (meia-noite SP após o último dia).
- Anúncio automático **2 horas** depois do fechamento.
- Fechou não reabre. Cancelada não reabre.
- Desempate: mais votos de atleta, depois melhor colocação; persistindo, **prêmio dividido** (todos os empatados vencem).
- Conta criada antes de `firstOpenedAt` vota direto; depois, só com `users/{uid}.phoneVerified === true`.
- Um voto por `phoneIdentityKey` por categoria (exceção de nascimentos diferentes de `isSameAthlete`).
- Callables em `{region: CLIENT_FACING_REGIONS}`; gestão = `assertCanManageTournament`.
- **`firestore.rules` tem 260.201 bytes e o teto do deploy é 262.144 (256 KiB).** As regras novas cabem em ~600 bytes: sem comentários, e tudo que é só servidor fica fora (negação padrão).
- Chave de lançamento: `appConfig/tournamentVoting.enabled`. Desligada, `saveTournamentVotingConfig` recusa ligar votação.
- A lista de candidatos (nome, foto, "dupla com X") vai no standings público: `public_profiles` exige login e o link do QR abre sem login.
- Nenhuma escrita em `tournaments/{id}`: tudo em `tournamentVoting/**` e `votingAwards/**`.
- Strings de UI/push em português; código em inglês. Commits sem linha de co-autoria.

## Review Focus

1. Voto chegando no instante do fechamento → a apuração final é a lida dentro do fechamento; voto depois de `closed` recebe `failed-precondition` ("A votação já fechou").
2. Atleta removido da categoria depois de receber votos → votos nele são descartados na contagem; quem votou nele vê a tela de votar de novo (sem voto válido).
3. Recontagem rodando em paralelo com o fechamento → a recontagem nunca escreve parcial numa categoria que já está `closed` (lê a fase na transação).
4. Mesmo celular em duas contas, uma confirmada e outra não → a confirmada fica com o voto (`takeover`); duas não confirmadas → a segunda é recusada.
5. Categoria feminina, masculina e mista → "jogadora" só quando `categoryRequiredGenderBucket` = `"F"`; mista usa o texto do organizador.

Cada linha tem teste na task dona (Tasks 1, 3 e 4).

## Dados (contrato com as Partes B, C e D)

Coleção raiz `tournamentVoting/{tournamentId}`:

```ts
// tournamentVoting/{tid}
interface VotingConfigDoc {
  enabled: boolean;
  awardName: string;                       // "Melhor jogador da competição"
  categories: Record<string, {enabled: boolean; prizeText: string; customAwardName: string | null}>;
  firstOpenedAt: Timestamp | null;
  updatedAt: Timestamp; updatedBy: string;
}
// tournamentVoting/{tid}/votingStandings/{categoryId}   (público)
type VotingPhase = "waiting" | "open" | "final_stretch" | "closed" | "announced" | "cancelled";
interface VotingStandingsDoc {
  tournamentId: string; categoryId: string; phase: VotingPhase;
  awardLabel: string; prizeText: string;
  candidateCount: number; voterCount: number;
  candidates: {uid: string; teamId: string; name: string; photoUrl: string | null; teamLabel: string}[]; // sempre (exceto "cancelled"); `public_profiles` exige login, e o W1 é sem login
  leaders: {uid: string; name: string; photoUrl: string | null; teamLabel: string; pct: number}[]; // só em "open"
  othersCount: number; othersPct: number;                                                         // só em "open"
  winners: {uid: string; name: string; photoUrl: string | null; teamLabel: string; pct: number}[]; // só em "announced"
  sharedPrize: boolean;                                                                            // só em "announced"
  finalRows: {uid: string; name: string; pct: number}[];                                           // "Como ficou", só em "announced"
  athleteVoters: number; athleteTotal: number; publicVoters: number;                              // só em "announced"
  openedAt: Timestamp | null; closedAt: Timestamp | null; announcedAt: Timestamp | null; updatedAt: Timestamp;
}
// tournamentVoting/{tid}/votingTallies/{categoryId}     (gestão)
interface VotingTallyDoc {
  rows: {uid: string; name: string; teamLabel: string; placement: number; points: number; athleteVotes: number; publicVotes: number; pct: number}[];
  totalPoints: number; athleteVoters: number; athleteTotal: number; publicVoters: number;
  newAccountVoters: number;                // contas criadas depois da abertura que votaram (com SMS)
  winnerUids: string[]; sharedPrize: boolean;
  closedBy: "final" | "deadline" | null; closedAt: Timestamp | null; updatedAt: Timestamp;
}
// tournamentVoting/{tid}/votingBallots/{categoryId}_{uid}   (só o dono lê)
interface VotingBallotDoc {
  categoryId: string; voterUid: string; candidateUid: string; weight: 1 | 3;
  phoneKey: string; pendingPhone: boolean; newAccount: boolean;   // newAccount = conta criada depois de firstOpenedAt
  createdAt: Timestamp; updatedAt: Timestamp;
}
// tournamentVoting/{tid}/votingPhoneLocks/{categoryId}_{phoneKey}  (só servidor)
interface VotingPhoneLockDoc { voterUid: string; verified: boolean; }
// votingAwards/{tid}_{categoryId}_{uid}   (público; selo no perfil)
interface VotingAwardDoc {
  uid: string; tournamentId: string; tournamentName: string; categoryId: string; categoryName: string;
  awardLabel: string; prizeText: string; sharedPrize: boolean; sportCode: string; year: number; announcedAt: Timestamp;
}
```

Callables:

| Nome | Entrada | Saída | Quem |
|---|---|---|---|
| `saveTournamentVotingConfig` | `{tournamentId, enabled, awardName, categories}` | `{opened: string[], cancelled: string[]}` | gestão |
| `castTournamentVote` | `{tournamentId, categoryId, candidateUid}` | `{status: "counted" \| "pending_phone", weight: 1 \| 3}` | conta logada |
| `announceTournamentVoting` | `{tournamentId, categoryId}` | `{announced: true}` | gestão |

Erros (`HttpsError`, com `details.reason`): `voting_closed`, `not_candidate`, `self_vote`, `teammate_vote`, `phone_taken`, `voting_disabled`, `flag_off`, `not_closed`.

Push (`deliverNotificationToUser`), `data` sempre com `tournamentId` e `categoryId`:

| type | Para | url (app) | webUrl (portal) |
|---|---|---|---|
| `tournament_voting_closed` | gestão (`tournamentManagerUids`) | `/painel/eventos/{tid}/destaque/{cat}` | — |
| `tournament_voting_result` | quem votou (voto não pendente) | `/torneios/{tid}/destaque/{cat}` | `/votacao/{tid}/{cat}` |
| `tournament_voting_winner` | cada vencedor | `/torneios/{tid}/destaque/{cat}` | `/votacao/{tid}/{cat}` |

---

### Task 1: Regras puras da votação

**Files:**
- Create: `functions/src/tournament-voting-logic.ts`
- Test: `functions/src/tournament-voting-logic.test.ts`

**Interfaces:**
- Produces (todas exportadas):
  - `ATHLETE_VOTE_WEIGHT = 3`, `PUBLIC_VOTE_WEIGHT = 1`, `AUTO_ANNOUNCE_MS = 2 * 60 * 60 * 1000`
  - `type Candidate = {uid: string; teamId: string; name: string; photoUrl: string | null; teamLabel: string}`
  - `voteWeight(voterUid: string, candidates: readonly Candidate[]): 1 | 3`
  - `checkVoteTarget(voterUid: string, candidateUid: string, candidates: readonly Candidate[]): {ok: true} | {ok: false; reason: "not_candidate" | "self_vote" | "teammate_vote"}`
  - `voterGate(input: {accountCreatedMs: number | null; firstOpenedAtMs: number | null; phoneVerified: boolean}): "ok" | "needs_phone"`
  - `resolvePhoneLock(existing: {voterUid: string; verified: boolean} | null, incoming: {voterUid: string; verified: boolean}): "free" | "same" | "reject" | "takeover"`
  - `type BallotLike = {voterUid: string; candidateUid: string; weight: 1 | 3; pendingPhone: boolean}`
  - `tallyBallots(ballots: readonly BallotLike[], candidates: readonly Candidate[], placement: ReadonlyMap<string, number>): TallyRow[]` onde `TallyRow = {uid; name; teamLabel; placement; points; athleteVotes; publicVotes; pct}`
  - `pickWinners(rows: readonly TallyRow[]): {winnerUids: string[]; sharedPrize: boolean}`
  - `percentages(points: readonly number[]): number[]`
  - `publicLeaders(rows: readonly TallyRow[], top = 3): {leaders: TallyRow[]; othersCount: number; othersPct: number}`
  - `nextPhase(input: {phase: VotingPhase; bracketPublished: boolean; finalHasBothTeams: boolean; finalCompleted: boolean; nowMs: number; overAtMs: number | null; closedAtMs: number | null}): VotingPhase`
  - `awardLabel(awardName: string, genderBucket: "M" | "F" | null, customAwardName: string | null): string`
  - `placementFromMatches(matches: readonly {matchType: string; status: unknown; teamAId: string; teamBId: string; winnerId: string}[]): Map<string, number>` (teamId → colocação)

- [ ] **Step 1: Escrever os testes que falham** — um `describe` por função, com estes casos exatos:
  - `voteWeight`: votante candidato → 3; votante fora → 1.
  - `checkVoteTarget`: em si → `self_vote`; colega de equipe (mesmo `teamId`) → `teammate_vote`; uid fora → `not_candidate`; outro → ok.
  - `voterGate`: criada 1 ms antes de `firstOpenedAt` → ok; depois e sem SMS → `needs_phone`; depois com SMS → ok; `firstOpenedAtMs` null → ok; `accountCreatedMs` null → `needs_phone` salvo SMS.
  - `resolvePhoneLock`: null → `free`; mesmo uid → `same`; outro uid, existente não confirmado e entrante confirmado → `takeover`; os demais → `reject`.
  - `tallyBallots`: pendentes e votos em não-candidato não contam; pontos = soma dos pesos; ordenado por pontos desc, depois `athleteVotes` desc, depois `placement` asc; `pct` soma 100.
  - `percentages([52,41,22,16,12])` → `[36,29,15,11,8]` (maior resto; soma 100); `percentages([])` → `[]`; todos zero → zeros.
  - `pickWinners`: líder isolado → 1 vencedor, `sharedPrize` false; empate em pontos desempata por `athleteVotes`; depois por `placement`; empate em tudo → todos os empatados, `sharedPrize` true; sem votos → `[]`.
  - `publicLeaders`: top 3 e "outros" com contagem e % somados.
  - `nextPhase`: `waiting` + publicada → `open`; `open` + duas equipes na final → `final_stretch`; `open|final_stretch` + final concluída → `closed`; `open` com `nowMs >= overAtMs` → `closed`; `closed` com `nowMs >= closedAtMs + AUTO_ANNOUNCE_MS` → `announced`; `closed`/`announced`/`cancelled` nunca voltam.
  - `awardLabel("Melhor jogador da competição","F",null)` → `"Melhor jogadora da competição"`; `"M"` → igual; `null` com custom `"Melhor atleta da competição"` → custom; `null` sem custom → `awardName`.
  - `placementFromMatches`: vencedor da final 1, perdedor 2, vencedor da disputa de 3º 3, perdedor 4, demais equipes ausentes do mapa (tratadas como 5 por `tallyBallots`); sem disputa de 3º, os dois perdedores de semifinal ficam 3.

- [ ] **Step 2: Rodar e ver falhar** — `cd functions && npm run build && node --test lib/tournament-voting-logic.test.js` → FAIL (módulo inexistente; o `tsc` falha no import).
- [ ] **Step 3: Implementar** as funções em `functions/src/tournament-voting-logic.ts`. `percentages` usa o método do maior resto. `placementFromMatches` usa `isFinalMatchType` e `isMatchCompleted`; disputa de 3º = `normalizeMatchType(matchType) === "third place"` (o banco grava `Third Place` e `THIRD_PLACE`; a normalização cobre os dois). Sem disputa de 3º, os perdedores das partidas cujo vencedor jogou a final ficam 3. Abaixo do pódio, todos empatam em 5 (não usar `bracket-placement-tiers.ts`: degrau por fase não é critério de desempate aqui).
- [ ] **Step 4: Rodar e ver passar** — mesmo comando → PASS.
- [ ] **Step 5: Commit** — `git add functions/src/tournament-voting-logic*.ts && git commit -m "feat(votacao): regras puras da votação do destaque"`

### Task 2: Rules, índices e chave de lançamento

**Files:**
- Modify: `firestore.rules` (junto do bloco `tournamentPredictions`, ~linha 4250)
- Modify: `firestore.indexes.json`
- Create: `functions/test/tournament-voting.rules.test.mjs`
- Create: `functions/scripts/set-tournament-voting-flag.js` (cópia de `set-tournament-reviews-flag.js`, doc `appConfig/tournamentVoting`)
- Create: `functions/src/tournament-voting-config.ts` (`TOURNAMENT_VOTING_CONFIG_PATH = "appConfig/tournamentVoting"`, `loadTournamentVotingFlag(db): Promise<boolean>`, `parseTournamentVotingFlag(raw): boolean`, no molde de `tournament-review-config.ts`)

**Interfaces:**
- Produces: as regras de leitura que B, C e D usam; `loadTournamentVotingFlag`.

- [ ] **Step 1: Teste de rules que falha** com estes casos: anônimo lê `tournamentVoting/t1` e `votingStandings/c1` (permitido) e `votingAwards/x` (permitido); ninguém escreve em nenhum deles; `votingTallies/c1` lido pelo dono (`managerId`) e por staff `manager` ativo (permitido), por staff `media` e por outro usuário (negado); `votingBallots/c1_u1` lido por `u1` (permitido) e por `u2` (negado); `votingPhoneLocks/*` negado para todos.
- [ ] **Step 2: Rodar e ver falhar** — `cd functions && npm run test:rules` → os casos permitidos falham. (Porta 8080 ocupada: rodar com `FIRESTORE_EMULATOR_HOST=127.0.0.1:<porta>` e projectId próprio.)
- [ ] **Step 3: Escrever as regras**, sem comentários:

```
match /tournamentVoting/{t} {
  allow read: if true;
  match /votingStandings/{c} { allow read: if true; }
  match /votingTallies/{c} { allow read: if isTournamentOwner(t) || isTournamentStaff(t, ['manager']); }
  match /votingBallots/{b} { allow read: if request.auth != null && resource.data.voterUid == request.auth.uid; }
}
match /votingAwards/{a} { allow read: if true; }
```

  Em `firestore.indexes.json`: índice composto `votingAwards` (`uid` ASC, `announcedAt` DESC) e `fieldOverrides` para `votingStandings.phase` com escopo `COLLECTION_GROUP` (ASC).
- [ ] **Step 4: Rodar e ver passar** — `npm run test:rules` → PASS. Conferir o tamanho: `wc -c firestore.rules` < 262144.
- [ ] **Step 5: Teste unitário de `parseTournamentVotingFlag`** (`functions/src/tournament-voting-config.test.ts`: `{enabled:true}` → true; ausente/`"true"`/null → false), rodar, passar.
- [ ] **Step 6: Commit** — `feat(votacao): rules, índices e chave de lançamento`

### Task 3: Dados da votação (candidatos, votos e apuração)

**Files:**
- Create: `functions/src/tournament-voting-data.ts`
- Test: `functions/test/tournament-voting-data.callables.test.mjs` (emulador, molde dos `*.callables.test.mjs`)

**Interfaces:**
- Consumes: Task 1 inteira.
- Produces:
  - `votingPaths(tournamentId)` → `{config, standings(cat), tallies(cat), ballot(cat, uid), phoneLock(cat, key), award(cat, uid)}` (strings de caminho)
  - `loadCategoryCandidates(db, projectId, tournamentId, categoryId): Promise<Candidate[]>` — equipes `where tournamentId == && categoryId == && registrationPaid == true`, membros por `extractTeamMemberUids`, nome/foto de `public_profiles/{uid}` (`nickname` ou `fullName`; `photoURL` ou `avatarUrl`), `teamLabel` = "dupla com X" / "equipe com X e Y" (nomes dos colegas)
  - `loadCategoryPlacement(db, projectId, tournamentId, categoryId): Promise<Map<string, number>>` — por candidato (via `teamId`), a partir de `placementFromMatches`
  - `finalMatchState(db, projectId, tournamentId, categoryId): Promise<{hasBothTeams: boolean; completed: boolean}>`
  - `computeTally(db, projectId, tournamentId, categoryId): Promise<{rows: TallyRow[]; ballots: BallotLike[]; candidates: Candidate[]; athleteVoters: number; publicVoters: number; newAccountVoters: number}>`
  - `writeOpenStandings(db, tournamentId, categoryId, tally, base)` e `writeTally(db, tournamentId, categoryId, tally, extra)` — escrevem só os campos permitidos pela fase (Global Constraints)

- [ ] **Step 1: Testes de emulador que falham**: semeia torneio com 2 equipes pagas e 1 não paga → `loadCategoryCandidates` devolve só os 4 atletas pagos, com `teamLabel` certo; trio por `memberUids` → 3 candidatos; `computeTally` com votos pendentes e em atleta removido → não contam; `writeOpenStandings` em fase `final_stretch` → documento sem `leaders`/`othersPct`, mas com `candidates`.
- [ ] **Step 2: Rodar e ver falhar** — `cd functions && npm run build && npm run test:callables` → FAIL.
- [ ] **Step 3: Implementar** `tournament-voting-data.ts` (I/O fino; regra fica na Task 1).
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): leitura de candidatos e apuração`

### Task 4: Callables (configurar, votar, anunciar)

**Files:**
- Create: `functions/src/tournament-voting-callables.ts`
- Modify: `functions/src/index.ts` (exportar os três, junto de `submitBracketPrediction`, ~linha 1015)
- Test: `functions/test/tournament-voting.callables.test.mjs`

**Interfaces:**
- Consumes: Tasks 1–3; `assertCanManageTournament`, `findCategory`, `categoryRequiredGenderBucket`, `isQualifyCategory`, `phoneIdentityKey`, `isSameAthlete`, `getAuth().getUser(uid).metadata.creationTime`.
- Produces: os três callables da tabela; `openCategoryVoting(db, projectId, tournamentId, categoryId): Promise<boolean>` (idempotente: `waiting` → `open`, grava `firstOpenedAt` se nulo; devolve se abriu) e `announceCategoryVoting(db, projectId, tournamentId, categoryId, by: "organizer" | "auto"): Promise<void>` exportados para a Task 5.

- [ ] **Step 1: Testes de emulador que falham**:
  - `saveTournamentVotingConfig`: não-gestão → `permission-denied`; flag desligada e `enabled:true` → `failed-precondition` reason `flag_off`; categoria qualify → ignorada; categoria com chave publicada ligada → `opened` contém ela e o standings vai a `open`; categoria aberta desligada → `cancelled` contém ela, fase `cancelled`; categoria `closed` não muda; `prizeText` e `awardName` editáveis com a categoria aberta.
  - `castTournamentVote`: sem login → `unauthenticated`; fase `waiting`/`closed` → `voting_closed`; em si → `self_vote`; no parceiro → `teammate_vote`; atleta vota na categoria dele → `weight 3`; público → `weight 1`; conta criada depois da abertura sem SMS → `{status:"pending_phone"}` e ballot `pendingPhone:true`; com SMS → `counted`; trocar o voto mantém 1 ballot com o candidato novo; segundo uid com mesmo telefone → `phone_taken`; segundo uid confirmado contra primeiro não confirmado → `counted` e o ballot do primeiro apagado.
  - `announceTournamentVoting`: fase `open` → `not_closed`; fase `closed` → `announced`, standings com `winners`, `finalRows`, `sharedPrize`; um `votingAwards` por vencedor; push `tournament_voting_result` para votantes e `tournament_voting_winner` para vencedores (verificar `users/{uid}/notifications`).
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.** `castTournamentVote` grava ballot e lock numa transação que relê a fase do standings. `awardLabel` usa `categoryRequiredGenderBucket(findCategory(...))`. `announceCategoryVoting` monta o `VotingAwardDoc` com `tournamentName`, `categoryName`, `sportCode` e `year` do torneio.
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): callables de configurar, votar e anunciar`

### Task 5: Ciclo de vida (abrir pela chave, fechar pela final, recontar a cada minuto)

**Files:**
- Create: `functions/src/tournament-voting-lifecycle.ts`
- Modify: `functions/src/organizer-category-ops.ts` (depois do commit da chave publicada, ~linha 1124, ao lado de `notifyBracketPublishedAthletes`)
- Modify: `functions/src/organizer-match-ops.ts` (`tryCompleteTournamentAfterFinal`, ~linha 341, logo depois de gravar `bracketStatus: "completed"`)
- Modify: `functions/src/index.ts`
- Test: `functions/test/tournament-voting-lifecycle.callables.test.mjs`

**Interfaces:**
- Consumes: Tasks 1–4.
- Produces: `closeCategoryVoting(db, projectId, tournamentId, categoryId, by: "final" | "deadline"): Promise<boolean>`; `tournamentVotingRecount = onSchedule({schedule: "* * * * *", timeZone: EVENT_TIME_ZONE, timeoutSeconds: 120, secrets: [WEB_PUSH_PUBLIC_KEY, WEB_PUSH_PRIVATE_KEY, WEB_PUSH_SUBJECT]})`.

- [ ] **Step 1: Testes que falham**:
  - publicar a chave de categoria com votação ligada → standings `open`; sem votação → nada.
  - concluir a final → `closed`, `closedBy:"final"`, tally com `winnerUids`, push `tournament_voting_closed` para a gestão; concluir de novo (placar corrigido) → nada muda.
  - recontagem: `open` com votos → `leaders` atualizados; final com duas equipes → `final_stretch` sem números no público; `endAt` vencido → `closed` com `closedBy:"deadline"`; `closed` há mais de 2 h → `announced`; ballot pendente cujo usuário confirmou SMS → passa a contar.
  - recontagem nunca escreve parcial numa categoria já `closed` (fechar entre a leitura e a escrita).
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.** Os ganchos chamam `openCategoryVoting`/`closeCategoryVoting` em `try/catch` com log: falha da votação nunca derruba a chave nem a conclusão da final. A recontagem acha as categorias com `collectionGroup("votingStandings").where("phase", "in", ["open", "final_stretch", "closed"])` e aplica `nextPhase`.
- [ ] **Step 4: Rodar e ver passar.** Depois, a suíte toda: `npm run lint && npm test`.
- [ ] **Step 5: Commit** — `feat(votacao): abertura, fechamento e recontagem automáticos`

## Release (Parte A)

Deploy de rules, índices e functions no DEV (`volley-track-dev-4596c`) com a chave `appConfig/tournamentVoting` **desligada**. A chave só é ligada depois que o build do app com a Parte D estiver live nas duas lojas (ver Parte D).
