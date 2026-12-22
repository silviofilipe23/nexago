# Rei / Rainha da Praia · Parte A: servidor — plano

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cloud Functions que geram, classificam, avançam e encerram uma categoria no formato `king_of_beach` (inscrição individual, duplas que mudam a cada rodada, três fases), sem deixar os gatilhos de duelo tratarem a dupla de rodada como equipe fixa.

**Architecture:** A partida de Rei é um duelo comum com chave de lado sintética em `teamAId`/`teamBId` e o elenco real em campos `kob*`. Regras em módulos puros testados (rodízio, tabela, corte, planejamento das fases); I/O em cascas finas (geração dentro de `runGenerateCategoryBracket`, duas callables de fase, um gatilho de reparo da categoria). A classificação é sempre derivada das partidas, nunca gravada.

**Tech Stack:** TypeScript, firebase-functions v2 (`onCall`, `onDocumentUpdated`), Firestore Admin, `node:test`.

**Spec:** `docs/superpowers/specs/2026-12-21-rei-rainha-da-praia-design.md`

Plano irmão (consome as interfaces daqui): B `2026-12-22-rei-rainha-da-praia-b-portal-organizador.md`. A Parte A vem primeiro. Portal do atleta (C), app (D) e transmissão (E) ficam para depois e não têm plano ainda.

## Global Constraints

- Formato: `bracketFormat: "king_of_beach"`. Categoria sempre com `teamSize: 1` **e** `disputeType: "individual"` (sem `teamSize` o servidor lê como dupla).
- Tipos de partida: `kob_round` (fases 1 e 2) e `kob_final`. Guardas testam o prefixo `kob ` depois de `normalizeMatchType`, como o KOTC faz com `koc `.
- Grupo: de **4 a 8** atletas. Jogos por grupo 3 / 5 / 6 / 7 / 14; jogos por atleta 3 / 4 / 4 / 4 / 7. Parceiro nunca repete.
- `qualifiers` (X): **0** (sem segunda fase, só com um grupo) ou **4 a 8**, e sempre menor que o total de atletas.
- `pointsPerWin` padrão **3**; derrota 0; W.O. conta como vitória/derrota sem pontos de jogo (o W.O. apaga `sets`).
- Ordem no grupo: pontos → vitórias → saldo → pontos marcados → menos pontos sofridos → semeadura. Entre grupos: aproveitamento → saldo por jogo → marcados por jogo → menos sofridos por jogo.
- Desistência: só W.O., jogo a jogo. Sem substituto.
- Não pontua ranking global, rating, XP, liga nem palpites. Não notifica "seguir ao vivo".
- Chave de lado: `kobside_<idMenor>_<idMaior>` (ids solo em ordem alfabética). Não existe doc em `teams` para ela.
- `teamADescription` / `teamBDescription` sempre `"Nome1 / Nome2"` (as telas antigas separam pela barra). Nome do atleta = `public_profiles/{uid}`: `nickname`, senão `fullName`, senão `"Atleta"` (a mesma regra de `tournament-voting-data.ts:78`); uma barra dentro do nome vira hífen.
- **Sem mudança em `firestore.rules`** (260.667 de 262.144 bytes) e sem índice novo: campos `kob*` já ficam fora das allowlists `hasOnly`, e `kobTeamIds` usa o índice automático de `array-contains`.
- Callables em `{region: CLIENT_FACING_REGIONS}`; gestão = `assertCanManageTournament`. Erros como `HttpsError` com `details.reason`.
- Strings de erro e push em português; código em inglês. Commits sem linha de co-autoria.
- Comandos (de `functions/`): um arquivo `npm run build && node --test lib/<arquivo>.test.js`; tudo `npm run lint && npm test`.

## Review Focus

1. Organizador salva o torneio pelo app da loja (que regrava `categories[]` e derruba formato desconhecido) → a categoria continua `king_of_beach` com o `kobConfig` intacto. Task 8.
2. Atleta desiste num grupo de 4 (os três jogos viram W.O.) → os três restantes ficam com 2 vitórias e saldo 0, ordenados pela semeadura; se o empate cruza o corte, a segunda fase só gera com a ordem confirmada. Tasks 2 e 5.
3. Placar da fase 1 corrigido depois de gerada a fase 2 → os jogos da fase 2 não mudam sozinhos; a divergência é devolvida para o painel avisar. Task 5.
4. Organizador remove a inscrição de um atleta que já está em jogos publicados → a equipe solo não é apagada. Task 7.
5. Final decidida por W.O. → o campeão é o finalista do lado vencedor, não a chave de lado. Task 6.

## Dados (contrato com a Parte B)

