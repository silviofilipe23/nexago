# Torneio com qualify — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** uma categoria pode ter um qualify — categoria irmã cujos vencedores ganham N vagas na chave
principal — configurado no wizard do organizador, jogado com chave própria e promovido pelo servidor.

**Architecture:** o qualify é uma categoria comum em `categories[]` com `bracketFormat: "qualify_knockout"`.
O vínculo com a principal mora no mapa `tournaments/{id}.qualify`, fora de `categories[]`. Um construtor
novo monta N seções de eliminatória sem `Final`; uma sincronização idempotente cria (ou desfaz) as
inscrições dos classificados na principal. Um helper único responde "esta categoria é qualify?" e é
consultado por geração de chave, encerramento, ranking e inscrição.

**Tech Stack:** Cloud Functions v2 (TypeScript, `node:test`, `FakeFirestore` em
`functions/src/fake-firestore.test-helper.ts`), Angular (portais `organizer` e `athlete`, Karma/Jasmine).

**Spec:** `docs/superpowers/specs/2026-12-01-torneio-com-qualify-design.md`. Ler antes.

## Global Constraints

- Formato novo: exatamente `"qualify_knockout"`. Partidas do qualify: `matchType: "knockout"`,
  `qualify: true`, **nunca** `Final` nem `Third Place`.
- Vínculo: `tournaments/{id}.qualify[<qualifyCategoryId>] = { mainCategoryId, spots, directSpots }`, mais
  três campos que **só o servidor grava**: `promotedCount`, `withdrawn` (ids de inscrição do qualify),
  `promoteAll`. O portal grava com `setDoc(..., {merge: true})` e nunca manda esses três.
- Inscrição promovida: `isPaid: true`, `paidAmount: 0`, `waitlist: false`, `createdVia: "qualify"`,
  `qualifiedFrom: { categoryId, inscriptionId, teamId }`, id `qualify_<inscriptionId do qualify>`.
  Equipe promovida: id `qualify_<inscriptionId do qualify>` (o doc de equipe da dupla é reaproveitado
  entre torneios; o id da inscrição é único por torneio).
- Códigos de recusa (campo `reason` do `HttpsError`): `qualify_pending`, `qualify_not_needed`,
  `qualify_format_mismatch`, `main_bracket_published`, `qualify_draw_unsupported`, `qualify_promoted`.
- Casamento de categoria sempre por `findCategoryIndex` (`functions/src/tournament-category-capacity.ts`):
  inscrição legada grava nome no lugar do id.
- Retrocompatível: torneio sem mapa `qualify` se comporta exatamente como hoje. App publicado não muda.
- Strings de UI em português; código em inglês. Sem `console.log`; `logger.*` no servidor.
- Callables novas em `CLIENT_FACING_REGIONS`, com `assertCanManageTournament`.
- Testes: rodar só os arquivos novos/afetados.
  - Servidor: `cd functions && npm run build && node --test lib/<arquivo>.test.js`
  - Portal: `cd frontend && npx ng test organizer --watch=false --include='**/<arquivo>.spec.ts'`
    (trocar `organizer` por `athlete` na Parte C).
- Commits: `<type>: <descrição>` (feat, fix, test, refactor), um por tarefa.

## Desvios da spec (decididos neste plano)

- **O construtor mora em arquivo próprio** (`functions/src/qualify-bracket-builder.ts`), não dentro de
  `category-bracket-builders.ts`, que já passa de 800 linhas.
- **Folga com rodada única classifica sem jogo.** Com `k = 1`, o cabeça de uma seção com um time só não
  tem partida; ele sai em `directQualifiers`. O alvo da promoção é "vencedores da última rodada +
  `directQualifiers`", não só os vencedores.
- **O teto da principal muda por diferença**, não por valor absoluto: `+1` por promovida criada, `−1` por
  removida. Assim vaga extra e passe de vaga abertos na principal não são apagados. O wizard lê "vagas
  diretas" como `maxTeams − promotedCount`.
- **`withdrawn`** guarda o classificado removido pelo organizador, para a sincronização não recriá-lo.
- **Inscrição cruzada usa opção própria** (`entrantUids`) no guard, não `claimantUids`: esta última
  decide passe de vaga, e passá-la em pontos novos mudaria quem encontra passe.

## Ponto em aberto para o dono

A spec manda criar um doc de equipe novo para a principal ("um teamId = uma chave"). Consequência: no
ranking de **equipes**, que é chaveado pelo id da equipe, os pontos da chave principal caem num id
diferente do id histórico da dupla. É o mesmo custo que já existe hoje quando uma dupla joga duas
categorias do mesmo torneio (`functions/src/tournament-pair-team.ts:9-12`). O ranking por atleta não é
afetado. O plano segue a spec; trocar exigiria os leitores de campanha aceitarem o mesmo `teamId` em
duas categorias.

## Review Focus

1. Organizador edita o torneio pelo app publicado depois de configurar o qualify → o vínculo sobrevive e
   o qualify continua travando o sorteio da principal (Tarefa A1, teste do vínculo com categoria regravada).
2. Placar da última rodada corrigido depois da promoção, com a principal ainda sem chave → sai a
   promovida de quem perdeu, entra a de quem ganhou, teto inalterado (Tarefa A6).
3. Mesma correção com a principal já publicada → nada muda nas inscrições e `qualifyDrift` é gravado
   (Tarefa A6).
4. Sincronização rodando duas vezes seguidas (trigger duplicado do Firestore) → nenhuma inscrição ou
   equipe duplicada, teto sobe uma vez só (Tarefa A6).
5. Total de inscritos que não é múltiplo de N (9 equipes, 4 vagas) → toda partida a partir da 2ª rodada
   tem dois lados e nenhum `matchNumber` se repete (Tarefa A2).

---

# Parte A — Servidor

### Task A1: Helper do vínculo de qualify

**Files:**
- Create: `functions/src/qualify-link.ts`
- Test: `functions/src/qualify-link.test.ts`

**Interfaces:**
- Produces:
  ```ts
  export const QUALIFY_BRACKET_FORMAT = "qualify_knockout";
  export interface QualifyLink {
    qualifyCategoryId: string; mainCategoryId: string;
    spots: number; directSpots: number;
    promotedCount: number; withdrawn: string[]; promoteAll: boolean;
  }
  export function qualifyLinksOf(tournament: Record<string, unknown>): QualifyLink[];
  export function qualifyLinkOfQualifier(tournament: Record<string, unknown>, categoryKey: string): QualifyLink | null;
  export function qualifyLinkOfMain(tournament: Record<string, unknown>, categoryKey: string): QualifyLink | null;
  export function isQualifyCategory(tournament: Record<string, unknown>, categoryKey: string): boolean;
  ```