```ts
// tournaments/{id}.categories[]
interface KobCategoryFields {
  bracketFormat: "king_of_beach"; teamSize: 1; disputeType: "individual";
  genderType: "male" | "female";
  kobConfig: {groupCount: number; groupSize: number; qualifiers: number; pointsPerWin: number};
}
// tournaments/{id}.categoryOps[catId]
interface KobCategoryOps {
  bracketStatus: "published"; bracketFormatOverride: "king_of_beach";
  seeds: string[];                                   // ids solo, ordem de semeadura
  bracketConfig: {groupCount: number; groupSize: number; qualifiers: number; pointsPerWin: number}; // o efetivo da geração
  groupsPreview: {id: string; teamIds: string[]}[];  // composição real da fase 1 (o campo que os grupos já usam)
  kobStage2?: {qualified: string[]};                 // retrato, gravado por kobBuildSecondStage
  kobFinal?: {finalists: [string, string]; partners: [string, string]; third: string | null};
}
// artifacts/{projectId}/public/data/matches/{id}  (além dos campos de bracketMatchDoc)
interface KobMatchFields {
  matchType: "kob_round" | "kob_final";
  kobStage: 1 | 2 | null;             // null na final
  kobGroupId: string;                 // "A".."Z" na fase 1; "2" na fase 2; "F" na final
  round: number; matchNumber: number;
  isGroupMatch: false; poolId: "";    // nunca entra em computePoolTable
  teamAId: string; teamBId: string;   // chaves de lado; "" enquanto vaga
  teamADescription: string; teamBDescription: string;
  kobSideA: string[]; kobSideB: string[];   // 2 ids solo cada; [] enquanto vaga
  kobTeamIds: string[];                     // os 4 que jogam; [] enquanto vaga
  kobSitsOut: string[];                     // quem folga nesta rodada
  kobSlots?: {A: [string, string]; B: [string, string]};  // só em vaga: rótulos ("1º classificado")
  kobFinalists?: {A: string; B: string};    // só na final preenchida
}
```

| Callable | Entrada | Saída |
|---|---|---|
| `generateCategoryBracket` (existente) | `{tournamentId, categoryId, format: "king_of_beach", seeds, groupsPreview, bracketConfig: {groupCount, groupSize, qualifiers, pointsPerWin}, force?}` | `{matchCount, format}` |
| `kobBuildSecondStage` | `{tournamentId, categoryId, confirmedOrder?: string[]}` | `{qualified: string[]}` |
| `kobBuildFinal` | `{tournamentId, categoryId, partners: [string, string], confirmedOrder?: [string, string]}` | `{finalists: [string, string]}` |

`details.reason`: `kob_field_too_small`, `kob_invalid_layout`, `kob_invalid_qualifiers`, `kob_format_mismatch`, `kob_stage_incomplete`, `kob_cut_tie` (com `details.ties: string[][]` e `details.proposed: string[]`), `kob_next_stage_started`, `kob_no_second_stage`, `kob_invalid_partner`.

## Desvio do desenho

O desenho fala em tirar "rodízio e contagem" de `ladder/`. Só o **rodízio** vira módulo comum. A contagem do Ranking Escada deriva o vencedor dos sets; a do Rei precisa ler `winnerId` (W.O. não tem sets), pontuar por vitória e comparar por jogo. Fica em módulo próprio.

---

### Task 1: Rodízios de 4 a 8

**Files:**
- Create: `functions/src/doubles-rotation.ts`
- Modify: `functions/src/ladder/ladder-groups.ts:55-80` (passa a derivar `ROTATION_4`/`ROTATION_5` do módulo novo; `RotationGame` e `rotationFor` do Ranking Escada mantêm tipo e valores)
- Test: `functions/src/doubles-rotation.test.ts`

**Interfaces:**
- Produces:
  - `DOUBLES_ROTATION_SIZES: readonly number[]` = `[4, 5, 6, 7, 8]`
  - `interface DoublesGame {readonly round: number; readonly sideA: readonly [number, number]; readonly sideB: readonly [number, number]; readonly sitsOut: readonly number[]}`
  - `doublesRotation(groupSize: number): readonly DoublesGame[]` (lança `Error` fora de 4–8)
  - `gamesPerAthlete(groupSize: number): number` → 3, 4, 4, 4, 7

- [ ] **Step 1: Teste falhando.** Para cada tamanho: nº de jogos `{4:3, 5:5, 6:6, 7:7, 8:14}`; cada atleta joga `gamesPerAthlete`; nenhum par faz dupla duas vezes; ninguém aparece duas vezes na mesma `round`; `sitsOut` é exatamente quem não joga em nenhum jogo da rodada. Em 4, 5 e 8, todo par faz dupla exatamente uma vez. Em 5, 6 e 7, ninguém folga duas rodadas seguidas. Em 8, cada `round` tem 2 jogos. `ladder-groups.rotationFor(4)` e `(5)` devolvem exatamente o que devolvem hoje (copiar os valores atuais para o teste antes de mexer).
- [ ] **Step 2: Rodar e ver falhar** — `npm run build && node --test lib/doubles-rotation.test.js` → FAIL (módulo inexistente).
- [ ] **Step 3: Implementar.** As tabelas não saem dos testes; são estas (índices 0-based, `sideA × sideB`):

```ts
// 4: rodadas 1..3
[[0,3],[1,2]], [[0,1],[2,3]], [[0,2],[1,3]]
// 5: rodada k+1 (k = 0..4), folga k; q = [k+1, k+2, k+3, k+4] mod 5 → (q0,q3) × (q1,q2)
// 6: rodadas 1..6, um jogo cada
[[0,1],[2,3]], [[1,3],[4,5]], [[0,2],[1,4]], [[2,4],[3,5]], [[0,3],[1,5]], [[0,4],[2,5]]
// 7: rodada i+1 (i = 0..6): (i+1, i+2) × (i+4, i+6), tudo mod 7
// 8: rodada r+1 (r = 0..6), dois jogos; x(n) = (n + r) mod 7, o atleta 7 é fixo
//    jogo 1: (7, x(0)) × (x(1), x(3))     jogo 2: (x(2), x(6)) × (x(5), x(4))
```

- [ ] **Step 4: Rodar e ver passar**, mais `node --test lib/ladder/ladder-core.test.js lib/ladder/ladder-flow.test.js`.
- [ ] **Step 5: Commit** — `feat(kob): rodízios de duplas para grupos de 4 a 8`.

### Task 2: Tabela individual e corte

**Files:**
- Create: `functions/src/king-of-beach-standings.ts`
- Test: `functions/src/king-of-beach-standings.test.ts`

**Interfaces:**
- Produces:
  - `interface KobGame {readonly sideA: readonly string[]; readonly sideB: readonly string[]; readonly winner: "A" | "B" | null; readonly pointsA: number; readonly pointsB: number}`
  - `kobGameFromMatch(data: Record<string, unknown>): KobGame | null` — `null` se não concluída ou sem elenco; `winner` pelo `winnerId` comparado a `teamAId`/`teamBId`; `pointsA/B` = soma de `sets[].a` / `sets[].b` (0 sem `sets`)
  - `interface KobRow {teamId: string; played: number; wins: number; losses: number; points: number; scored: number; conceded: number; balance: number}`
  - `tallyKobGroup(athleteIds: readonly string[], games: readonly KobGame[], pointsPerWin: number): KobRow[]` (na ordem de `athleteIds`)
  - `rankKobGroup(rows: readonly KobRow[], seedOrder: readonly string[]): string[]`
  - `kobTiedClusters(rows: readonly KobRow[]): string[][]` — grupos de 2+ empatados em todos os critérios antes da semeadura
  - `interface KobGroupTable {groupId: string; order: string[]; rows: KobRow[]}`
  - `kobQualifiers(groups: readonly KobGroupTable[], count: number): {qualified: string[]; cutTies: string[][]}`
  - `kobDivergence(snapshot: readonly string[], current: readonly string[]): {added: string[]; removed: string[]; reordered: boolean} | null` (`null` = igual)