- [ ] **Step 1: Testes que falham** em `qualify-link.test.ts`:
  - `qualifyLinksOf` devolve `[]` para torneio sem `qualify`.
  - vínculo válido devolve `{spots: 4, directSpots: 12, promotedCount: 0, withdrawn: [], promoteAll: false}`
    quando o doc só tem `mainCategoryId`, `spots`, `directSpots`.
  - vínculo cuja categoria de qualify **ou** principal não existe em `categories[]` é ignorado.
  - vínculo com `spots < 1`, com `mainCategoryId` igual ao próprio qualify, ou cuja principal é ela mesma
    um qualify, é ignorado.
  - `isQualifyCategory(t, "Masculino B · Qualify")` é `true` quando a chave é o **nome** da categoria
    (inscrição legada).
  - **Review Focus 1:** `categories[]` regravado sem nenhum campo de qualify (só `id`, `categoryName`,
    `maxTeams`, `bracketFormat: "single_elimination"`) mantém `isQualifyCategory` em `true`.
  - `qualifyLinkOfMain` devolve o vínculo quando chamado com o id da principal e `null` com o do qualify.
- [ ] **Step 2:** `cd functions && npm run build && node --test lib/qualify-link.test.js` → FAIL (módulo inexistente).
- [ ] **Step 3: Implementar** as quatro funções. Resolver as duas categorias com `findCategoryIndex`;
  comparar por índice, não por string.
- [ ] **Step 4:** mesmo comando → PASS.
- [ ] **Step 5:** `git commit -m "feat(qualify): helper do vínculo de qualify no torneio"`

### Task A2: Construtor da chave do qualify

**Files:**
- Create: `functions/src/qualify-bracket-builder.ts`
- Test: `functions/src/qualify-bracket-builder.test.ts`

**Interfaces:**
- Consumes: `MatchDraft`, `standardSeedSlots` de `./category-bracket-builders`.
- Produces:
  ```ts
  export interface QualifyBracketShape { sections: number; rounds: number; sectionSize: number; }
  export function qualifyBracketShape(teamCount: number, spots: number): QualifyBracketShape;
  export interface QualifyBracket { matches: MatchDraft[]; directQualifiers: string[]; shape: QualifyBracketShape; }
  export function buildQualifyKnockoutMatches(teamIds: string[], spots: number): QualifyBracket;
  ```

Algoritmo (a assinatura e os testes não o determinam sozinhos):
1. `rounds` = menor `k ≥ 1` com `spots · 2^k ≥ teamCount`; `sectionSize = 2^k`; `sections = spots`.
2. Seeds em serpentina entre as seções: seed 1→seção 0, 2→seção 1, …, N→seção N−1, N+1→seção N−1,
   N+2→seção N−2, e assim por diante.
3. Dentro da seção, os times ocupam as posições de `standardSeedSlots(sectionSize)`; posição sem time é folga.
4. Rodada 1: partida só quando os dois lados têm time. Lado único avança direto para a posição
   correspondente da rodada 2 (ou, se `rounds === 1`, entra em `directQualifiers`).
5. Rodadas 2…k: toda partida existe; lado ainda indefinido fica vazio com
   `teamXDescription: "Vencedor Jogo #<matchNumber>"`.
6. `matchNumber` contínuo a partir de 1, ordenado por rodada, depois seção. `winnerAdvance =
   {matchNumber, teamSlot, round}` em toda partida que não é da rodada `k`. Rodada `k`: sem `winnerAdvance`.
7. Todo rascunho: `matchType: "knockout"`, `poolId: ""`, `isGroupMatch: false`.

- [ ] **Step 1: Testes que falham:**
  - `qualifyBracketShape(8, 4)` → `{sections: 4, rounds: 1, sectionSize: 2}`; `(16, 4)` → `rounds: 2`;
    `(9, 4)` → `rounds: 2`; `(6, 3)` → `rounds: 1`.
  - 8 times, 4 vagas: 4 partidas, todas `round === 1`, nenhuma com `winnerAdvance`, `directQualifiers` vazio.
  - 5 times, 4 vagas: 1 partida; `directQualifiers` = seeds 1, 2 e 3.
  - 16 times, 4 vagas: 12 partidas (8 na rodada 1, 4 na rodada 2); as 8 têm `winnerAdvance.round === 2`.
  - **Review Focus 5:** 9 times, 4 vagas: 5 partidas (1 na rodada 1, 4 na rodada 2); nas 4 da rodada 2
    cada lado tem `teamId` não vazio ou descrição `Vencedor Jogo #N`; `matchNumber` sem repetição.
  - seeds 1…N caem cada um numa seção diferente (16 times, 4 vagas: nenhum par entre seeds 1–4 pode se
    enfrentar; verificar seguindo `winnerAdvance`).
  - nenhum `matchType` normalizado igual a `final` ou `third place`, em qualquer dos casos acima.
  - `teamIds.length <= spots` lança `RangeError`.
- [ ] **Step 2:** `node --test lib/qualify-bracket-builder.test.js` → FAIL.
- [ ] **Step 3: Implementar** conforme o algoritmo.
- [ ] **Step 4:** → PASS.
- [ ] **Step 5:** `git commit -m "feat(qualify): construtor da chave de qualify em seções"`

### Task A3: Travas e despacho na geração de chave

**Files:**
- Create: `functions/src/qualify-guards.ts`, `functions/src/qualify-guards.test.ts`
- Modify: `functions/src/organizer-category-ops.ts` (`SUPPORTED_BRACKET_FORMATS` ~456;
  `runGenerateCategoryBracket` 528–935; `bracketMatchDoc` 129–165)
- Modify: `functions/src/draw-sessions.ts` (`createDrawSession`, 296+)
- Test: `functions/src/organizer-category-ops.qualify.test.ts`

**Interfaces:**
- Consumes: A1, A2; `categoryBracketPublished` de `./tournament-category-bracket-status`.
- Produces:
  ```ts
  export interface QualifyBlock { reason: string; message: string; }
  export function qualifyGenerationBlock(input: {
    tournament: Record<string, unknown>; categoryId: string; format: string; paidTeamCount: number;
  }): QualifyBlock | null;
  export function qualifyDrawSessionBlock(tournament: Record<string, unknown>, categoryId: string): QualifyBlock | null;
  ```

Regras de `qualifyGenerationBlock`, nesta ordem:

| Condição | `reason` | Mensagem |
|---|---|---|
| categoria é qualify e `format !== "qualify_knockout"`, ou não é qualify e `format === "qualify_knockout"` | `qualify_format_mismatch` | "Este formato não vale para esta categoria." |
| categoria é qualify e a chave da principal está publicada | `main_bracket_published` | "A chave principal já foi publicada. O qualify não pode mais ser regerado." |
| categoria é qualify e `paidTeamCount <= spots` | `qualify_not_needed` | "Há vagas para todos os inscritos. Use \"Classificar todos\"." |
| categoria é principal de um vínculo e o `bracketStatus` do qualify ≠ `"completed"` | `qualify_pending` | "Aguardando o fim do qualify para sortear a chave principal." |

`qualifyDrawSessionBlock`: categoria de qualify → `qualify_draw_unsupported` ("O sorteio ao vivo não está
disponível para o qualify."); principal com qualify pendente → `qualify_pending`.

- [ ] **Step 1: Testes que falham** em `qualify-guards.test.ts`: um por linha da tabela, mais torneio sem
  vínculo → `null` para qualquer formato atual; principal com qualify `completed` → `null`.
- [ ] **Step 2:** `node --test lib/qualify-guards.test.js` → FAIL.
- [ ] **Step 3: Implementar** as duas funções.
- [ ] **Step 4:** → PASS.
- [ ] **Step 5: Teste de fiação que falha** em `organizer-category-ops.qualify.test.ts`:
  - `SUPPORTED_BRACKET_FORMATS.has("qualify_knockout")` é `true`.
  - `bracketMatchDoc(draft, {…, qualify: true}).qualify === true`; sem a opção, a chave `qualify` não
    existe no doc.
- [ ] **Step 6: Ligar em `runGenerateCategoryBracket`:**
  - incluir `"qualify_knockout"` em `SUPPORTED_BRACKET_FORMATS`;
  - depois de montar `teamIds`, chamar `qualifyGenerationBlock` e lançar
    `HttpsError("failed-precondition", message, {reason})`;
  - para `qualify_knockout`: `matchDrafts = buildQualifyKnockoutMatches(teamIds, link.spots).matches`,
    `bracketMatchDoc` com `qualify: true`, e `bracketConfig` gravado como
    `{spots, sections, rounds, directQualifiers}`; `groupsPreview: []`.
  - `bracketMatchDoc` ganha `qualify?: boolean` no segundo parâmetro.
- [ ] **Step 7: Ligar em `createDrawSession`:** `qualifyDrawSessionBlock` logo após carregar o torneio.
- [ ] **Step 8:** `node --test lib/qualify-guards.test.js lib/organizer-category-ops.qualify.test.js` → PASS.
- [ ] **Step 9:** `git commit -m "feat(qualify): geração da chave de qualify e trava do sorteio da principal"`

### Task A4: Encerramento, avanço legado e ranking ignoram o qualify

**Files:**
- Modify: `functions/src/tournament-completion.ts`, `functions/src/organizer-match-ops.ts`
  (`advanceBracketWinnerInternal` 232–325; `tryCompleteTournamentAfterFinal` 328–389),
  `functions/src/league-ranking.ts` (`tryAwardLeagueStagePointsForMatch` 627),
  `functions/src/tournament-ranking.ts` (`tryAwardGlobalRankingForMatch` 591)
- Test: `functions/src/tournament-completion.test.ts` (acrescentar),
  `functions/src/qualify-exclusions.test.ts` (criar)

**Interfaces:**
- Consumes: `isQualifyCategory`, `qualifyLinksOf` (A1).
- Produces:
  ```ts
  // tournament-completion.ts
  export function completionCategoryIds(tournament: Record<string, unknown>): string[];
  // organizer-match-ops.ts
  export function usesLegacyBracketAdvance(match: Record<string, unknown>): boolean;
  ```

- [ ] **Step 1: Testes que falham:**
  - `completionCategoryIds` devolve só `["main"]` para torneio com categorias `main` e `q` ligadas por vínculo.
  - `allCategoryFinalsComplete(completionCategoryIds(t), matches)` é `true` com a `Final` de `main`
    concluída e o qualify sem nenhuma `Final`.
  - `usesLegacyBracketAdvance({qualify: true, round: 2, matchNumber: 9})` é `false`;
    `usesLegacyBracketAdvance({round: 1, matchNumber: 3})` é `true`.
  - com `FakeFirestore`: partida `knockout` concluída numa categoria de qualify →
    `tryAwardLeagueStagePointsForMatch` e `tryAwardGlobalRankingForMatch` devolvem
    `{awarded: false, teamsUpdated: 0}` e nenhum doc de ranking é escrito.
- [ ] **Step 2:** `node --test lib/tournament-completion.test.js lib/qualify-exclusions.test.js` → FAIL.
- [ ] **Step 3: Implementar:**
  - `tryCompleteTournamentAfterFinal` troca a montagem de `categoryIds` por `completionCategoryIds(tournamentData)`;
  - `advanceBracketWinnerInternal` devolve `{advanced: false}` antes do bloco `round + 1` quando
    `usesLegacyBracketAdvance(data)` é `false`;
  - as duas funções de ranking saem cedo logo após carregar o torneio.
- [ ] **Step 4:** → PASS. Rodar também `node --test lib/league-ranking*.test.js lib/tournament-ranking*.test.js`
  → PASS (nenhuma regressão).
- [ ] **Step 5:** `git commit -m "feat(qualify): qualify fora do encerramento, do avanço legado e do ranking"`

### Task A5: Teto da categoria por diferença

**Files:**
- Modify: `functions/src/tournament-category-capacity.ts`
- Test: `functions/src/tournament-category-capacity.test.ts` (acrescentar)

**Interfaces:**
- Produces:
  ```ts
  export function planCategoryCapacityShift(params: {
    categories: readonly unknown[] | null | undefined;
    categoryKey: string;
    delta: number;      // positivo ou negativo
    occupied: number;   // ocupação DEPOIS da mudança
  }): CategoryCapacityExpansion | null;
  ```

- [ ] **Step 1: Testes que falham:**
  - teto 12, `delta: +4`, `occupied: 10` → `{from: 12, to: 16}` e `maxTeams`/`spotsTotal`/`spots` iguais a 16.
  - teto 16, `delta: -1`, `occupied: 16` → `null` (nunca abaixo de quem está dentro).
  - teto 16, `delta: -1`, `occupied: 14` → `to: 15`.
  - `delta: 0`, categoria inexistente ou sem teto declarado → `null`.
  - o array de entrada não é alterado.
- [ ] **Step 2:** `node --test lib/tournament-category-capacity.test.js` → FAIL.
- [ ] **Step 3: Implementar** reaproveitando `writeCapacity`; `to = max(occupied, capacity + delta)`.
- [ ] **Step 4:** → PASS.
- [ ] **Step 5:** `git commit -m "feat(qualify): teto de categoria por diferença"`

### Task A6: Sincronização da promoção

**Files:**
- Create: `functions/src/qualify-promotion-plan.ts`, `functions/src/qualify-promotion-plan.test.ts`,
  `functions/src/qualify-promotion.ts`, `functions/src/qualify-promotion.test.ts`
- Modify: `functions/src/index.ts` (exportar `onQualifyMatchUpdatedSyncPromotion` e `organizerPromoteQualifiers`)

**Interfaces:**
- Consumes: A1, A5; `isMatchCompleted`, `isMatchCanceled` de `./match-status`;
  `categoryBracketPublished`; `artifactsMatchesPath`/`artifactsInscriptionsPath`/`artifactsTeamsPath`.
- Produces:
  ```ts
  // qualify-promotion-plan.ts (puro)
  export interface QualifyPromotionInput {
    link: QualifyLink;
    lastRound: number;                 // bracketConfig.rounds; 0 quando não há chave
    directQualifiers: string[];        // teamIds
    matches: Array<{round: number; status: unknown; winnerId: string}>;
    qualifyInscriptions: Array<{id: string; teamId: string; isPaid: boolean; waitlist: boolean; partnerPending: boolean}>;
    promotedInscriptionIds: string[];  // ids `qualify_<...>` existentes na principal
    mainBracketPublished: boolean;
  }
  export interface QualifyPromotionPlan {
    decided: boolean;
    toCreate: string[];                // ids de inscrição do QUALIFY a promover
    toRemove: string[];                // ids de inscrição promovida a apagar
    capacityDelta: number;             // toCreate.length - toRemove.length
    drift: boolean;
    qualifyBracketStatus: "published" | "completed" | null;  // null = não mexer
  }
  export function promotedInscriptionId(qualifyInscriptionId: string): string;
  export function promotedTeamId(qualifyTeamId: string): string;
  export function planQualifyPromotion(input: QualifyPromotionInput): QualifyPromotionPlan;
  export function shouldSyncQualifyPromotion(
    before: Record<string, unknown> | undefined, after: Record<string, unknown> | undefined): boolean;

  // qualify-promotion.ts
  export interface QualifySyncResult { created: number; removed: number; drift: boolean; decided: boolean; }
  export async function syncQualifyPromotion(
    db: Firestore, projectId: string, tournamentId: string, qualifyCategoryId: string,
    options?: {promoteAll?: boolean}): Promise<QualifySyncResult>;
  export const onQualifyMatchUpdatedSyncPromotion; // onDocumentUpdated("artifacts/{appId}/public/data/matches/{matchId}")
  export const organizerPromoteQualifiers;         // onCall: {tournamentId, categoryId, promoteAll?}
  ```

Regras de `planQualifyPromotion`:
- **Alvo.** Com `link.promoteAll`: toda inscrição do qualify elegível (paga, fora da fila, sem
  `partnerPending`). Sem ele: as inscrições cujo `teamId` é vencedor de partida da rodada `lastRound` ou
  está em `directQualifiers`. Em qualquer caso, menos as de `link.withdrawn`.
- **`decided`.** `promoteAll`, ou: `lastRound ≥ 1`, existe ao menos uma partida não cancelada na rodada
  `lastRound` **ou** `directQualifiers` não é vazio, e toda partida não cancelada dessa rodada está
  concluída com `winnerId`. Não decidido ⇒ alvo vazio.
- `toCreate` = alvo sem promovida; `toRemove` = promovida fora do alvo (sem contar as de `withdrawn`).
- `mainBracketPublished` e (`toCreate` ou `toRemove` não vazio) ⇒ `drift: true`, as duas listas esvaziadas,
  `capacityDelta: 0`, `qualifyBracketStatus: null`.
- Sem drift: `qualifyBracketStatus` é `"completed"` quando decidido, `"published"` quando não decidido e
  `lastRound ≥ 1`, `null` quando não há chave e não é `promoteAll`.

`shouldSyncQualifyPromotion`: `after.qualify === true` e mudou entre `before` e `after` qualquer um de:
`winnerId`, "está concluída", "está cancelada".

`syncQualifyPromotion` (transação única):
1. Lê torneio, partidas e inscrições do qualify, inscrições `createdVia == "qualify"` da principal.
   Com `options.promoteAll`, grava `qualify.<id>.promoteAll: true` antes de planejar.
2. Para cada `toCreate`: copia o doc da equipe do qualify para `teams/qualify_<inscriptionId do qualify>` com `categoryId`
   da principal e `registrationPaid: true`. Para dupla, os campos de identidade (`pairKey` e afins) ficam
   como `resolvePairTeamTx` (`functions/src/tournament-pair-team.ts:101`) deixa o doc da segunda
   categoria do mesmo torneio: o doc histórico da dupla precisa continuar sendo o escolhido por
   `pickPairTeamId` em torneios futuros. Cria a inscrição com os campos de "Global Constraints" mais
   `tournamentId`, `categoryId` da principal, `teamId` novo e, copiados da inscrição do qualify,
   `participantUids`, `captainUid`, `player1Id`, `teamSize`, `teamName`, `uniformByUid`. Usa `tx.set`
   (não `create`): rodar de novo regrava o mesmo doc.
3. Para cada `toRemove`: apaga a inscrição e a equipe promovida.
4. `capacityDelta ≠ 0`: `planCategoryCapacityShift` na principal; grava `categories` e
   `qualify.<id>.promotedCount` com o total resultante.
5. `qualifyBracketStatus` não nulo: grava `categoryOps[qualify].bracketStatus`. Com drift: grava
   `categoryOps[qualify].qualifyDrift: true`; sem drift: `FieldValue.delete()` nesse campo.
6. Fora da transação: push "Você se classificou para a chave principal" aos atletas das criadas, pelo
   mesmo helper de notificação que `runGenerateCategoryBracket` usa ao publicar.

- [ ] **Step 1: Testes puros que falham** (`qualify-promotion-plan.test.ts`):
  - 4 partidas da última rodada concluídas, nada promovido → `toCreate` com 4, `capacityDelta: 4`,
    `qualifyBracketStatus: "completed"`.
  - 3 de 4 concluídas → `decided: false`, listas vazias, `qualifyBracketStatus: "published"`.
  - **Review Focus 2:** 4 promovidas, vencedor de uma partida trocado, principal sem chave →
    `toCreate` com 1, `toRemove` com 1, `capacityDelta: 0`.
  - **Review Focus 3:** o mesmo com `mainBracketPublished: true` → `drift: true`, listas vazias,
    `qualifyBracketStatus: null`.
  - última rodada volta a ter partida sem vencedor (W.O. revertido), principal sem chave → `toRemove` com
    as 4, `capacityDelta: -4`, `qualifyBracketStatus: "published"`.
  - `directQualifiers` com 3 times e 1 partida concluída → `toCreate` com 4.
  - `promoteAll` com 3 inscritas pagas e 1 na fila de espera → `toCreate` com 3.
  - inscrição em `withdrawn` nunca aparece em `toCreate`, e a ausência dela não é drift.
  - tudo já sincronizado → listas vazias, `drift: false`.
  - `shouldSyncQualifyPromotion`: `true` quando `winnerId` muda numa partida `qualify: true`; `false` para
    partida sem `qualify`; `false` quando só `courtId` muda.
- [ ] **Step 2:** `node --test lib/qualify-promotion-plan.test.js` → FAIL.
- [ ] **Step 3: Implementar** `qualify-promotion-plan.ts`.
- [ ] **Step 4:** → PASS.
- [ ] **Step 5: Testes com `FakeFirestore` que falham** (`qualify-promotion.test.ts`):
  - qualify de 8 times e 4 vagas com as 4 partidas concluídas → 4 inscrições `qualify_*` na principal com
    `isPaid === true`, `paidAmount === 0`, `createdVia === "qualify"`; 4 equipes `qualify_*`;
    `maxTeams` da principal de 12 para 16; `qualify.<id>.promotedCount === 4`;
    `categoryOps[q].bracketStatus === "completed"` e sem `championTeamId`.
  - **Review Focus 4:** chamar `syncQualifyPromotion` duas vezes → continuam 4 inscrições, 4 equipes,
    `maxTeams === 16`.
  - trocar o vencedor de uma partida e sincronizar → a inscrição promovida da equipe antiga não existe
    mais, a da nova existe, `maxTeams === 16`.
  - com `categoryOps[main].bracketStatus: "published"` e vencedor trocado → inscrições inalteradas e
    `categoryOps[q].qualifyDrift === true`.
- [ ] **Step 6:** `node --test lib/qualify-promotion.test.js` → FAIL.
- [ ] **Step 7: Implementar** `syncQualifyPromotion`, o trigger (chama a sincronização quando
  `shouldSyncQualifyPromotion`; erro vai para `logger.error`, não relança) e a callable
  (`assertCanManageTournament`; recusa `invalid-argument` se a categoria não é qualify). Exportar os dois
  em `index.ts`, no mesmo estilo das exportações de `organizer-match-ops`.
  Em `runGenerateCategoryBracket`, para `qualify_knockout`: gravar `qualify.<id>.promoteAll: false` no
  mesmo batch da chave e chamar `syncQualifyPromotion` depois do commit. Regerar a chave apaga e recria
  partidas, o que não dispara o trigger de atualização; sem essa chamada as promovidas antigas ficariam
  de pé. Acrescentar o caso ao teste: promover, regerar o qualify, conferir 0 inscrições `qualify_*` e
  `maxTeams` de volta a 12.
- [ ] **Step 8:** → PASS.
- [ ] **Step 9:** `git commit -m "feat(qualify): promoção dos classificados para a chave principal"`

### Task A7: Regras de inscrição em torno do qualify

**Files:**
- Modify: `functions/src/tournament-registration-guards.ts` (`assertTournamentAcceptsRegistration` 244+),
  `functions/src/organizer-category-ops.ts` (`organizerRemoveFromCategory` 1402;
  `organizerRevertRegistrationPayment` 1213), `functions/src/tournament-partner-invite.ts`
  (`cancelTournamentRegistration` 1353)
- Create: `functions/src/qualify-registration-rules.ts`, `functions/src/qualify-registration-rules.test.ts`

**Interfaces:**
- Consumes: A1, A5.
- Produces:
  ```ts
  export const QUALIFY_CREATED_VIA = "qualify";
  export function isPromotedRegistration(registration: Record<string, unknown>): boolean;
  /** Categoria "do outro lado" do vínculo, ou null. */
  export function qualifyCounterpartCategoryId(tournament: Record<string, unknown>, categoryKey: string): string | null;
  export function crossRegistrationBlock(input: {
    counterpartCategoryKeys: ReadonlySet<string>;
    entrantUids: readonly string[];
    tournamentInscriptions: Array<{categoryId: string; participantUids: string[]; createdVia?: string}>;
  }): string | null;   // mensagem, ou null
  ```

- [ ] **Step 1: Testes que falham:**
  - `qualifyCounterpartCategoryId` devolve o qualify para a principal, a principal para o qualify, `null`
    sem vínculo.
  - `crossRegistrationBlock` devolve "Você já está inscrito na chave principal desta categoria." quando um
    `entrantUid` tem inscrição na categoria contraparte; `null` quando não tem.
  - inscrição `createdVia: "qualify"` na principal **não** bloqueia (é a própria promoção).
  - `isPromotedRegistration({createdVia: "qualify"})` é `true`; `{createdVia: "organizer"}` é `false`.
- [ ] **Step 2:** `node --test lib/qualify-registration-rules.test.js` → FAIL.
- [ ] **Step 3: Implementar** as funções puras.
- [ ] **Step 4:** → PASS.
- [ ] **Step 5: Ligar:**
  - `RegistrationGuardOptions` ganha `entrantUids?: string[]`. Em `assertTournamentAcceptsRegistration`:
    quando a categoria tem contraparte e `entrantUids` não é vazio, consulta as inscrições do torneio com
    `participantUids array-contains-any` e lança `failed-precondition` com a mensagem de
    `crossRegistrationBlock`. Mensagem espelhada para quem está na principal e tenta o qualify: "Você já
    está inscrito no qualify desta categoria."
  - Passar `entrantUids` com os atletas que vão ficar na inscrição nos 9 pontos de chamada
    (`grep -n "assertTournamentAcceptsRegistration(" functions/src/*.ts`).
  - `organizerRemoveFromCategory`: para `isPromotedRegistration`, na mesma gravação da remoção:
    `planCategoryCapacityShift({delta: -1})` na principal, `qualify.<id>.promotedCount` com
    `FieldValue.increment(-1)` e `qualify.<id>.withdrawn` com
    `FieldValue.arrayUnion(qualifiedFrom.inscriptionId)`. `refundAmount` segue 0.
    Para inscrição de categoria de **qualify**: chamar `syncQualifyPromotion` depois da remoção, para a
    promovida dela sair junto (se a principal ainda não tem chave) ou virar `qualifyDrift`.
  - `organizerRevertRegistrationPayment`: `isPromotedRegistration` → `failed-precondition`,
    `{reason: "qualify_promoted"}`, "Inscrição vinda do qualify: reverta o pagamento na inscrição do qualify."
  - `cancelTournamentRegistration`: `isPromotedRegistration` → `failed-precondition`,
    `{reason: "qualify_promoted"}`, "Esta vaga veio do qualify. Peça o cancelamento ao organizador."
- [ ] **Step 6: Teste com `FakeFirestore`** acrescentado em `qualify-promotion.test.ts`: remover uma
  promovida e sincronizar de novo → ela não volta, `maxTeams` desce de 16 para 15, `promotedCount === 3`.
  Rodar → PASS.
- [ ] **Step 7:** `git commit -m "feat(qualify): inscrição cruzada e saída de classificado"`

### Task A8: Ponta a ponta no emulador

**Files:**
- Create: `functions/test/qualify.callables.test.mjs` (modelo: `functions/test/athlete-twin-account-lookup.callables.test.mjs`)

- [ ] **Step 1: Escrever o teste:** torneio com `main` (12 diretas, eliminatória simples) e `q` (4 vagas),
  8 inscrições pagas em `q` e 4 em `main`. Sequência e asserções:
  1. `generateCategoryBracket` em `main` → erro com `details.reason === "qualify_pending"`.
  2. `generateCategoryBracket` em `q` com `format: "qualify_knockout"` → `matchCount === 4`; toda partida
     tem `qualify === true`.
  3. Concluir as 4 partidas com `winnerId` (escrita direta com Admin SDK) e chamar
     `organizerPromoteQualifiers` → 4 inscrições `createdVia === "qualify"` em `main`.
  4. `generateCategoryBracket` em `main` com `single_elimination` → sucesso; as partidas da rodada 1 de
     `main` somam 8 `teamId` distintos, 4 deles com prefixo `qualify_`.
  5. `generateCategoryBracket` em `q` com `force: true` → `details.reason === "main_bracket_published"`.
  6. `tournaments/{id}.status` não é `"completed"`.
- [ ] **Step 2:** `cd functions && npm run build && firebase emulators:exec --only firestore --project nexago-callables-test "node --test --test-concurrency=1 test/qualify.callables.test.mjs"`
  → PASS. Porta ocupada: usar outras portas e `node` por caminho absoluto.
- [ ] **Step 3:** `git commit -m "test(qualify): fluxo do qualify no emulador"`

---

# Parte B — Portal do organizador

Tudo em `frontend/projects/organizer/src/app/painel/` (abreviado `P/`).

### Task B1: Modelo de leitura do vínculo

**Files:**
- Create: `P/data/qualify-link.ts`, `P/data/qualify-link.spec.ts`
- Modify: `P/data/tournament.model.ts` (`OrganizerTournament`, 108–164),
  `P/data/tournaments-repository.ts` (`tournamentFromDoc`, 231)

**Interfaces:**
- Produces:
  ```ts
  export const QUALIFY_BRACKET_FORMAT = 'qualify_knockout';
  export interface QualifyLink {
    qualifyCategoryId: string; mainCategoryId: string;
    spots: number; directSpots: number; promotedCount: number;
  }
  export function qualifyLinksFromRaw(raw: unknown, categoryIds: readonly string[]): QualifyLink[];
  export function qualifyLinkOfQualifier(t: Pick<OrganizerTournament, 'qualifyLinks'>, categoryId: string): QualifyLink | null;
  export function qualifyLinkOfMain(t: Pick<OrganizerTournament, 'qualifyLinks'>, categoryId: string): QualifyLink | null;
  // OrganizerTournament ganha: qualifyLinks: QualifyLink[]
  ```

- [ ] **Step 1: Specs que falham:** mesmas regras de validade da Tarefa A1 (órfão, `spots < 1`,
  auto-referência ignorados); `tournamentFromDoc` sem `qualify` → `qualifyLinks: []`.
- [ ] **Step 2:** `npx ng test organizer --watch=false --include='**/qualify-link.spec.ts'` → FAIL.
- [ ] **Step 3: Implementar.**
- [ ] **Step 4:** → PASS.
- [ ] **Step 5:** `git commit -m "feat(organizer): leitura do vínculo de qualify"`

### Task B2: Rascunho e mapper do wizard

**Files:**
- Modify: `P/data/tournament-create.model.ts` (`TournamentCategoryDraft` 117–181; validação ~800–830),
  `P/data/tournament-create-mapper.ts` (`tournamentDraftToFirestore` 141; `tournamentDraftFromFirestore` 396)
- Test: `P/data/tournament-create.qualify-roundtrip.spec.ts` (criar)

**Interfaces:**
- Consumes: B1.
- Produces:
  ```ts
  export interface CategoryQualifyDraft {
    categoryId: string;       // id da categoria de qualify (gerado na criação, estável na edição)
    spots: number;            // vagas via qualify (N)
    capacity: number;         // limite de inscritos no qualify
    priceCents: number;
    startsAt: Date | null;
    promotedCount: number;    // só leitura; vem do doc
    locked: boolean;          // chave do qualify publicada: spots e capacity travados
  }
  // TournamentCategoryDraft ganha: qualify: CategoryQualifyDraft | null
  export function qualifyDraftError(category: TournamentCategoryDraft): string | null;
  export const QUALIFY_ELIGIBLE_SYSTEMS: readonly TournamentBracketSystem[]; // groupsThenKnockout, singleElimination, doubleElimination
  ```

Regras do mapper:
- **Gravação.** Para cada categoria com `qualify`, `categories[]` recebe duas entradas: a principal (com
  `maxTeams = spots + qualify.promotedCount`) e a de qualify, derivada da principal por `categoryToMap`
  com `id = qualify.categoryId`, `categoryName = "<nome> · Qualify"`, `maxTeams/spotsTotal/spotsLeft =
  qualify.capacity`, taxa `qualify.priceCents`, `useDefaultPrice: false`,
  `bracketFormat: "qualify_knockout"`, `startsAt = qualify.startsAt`, `prizes: []`. O doc recebe
  `qualify: { [categoryId]: { mainCategoryId, spots, directSpots: category.spots } }`.
- **Remoção.** Categoria que tinha qualify e não tem mais: a entrada some de `categories[]` e o doc recebe
  `qualify: { [categoryId]: deleteField() }` (a gravação é `setDoc` com `merge`).
- **Leitura.** `tournamentDraftFromFirestore` tira as entradas de qualify da lista e as dobra em
  `qualify` da principal; `spots` da principal = `maxTeams − promotedCount`. `locked` vem de
  `categoryOps[qualifyId].bracketStatus` ser `published` ou `completed`.
- `totalSpots(draft)` soma também `qualify.capacity`.

`qualifyDraftError`, na ordem: sistema fora de `QUALIFY_ELIGIBLE_SYSTEMS` → "Qualify não está disponível
para este formato."; `spots < 1` → "Informe ao menos 1 vaga via qualify."; `capacity <= spots` → "O limite
do qualify precisa ser maior que as vagas em disputa."; dupla eliminatória com `spots + qualify.spots` fora
de `DE_TEAM_COUNTS` → "Dupla eliminatória aceita de 4 a 27 ou 32 equipes na chave principal."

- [ ] **Step 1: Specs que falham:**
  - rascunho com principal (12 vagas) e qualify (4 vagas, limite 16, R$ 60) → `categories` com 2 entradas;
    a de qualify com `bracketFormat === 'qualify_knockout'`, `maxTeams === 16`, `entryFeeCents === 6000`;
    `data.qualify[qId]` igual a `{mainCategoryId, spots: 4, directSpots: 12}` e **sem** `promotedCount`.
  - ida e volta: `tournamentDraftFromFirestore(tournamentDraftToFirestore(...))` devolve 1 categoria no
    rascunho, com `qualify.spots === 4`, `qualify.capacity === 16`, mesmo `qualify.categoryId`.
  - doc com `maxTeams: 16` na principal e `promotedCount: 4` → rascunho com `spots === 12`; regravar
    devolve `maxTeams === 16`.
  - desligar o qualify → `categories` com 1 entrada e `data.qualify[qId]` é o sentinela de `deleteField()`.
  - rascunho sem qualify em nenhuma categoria → saída sem a chave `qualify` (torneio antigo intocado).
  - `qualifyDraftError`: uma asserção por mensagem acima.
- [ ] **Step 2:** `npx ng test organizer --watch=false --include='**/tournament-create.qualify-roundtrip.spec.ts'` → FAIL.
- [ ] **Step 3: Implementar.** Ligar `qualifyDraftError` na validação que bloqueia a publicação (junto do
  teste de `SUPPORTED_BRACKET_SYSTEMS`, ~817).
- [ ] **Step 4:** → PASS. Rodar também `--include='**/tournament-create*.spec.ts'` → PASS.
- [ ] **Step 5:** `git commit -m "feat(organizer): qualify no rascunho e no mapper do torneio"`

### Task B3: Card "Qualify" no wizard

**Files:**
- Modify: `P/eventos/wizard/criar-torneio.component.ts` (construtor de categoria; card "Formato" em 338–347)
- Test: `P/eventos/wizard/criar-torneio.qualify.spec.ts` (criar)

**Interfaces:**
- Consumes: `CategoryQualifyDraft`, `qualifyDraftError`, `QUALIFY_ELIGIBLE_SYSTEMS` (B2).

Card novo logo abaixo do card "Formato", visível só quando o sistema está em `QUALIFY_ELIGIBLE_SYSTEMS`.
Textos exatos:
- título "Qualify", subtítulo "Pré-etapa que disputa vagas na chave principal";
- alternador "Esta categoria tem qualify";
- campos: "Vagas via qualify", "Limite de inscritos no qualify", "Taxa do qualify", "Início do qualify";
- quando ligado, o rótulo do campo de vagas da categoria passa de "Vagas" para "Vagas diretas";
- resumo: "Chave principal com até {diretas + vagas via qualify} equipes";
- travado (`locked`): campos de vagas e limite desabilitados, com "A chave do qualify já foi publicada.";
- alternador desabilitado quando o qualify já tem inscrição, com "O qualify já tem inscritos."

Padrões ao ligar: `spots: 4`, `capacity: 16`, `priceCents` = taxa da principal, `startsAt: null`,
`categoryId` gerado pelo mesmo gerador de id de categoria do wizard.

- [ ] **Step 1: Specs que falham:** o card não aparece com King of the Court; ligar o alternador cria
  `qualify` com os padrões; o resumo mostra "Chave principal com até 16 equipes" para 12 + 4; com
  `locked`, os dois campos numéricos estão `disabled`; a mensagem de `qualifyDraftError` aparece e o
  botão de salvar a categoria fica desabilitado.
- [ ] **Step 2:** `npx ng test organizer --watch=false --include='**/criar-torneio.qualify.spec.ts'` → FAIL.
- [ ] **Step 3: Implementar** com os componentes de formulário já usados no card "Formato" (steppers,
  campo de moeda, seletor de data/hora do início da categoria). Contar inscritos do qualify com a mesma
  fonte que o wizard já usa para bloquear exclusão de categoria com inscritos.
- [ ] **Step 4:** → PASS.
- [ ] **Step 5:** `git commit -m "feat(organizer): card de qualify no wizard de torneio"`

### Task B4: Lista de categorias e telas da principal

**Files:**
- Modify: `P/eventos/torneio-detalhe.component.ts` (lista de categorias, 1415+),
  `P/eventos/categoria-detalhe.component.ts` (cabeçalho 72–93; KPIs 108–125; lista de equipes),
  `P/data/inscriptions-repository.ts` (modelo da inscrição, 57–102)
- Create: `P/eventos/qualify-category-view.ts`, `P/eventos/qualify-category-view.spec.ts`

**Interfaces:**
- Consumes: B1.
- Produces:
  ```ts
  export interface CategoryRow<C> { category: C; qualify: C | null; qualifySpots: number | null; }
  /** Principais na ordem original, cada uma com o qualify aninhado; qualify nunca aparece solto. */
  export function nestQualifyCategories<C extends {id: string}>(categories: readonly C[], links: readonly QualifyLink[]): CategoryRow<C>[];
  export type MainDrawGate =
    | {state: 'none'} | {state: 'waiting'; spots: number} | {state: 'ready'; promoted: number};
  export function mainDrawGate(link: QualifyLink | null, qualifyBracketStatus: string | null): MainDrawGate;
  // TournamentInscription ganha: viaQualify: boolean  (createdVia === 'qualify')
  ```

Textos: etiqueta "Qualify" e "{N} vagas na chave principal" na linha aninhada; aviso na principal
"Aguardando {N} classificados do qualify"; KPI de vagas "{diretas} diretas + {N} via qualify"; selo
"via qualify" na equipe promovida; botão "Sortear chave" desabilitado com `title` "Disponível quando o
qualify terminar".

- [ ] **Step 1: Specs que falham:** `nestQualifyCategories` com `[main, q, outra]` → 2 linhas, a primeira
  com `qualify.id === 'q'` e `qualifySpots === 4`; `mainDrawGate` → `none` sem vínculo, `waiting` com
  status `published` ou `null`, `ready` com `completed`.
- [ ] **Step 2:** `npx ng test organizer --watch=false --include='**/qualify-category-view.spec.ts'` → FAIL.
- [ ] **Step 3: Implementar** as funções e usá-las nas duas telas. Em `categoria-detalhe`, a categoria de
  qualify não mostra "Editar" como categoria solta: o link leva ao wizard na principal.
- [ ] **Step 4:** → PASS; `--include='**/categoria-detalhe.component.spec.ts'` → PASS.
- [ ] **Step 5:** `git commit -m "feat(organizer): qualify aninhado na lista e aviso na principal"`

### Task B5: Telas da categoria de qualify

**Files:**
- Modify: `P/data/organizer-ops.service.ts` (`GenerateBracketParams` 67; nova chamada),
  `P/eventos/seeds.component.ts` (formato 1058; `publish()` 1619–1684),
  `P/data/matches-repository.ts` (`RawMatch`/`TournamentMatch`; `roundLabelOf` 220–245),
  `P/chaveamento/` (componente da chave), `P/podio/podio.ts` (`podiumOf` 107)
- Create: `P/data/qualify-plan.ts`, `P/data/qualify-plan.spec.ts`

**Interfaces:**
- Consumes: B1; reason codes da Tarefa A3.
- Produces:
  ```ts
  // qualify-plan.ts — espelho de qualifyBracketShape do servidor
  export interface QualifyPlan { sections: number; rounds: number; byes: number; matches: number; }
  export function planQualify(teamCount: number, spots: number): QualifyPlan | null; // null quando teamCount <= spots
  // organizer-ops.service.ts
  // GenerateBracketParams.format ganha 'qualify_knockout'
  export function promoteQualifiers(params: {tournamentId: string; categoryId: string; promoteAll?: boolean}):
    Promise<{created: number; removed: number; drift: boolean; decided: boolean}>;
  // TournamentMatch ganha: qualify: boolean
  ```

- [ ] **Step 1: Specs que falham:**
  - `planQualify(8, 4)` → `{sections: 4, rounds: 1, byes: 0, matches: 4}`; `(9, 4)` →
    `{sections: 4, rounds: 2, byes: 7, matches: 5}`; `(4, 4)` → `null`.
  - rótulo: partida com `qualify: true`, `matchType: 'knockout'`, `round: 2` → "Qualify · Rodada 2";
    a mesma sem `qualify` → "Rodada 2".
  - `podiumOf` devolve `null` para categoria cujas partidas são todas `qualify`.
- [ ] **Step 2:** `npx ng test organizer --watch=false --include='**/qualify-plan.spec.ts'` e
  `--include='**/matches-repository*.spec.ts'` → FAIL nos casos novos.
- [ ] **Step 3: Implementar:**
  - `seeds`: categoria de qualify abre com formato fixo "Qualify" (sem os chips de formato) e prévia
    "{sections} seções · {rounds} rodadas · {byes} folgas · {matches} jogos". `planQualify` nulo →
    mensagem "Há vagas para todos os inscritos." e botão "Classificar todos"
    (`promoteQualifiers({promoteAll: true})`), no lugar de "Publicar chave".
  - `publish()` manda `format: 'qualify_knockout'`. Tratar `reason` `qualify_not_needed` e
    `main_bracket_published` com a mensagem do servidor.
  - chave: uma coluna por rodada e coluna final "Classificados" com os vencedores da última rodada.
  - no lugar do pódio: lista "Classificados" e botão "Classificar" (`promoteQualifiers`) quando a última
    rodada está decidida e `bracketStatus` do qualify ainda não é `completed`.
  - `categoryOps[q].qualifyDrift` → aviso "Um resultado do qualify mudou depois do sorteio da chave
    principal. Confira os classificados."
- [ ] **Step 4:** → PASS; `--include='**/seeds.component.spec.ts'` e `--include='**/podio.spec.ts'` → PASS.
- [ ] **Step 5: Conferir no navegador** com o servidor de desenvolvimento do `organizer`: criar torneio
  com qualify, ver o qualify aninhado, publicar a chave do qualify, lançar os placares, ver os
  classificados na principal e o botão "Sortear chave" liberar. Sem erros no console.
- [ ] **Step 6:** `git commit -m "feat(organizer): seeds, chave e classificados do qualify"`

---

# Parte C — Rótulos

### Task C1: "Qualify · Rodada N" nos outros leitores

**Files:**
- Modify: `frontend/projects/athlete/src/app/data/matches-repository.ts` (parse 165–182; cabeçalho de
  coluna 417–427), `frontend/projects/athlete/src/app/tournaments/tournament-live.selectors.ts`
  (`knockoutLabelOf` 331), `functions/src/next-match-live-activity-state.ts` (`phaseLabelOf` 352;
  `NextMatchLite`)
- Test: specs vizinhos de cada arquivo (acrescentar)

**Interfaces:**
- Consumes: o campo `qualify: true` da partida (Tarefa A3).
- Produces: `TournamentMatch.qualify: boolean` no portal do atleta; `NextMatchLite.qualify?: boolean`.

- [ ] **Step 1: Testes que falham:**
  - atleta: `knockoutLabelOf({matchType: 'knockout', round: 2, qualify: true}, [1, 2])` → "Qualify · Rodada 2"
    (hoje devolveria "Final"); sem `qualify` o resultado atual não muda.
  - atleta: cabeçalho de coluna da chave → "Qualify · Rodada 1".
  - servidor: `phaseLabelOf` de partida `qualify: true`, rodada 1 com 4 jogos → "Qualify · Rodada 1"
    (hoje "Quartas").
- [ ] **Step 2:** rodar os três arquivos de teste → FAIL nos casos novos.
- [ ] **Step 3: Implementar** o desvio no começo de cada função, antes da lógica por distância ou contagem.
- [ ] **Step 4:** → PASS.
- [ ] **Step 5:** `git commit -m "feat(qualify): rótulo de rodada do qualify no atleta e na Live Activity"`

As páginas públicas do organizador (LED, overlay, telão) leem `P/data/matches-repository.ts` e já ficam
certas com a Tarefa B5.

---

## Depois de tudo

- `docs/business-rules/playin.md`: substituir pelo resumo da regra implementada e apontar para a spec.
- Palpite de campeão: nada a fazer no servidor, porque o qualify não tem `Final`.
- Risco da spec ainda por conferir: se o wizard do app publicado deixa excluir uma categoria com
  inscritos. Se deixar, o vínculo vira órfão (tratado) mas as inscrições do qualify ficam sem categoria.
- Deploy fora deste plano: functions primeiro (de worktree limpo), portais depois.
- Parte 4 da spec (app Flutter) ganha desenho próprio.