- [ ] **Step 1: Teste falhando.** Casos:
  - Grupo de 4 completo, `pointsPerWin: 3`: quem venceu 3 tem 9 pontos; `scored`/`conceded` somam os sets; `balance = scored - conceded`.
  - Ordem: dois com mesmos pontos e vitórias desempatam por saldo; depois por marcados; depois por menos sofridos; depois pela semeadura.
  - **Review Focus 2:** grupo de 4 com D desistente (três jogos `winner` contra o lado de D, `pointsA = pointsB = 0`): A, B, C com `wins: 2, balance: 0`; D com `wins: 0`; `rankKobGroup` devolve A, B, C, D na semeadura; `kobTiedClusters` devolve `[[A, B, C]]`.
  - Corte: 1 grupo, X=4 → os 4 primeiros. 2 grupos, X=4 → 1º e 2º de cada, na ordem 1ºs depois 2ºs. 3 grupos, X=4 → três 1ºs + o 2º de maior aproveitamento. 4 grupos, X=6 → quatro 1ºs + dois melhores 2ºs.
  - Corte entre grupos de tamanhos diferentes (um de 4, um de 5): o 2º com 2 vitórias em 3 jogos passa na frente do 2º com 2 em 4.
  - `cutTies`: dois 2ºs idênticos por jogo disputando a última vaga → `[[x, y]]`; empate inteiro dentro ou inteiro fora do corte → `[]`. Empate de semeadura dentro de um grupo que cruza o corte (grupo único de 6, X=4, 4º e 5º iguais) também aparece.
  - `kobDivergence`: igual → `null`; mesma lista em outra ordem → `{added: [], removed: [], reordered: true}`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.** Comparação entre grupos sempre por média (`x / played`), com `played === 0` tratado como 0; desempate final determinístico por `groupId`.
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(kob): tabela individual e corte da classificatória`.

### Task 3: Construtor das partidas

**Files:**
- Create: `functions/src/king-of-beach-builder.ts`
- Modify: `functions/src/match-status.ts` (depois de `isKingOfCourtMatch`)
- Test: `functions/src/king-of-beach-builder.test.ts`

**Interfaces:**
- Consumes: `doublesRotation`, `gamesPerAthlete` (Task 1); `bracketMatchDoc` de `organizer-category-ops.ts` **não** é usado (o doc de Rei tem campos próprios; ver contrato).
- Produces:
  - Em `match-status.ts`: `KobMatchType = {round: "kob_round", final: "kob_final"} as const`; `isKingOfBeachMatch(matchType: unknown): boolean`; `isFixedTeamDuelMatch(matchType: unknown): boolean` (= `isDuelMatch && !isKingOfBeachMatch`)
  - `KOB_BRACKET_FORMAT = "king_of_beach"`, `KOB_MIN_GROUP = 4`, `KOB_MAX_GROUP = 8`
  - `class KobBracketError extends Error {reason: string; details: Record<string, unknown>}`
  - `interface KobConfig {groupCount: number; groupSize: number; qualifiers: number; pointsPerWin: number}`
  - `resolveKobConfig(bracketConfig: Record<string, unknown> | undefined, categoryMeta: Record<string, unknown> | undefined): KobConfig` (pedido vence a categoria; `pointsPerWin` padrão 3)
  - `kobGroupSizes(athleteCount: number, groupCount: number): number[]` — divisão mais parelha, maiores primeiro (13 em 3 → `[5, 4, 4]`)
  - `kobSerpentineGroups(teamIds: readonly string[], sizes: readonly number[]): {id: string; teamIds: string[]}[]`
  - `assertKobLayout(groups: readonly {id: string; teamIds: string[]}[], teamIds: readonly string[], qualifiers: number): void`
  - `kobSideKey(a: string, b: string): string`
  - `kobRoundFields(input: {stage: 1 | 2; groupId: string; athleteIds: readonly string[]; names: ReadonlyMap<string, string>}): Array<Record<string, unknown>>` — os campos `kob*`, lados e descrições de cada jogo do rodízio do grupo (reusado pela Task 5 para preencher a fase 2)
  - `buildKobCategoryDocs(input: {teamIds: string[]; names: ReadonlyMap<string, string>; groupsPreview: ReadonlyArray<{id: string; teamIds: string[]}>; bracketConfig: Record<string, unknown> | undefined; categoryMeta: Record<string, unknown> | undefined; tournamentId: string; categoryId: string; bestOf: number; scoringProfile: ScoringProfile}): {config: KobConfig; groups: {id: string; teamIds: string[]}[]; docs: Array<Record<string, unknown>>}`

- [ ] **Step 1: Teste falhando.**
  - `isKingOfBeachMatch("kob_round")` e `("kob_final")` → `true`; `("koc_round")` → `false`. `isDuelMatch("kob_round")` → `true`; `isFixedTeamDuelMatch("kob_round")` → `false`; `isFixedTeamDuelMatch("Final")` → `true`.
  - `kobSideKey("b", "a") === "kobside_a_b"`.
  - `kobGroupSizes(13, 3)` → `[5, 4, 4]`; `(12, 3)` → `[4, 4, 4]`; `(9, 3)` lança `kob_invalid_layout` (grupo de 3); `(9, 1)` lança (grupo de 9).
  - `assertKobLayout`: atleta repetido, atleta pago fora dos grupos, atleta não pago dentro, grupo de 3 ou de 9 → `kob_invalid_layout`. `qualifiers` 3 ou 9, `qualifiers >= total`, `qualifiers: 0` com 2 grupos → `kob_invalid_qualifiers`.
  - `buildKobCategoryDocs` com 8 atletas, 2 grupos de 4, X=4: 6 jogos `kobStage: 1` + 3 vagas `kobStage: 2` + 1 `kob_final` = 10 docs; `matchNumber` 1..10 sem buraco; fase 1 com `teamAId = kobSideKey(...)`, `teamADescription` no formato `"Nome1 / Nome2"`, `kobTeamIds` com 4 ids, `status` = `MatchStatus.scheduled`, `isGroupMatch: false`, `poolId: ""`, `bestOf` e `scoringProfile` carimbados; vagas com `teamAId: ""`, `kobTeamIds: []` e `kobSlots.A = ["1º classificado", "4º classificado"]`; final com `kobSlots` `["1º da 2ª fase", "parceiro"]` × `["2º da 2ª fase", "parceiro"]`.
  - 1 grupo de 5, X=0: 5 jogos + final, sem vaga de fase 2; `kobSlots` da final `["1º do grupo", "parceiro"]`.
  - Grupo de 5: cada jogo traz `kobSitsOut` com 1 id; grupo de 8: duas partidas por `round`.
  - Sem `groupsPreview`: serpentina de `seeds` em `kobGroupSizes(total, config.groupCount)`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.** `kobGroupId` da fase 2 = `"2"`, da final = `"F"`. Ordem dos docs: fase 1 por rodada intercalando os grupos (A1, B1, A2, B2…), depois fase 2, depois final.
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(kob): construtor das partidas e guardas de tipo`.

### Task 4: Geração pela callable existente

**Files:**
- Modify: `functions/src/organizer-category-ops.ts` (`SUPPORTED_BRACKET_FORMATS` :479, `minimumTeamsForFormat` :490, `runGenerateCategoryBracket` :668 — ramo ao lado do `koc`, e o bloco de `categoryOps`)
- Create: `functions/src/king-of-beach-names.ts`
- Test: `functions/src/organizer-category-ops.kob.test.ts`, `functions/src/king-of-beach-names.test.ts`

**Interfaces:**
- Consumes: `buildKobCategoryDocs`, `KobBracketError`, `KOB_BRACKET_FORMAT` (Task 3).
- Produces:
  - `resolveGenerationFormat(requestFormat: string, categoryMeta: Record<string, unknown> | undefined): string` (exportada; lança `HttpsError("failed-precondition", …, {reason: "kob_format_mismatch"})`)
  - Em `king-of-beach-names.ts`: `kobAthleteName(profile: Record<string, unknown> | undefined): string` (puro) e `loadKobAthleteNames(db: Firestore, projectId: string, teamIds: readonly string[]): Promise<Map<string, string>>` (equipe solo → `memberUids[0]` → `public_profiles/{uid}`, em lotes)

- [ ] **Step 1: Teste falhando.** `SUPPORTED_BRACKET_FORMATS.has("king_of_beach")`; `minimumTeamsForFormat("king_of_beach") === 4`. `resolveGenerationFormat`: categoria `king_of_beach` + pedido `single_elimination` → lança `kob_format_mismatch`; categoria `king_of_beach` + pedido vazio/`groups_knockout` padrão → também lança (o app antigo manda o padrão); categoria de duplas + pedido `king_of_beach` → lança; iguais → devolve o formato. `kobAthleteName`: `{nickname: "Bia"}` → `"Bia"`; só `fullName` → o `fullName`; vazio → `"Atleta"`; `{nickname: "Ana/Bia"}` → `"Ana-Bia"`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.** Em `runGenerateCategoryBracket`: resolver o formato com `resolveGenerationFormat` logo depois de achar `categoryMeta`; no ramo de Rei, carregar os nomes com `loadKobAthleteNames` e chamar `buildKobCategoryDocs`, traduzindo `KobBracketError` em `failed-precondition` como o KOTC; menos de 4 pagos → `kob_field_too_small`. Em `categoryOps[catId]`: `bracketConfig = kob.config`, `groupsPreview = kob.groups`, e `kobStage2` / `kobFinal` apagados (`FieldValue.delete()`) a cada geração.
- [ ] **Step 4: Rodar e ver passar**, mais `node --test lib/organizer-category-ops*.test.js lib/koc-*.test.js`.
- [ ] **Step 5: Commit** — `feat(kob): geração da categoria pelo generateCategoryBracket`.

### Task 5: Segunda fase e final

**Files:**
- Create: `functions/src/king-of-beach-stages.ts` (puro), `functions/src/king-of-beach-ops.ts` (callables)
- Modify: `functions/src/index.ts` (exportar `kobBuildSecondStage`, `kobBuildFinal`)
- Test: `functions/src/king-of-beach-stages.test.ts`, `functions/test/kob-stages.callables.test.mjs`

**Interfaces:**
- Consumes: `tallyKobGroup`, `rankKobGroup`, `kobTiedClusters`, `kobQualifiers`, `kobGameFromMatch` (Task 2); `kobRoundFields`, `kobSideKey`, `KobConfig` (Task 3); `loadKobAthleteNames` (Task 4).
- Produces (em `king-of-beach-stages.ts`):
  - `class KobStageError extends Error {reason: string; details: Record<string, unknown>}`
  - `type KobMatchDoc = {id: string; data: Record<string, unknown>}`
  - `kobMatchStarted(data: Record<string, unknown>): boolean` (em andamento, concluída, com `winnerId` ou com `sets` não vazio)
  - `kobGroupTables(matches: readonly KobMatchDoc[], stage: 1 | 2, groups: readonly {id: string; teamIds: string[]}[], pointsPerWin: number): {tables: KobGroupTable[]; complete: boolean}`
  - `planSecondStage(input: {config: KobConfig; groups: readonly {id: string; teamIds: string[]}[]; matches: readonly KobMatchDoc[]; names: ReadonlyMap<string, string>; confirmedOrder?: readonly string[]}): {qualified: string[]; fills: {matchId: string; fields: Record<string, unknown>}[]}`
  - `planFinal(input: {config: KobConfig; groups: readonly {id: string; teamIds: string[]}[]; stage2Qualified: readonly string[] | null; matches: readonly KobMatchDoc[]; names: ReadonlyMap<string, string>; categoryTeamIds: readonly string[]; partners: readonly [string, string]; confirmedOrder?: readonly [string, string]}): {finalists: [string, string]; partners: [string, string]; third: string | null; fill: {matchId: string; fields: Record<string, unknown>}}`
  - `kobStageDrift(input: {config: KobConfig; groups; matches; stage2Qualified: readonly string[] | null; finalists: readonly [string, string] | null}): {stage2: ReturnType<typeof kobDivergence>; final: ReturnType<typeof kobDivergence>}` (a Parte B porta esta para o alerta)

- [ ] **Step 1: Teste falhando (puro).**
  - `planSecondStage` com fase 1 incompleta → `kob_stage_incomplete`; com `qualifiers: 0` → `kob_no_second_stage`; com um jogo da fase 2 já iniciado → `kob_next_stage_started`.
  - Caminho feliz (2 grupos de 4, X=4): `qualified` na ordem 1ºA, 1ºB, 2ºA, 2ºB (ou a que o corte der); 3 `fills`, um por vaga da fase 2, cada um com lados, descrições, `kobSideA/B`, `kobTeamIds`, `kobSitsOut` e `kobSlots` removido (`FieldValue.delete()` fica para a casca: aqui o campo sai como `null` e a casca troca).
  - **Review Focus 2:** grupo de 4 morto por W.O. num torneio de 2 grupos, X=4 → sem `confirmedOrder` lança `kob_cut_tie` com `details.ties` contendo os três empatados e `details.proposed`; com `confirmedOrder` que só troca gente dentro do empate → passa; com `confirmedOrder` que inclui alguém fora do empate e fora do corte → `kob_cut_tie` de novo.
  - **Review Focus 3:** `kobStageDrift` com um placar da fase 1 corrigido depois do retrato → `stage2` não nulo; `planSecondStage` chamado de novo sem jogo iniciado na fase 2 → devolve os `fills` novos (regerar é chamar de novo).
  - `planFinal`: fase decisiva = fase 2, ou o grupo único da fase 1 quando `qualifiers: 0`. Parceiro igual a um finalista, os dois parceiros iguais, parceiro fora de `categoryTeamIds` → `kob_invalid_partner`. Parceiro eliminado na fase 1 → aceito. `fill.fields`: `teamAId = kobSideKey(1º, parceiro do 1º)`, `kobFinalists = {A: 1º, B: 2º}`, `kobTeamIds` com os 4, descrições `"Nome / Nome"`. `third` = 3º da fase decisiva. Empate 2º/3º sem `confirmedOrder` → `kob_cut_tie`. Final já iniciada → `kob_next_stage_started`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar o módulo puro.**
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Teste de fiação falhando** — `functions/test/kob-stages.callables.test.mjs`, no arranjo dos outros `test/*.callables.test.mjs` (Admin SDK no emulador, callable por `.run()`): semeia torneio com categoria de Rei, 8 equipes solo pagas, gera, conclui a fase 1 gravando `winnerId`/`sets` direto; `kobBuildSecondStage` preenche as 3 vagas e grava `categoryOps[cat].kobStage2.qualified`; conclui a fase 2; `kobBuildFinal` preenche a final e grava `kobFinal`. Usuário sem gestão → `permission-denied`.
- [ ] **Step 6: Implementar as callables** em `king-of-beach-ops.ts`: ler torneio + partidas da categoria + nomes, chamar o planejador, traduzir `KobStageError` em `HttpsError("failed-precondition", message, {reason, ...details})`, gravar `fills` e o retrato num único batch.
- [ ] **Step 7: Rodar e ver passar** — `npm run build && npm run test:callables`.
- [ ] **Step 8: Commit** — `feat(kob): segunda fase e final`.

### Task 6: Gatilhos de partida, campeão e agenda

**Files:**
- Modify: `functions/src/organizer-match-ops.ts` (`tryCompleteTournamentAfterFinal` :342, `shouldPropagateMatchAdvance` e vizinho :1528/:1555, `advanceBracketWinnerInternal`, `isMatchAutoSchedulable` :1604, `notifyMatchCalledToCourt` :702), `functions/src/tournament-completion.ts:19` (`isFinalMatchType`), `functions/src/league-ranking.ts:628` (`tryAwardLeagueStagePointsForMatch`), `functions/src/tournament-ranking.ts:592` (`tryAwardGlobalRankingForMatch`), `functions/src/rating-engine.ts:72`, `functions/src/tournament-match-gamification.ts:38`, `functions/src/match-live-follow-notify.ts:801`, `functions/src/match-schedule-allocation.ts:37` (`matchTeamIds`), `functions/src/notification-endpoints.ts:354-362`
- Test: `functions/src/kob-no-ranking.test.ts`, `functions/src/kob-match-wiring.test.ts`

**Interfaces:**
- Consumes: `isKingOfBeachMatch`, `isFixedTeamDuelMatch` (Task 3).
- Produces:
  - `kobChampionTeamId(match: Record<string, unknown>): string` em `king-of-beach-stages.ts` (id solo do finalista do lado de `winnerId`; `""` se não der para resolver)
  - `kobRoundIsPlanned(data: {kobTeamIds?: unknown; kobSlots?: unknown}): boolean` em `organizer-match-ops.ts`, ao lado de `kocRoundIsPlanned`
  - `matchRosterTeamIds(data: FirebaseFirestore.DocumentData): string[]` em `match-schedule-allocation.ts` (Rei: `kobTeamIds`; demais: o que `matchTeamIds` já devolve)

- [ ] **Step 1: Teste falhando.** `kob-no-ranking.test.ts`, espelhando `koc-no-ranking.test.ts`, com uma `kob_final` concluída: `shouldProcessRatingUpdate` → `false`; `shouldProcessTournamentMatchXp` → `false`; `shouldPropagateMatchAdvance` → `false`; `isFinalMatchType("kob_final")` → `true`; `isDuelMatch("kob_round")` → `true` (placar, mesa e W.O. continuam valendo). `kob-match-wiring.test.ts`:
  - **Review Focus 5:** `kobChampionTeamId({winnerId: "kobside_a_c", teamAId: "kobside_a_c", teamBId: "kobside_b_d", kobFinalists: {A: "a", B: "b"}})` → `"a"`; com `winnerId` do lado B → `"b"`.
  - `matchTeamIds` de uma `kob_round` devolve os 4 ids de `kobTeamIds` e **não** as chaves de lado; de um duelo comum, igual a hoje.
  - `isMatchAutoSchedulable`: vaga de fase 2 (lados vazios, `kobSlots` presente) → `true`; `kob_round` preenchida → `true`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
  - Trocar `isDuelMatch` por `isFixedTeamDuelMatch` em: rating (`rating-engine.ts:72`), XP (`tournament-match-gamification.ts:38`), avanço de chave e liga (`organizer-match-ops.ts:1528`, `:1555`), seguir ao vivo (`match-live-follow-notify.ts:801`). O ranking global e os palpites já reusam os predicados de rating e de XP (`tournament-ranking.ts:30`, `tournament-predictions.ts`), então saem juntos. **Não** trocar em `assertDuelMatch` (`organizer-match-ops.ts:184`) nem em `match-walkover-revert.ts:259`: placar, W.O. e reversão de W.O. valem para Rei.
  - Retorno antecipado para `isKingOfBeachMatch` **dentro** de `advanceBracketWinnerInternal`, de `tryAwardLeagueStagePointsForMatch` e de `tryAwardGlobalRankingForMatch` (que pontua toda partida concluída fora de grupo): `declareMatchWalkover` chama as duas direto (`organizer-match-ops.ts:926-936`), sem passar pelo gatilho.
  - `tryCompleteTournamentAfterFinal`: para `kob_final`, `championTeamId = kobChampionTeamId(after)`; se vier vazio, registra erro e não grava campeão.
  - `notifyMatchCalledToCourt` e o lembrete de partida passam a resolver os atletas por `matchRosterTeamIds`.
- [ ] **Step 4: Rodar e ver passar**, mais `node --test lib/koc-no-ranking.test.js lib/match-*.test.js`.
- [ ] **Step 5: Commit** — `feat(kob): partida de Rei fora de ranking, rating, XP, liga e palpites`.

### Task 7: Equipe solo com jogo publicado não é apagada

**Files:**
- Modify: `functions/src/tournament-team-matches.ts:13-26`
- Test: acrescentar caso em `functions/test/kob-stages.callables.test.mjs`

**Interfaces:**
- Produces: `teamAppearsInAnyMatch` com a mesma assinatura, agora com uma terceira consulta `where("kobTeamIds", "array-contains", id).limit(1)`.

- [ ] **Step 1: Teste falhando (Review Focus 4).** No emulador, depois de gerar a categoria: `teamAppearsInAnyMatch(db, projectId, <id solo de um atleta>)` → `true`; para uma equipe solo que não está em nenhum jogo → `false`.
- [ ] **Step 2: Rodar e ver falhar** — `npm run build && npm run test:callables`.
- [ ] **Step 3: Implementar** a terceira consulta no `Promise.all`.
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `fix(kob): equipe solo com jogo publicado conta como em chave`.

### Task 8: Reparo da categoria contra cliente antigo

**Files:**
- Create: `functions/src/king-of-beach-category-guard.ts`
- Modify: `functions/src/index.ts` (exportar `onTournamentUpdatedProtectKobCategory`)
- Test: `functions/src/king-of-beach-category-guard.test.ts`

**Interfaces:**
- Produces:
  - `planKobCategoryRepair(before: Record<string, unknown>, after: Record<string, unknown>): {categories: unknown[] | null; opsPatch: Record<string, unknown>} | null` (`null` = nada a reparar; `opsPatch` em caminhos pontilhados `categoryOps.<catId>.bracketFormatOverride`)
  - `onTournamentUpdatedProtectKobCategory` = `onDocumentUpdated("tournaments/{tournamentId}", …)`

- [ ] **Step 1: Teste falhando (Review Focus 1).**
  - Antes: categoria `c1` `king_of_beach` com `teamSize: 1`, `disputeType: "individual"`, `kobConfig`. Depois: mesma `c1` com `bracketFormat: "groups_knockout"`, sem `kobConfig`, `name` alterado → devolve `categories` com `c1` de volta a `king_of_beach` + `teamSize: 1` + `disputeType` + `kobConfig` de antes, **mantendo o `name` novo**.
  - Depois sem `c1` (categoria excluída) → `null`.
  - Depois com `c1` ainda `king_of_beach` e `kobConfig` válido mas diferente (organizador mudou a quantidade de grupos) → `null`.
  - `categoryOps.c1.bracketFormatOverride: "single_elimination"` → `opsPatch` volta para `"king_of_beach"` se `bracketStatus === "published"`, senão apaga o campo.
  - Rodar o plano sobre o próprio resultado → `null` (o gatilho não entra em laço).
  - Categoria que nunca foi Rei mudando de formato → `null`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.** O gatilho só escreve quando o plano não é `null`, com `update` (não `set`), e registra `logger.warn` com `tournamentId` e os ids reparados.
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(kob): reparo da categoria regravada por cliente antigo`.

### Task 9: Regra de negócio documentada e suíte inteira

**Files:**
- Create: `docs/business-rules/king-of-beach.md`
- Modify: `docs/business-rules/categories.md` (linha do formato na lista de formatos)

- [ ] **Step 1: Escrever** `king-of-beach.md` com: as três fases, a tabela de tamanhos de grupo, a ordem de classificação, a regra do corte, W.O. sem substituto, "não pontua", os campos `kob*` e o porquê da chave de lado. Fonte: o desenho, seções 4, 4.1 e 4.2.
- [ ] **Step 2: Suíte inteira** — `cd functions && npm run lint && npm test && npm run test:callables` → PASS.
- [ ] **Step 3: Commit** — `docs(kob): regra de negócio do Rei/Rainha da Praia`.

## Deploy

Fora do plano de código, e só com pedido do dono: functions no DEV a partir de um worktree limpo (o deploy empacota arquivo não rastreado). Sem rules e sem índices. A Parte B depende de `generateCategoryBracket`, `kobBuildSecondStage`, `kobBuildFinal` e do gatilho de reparo estarem no ar.
