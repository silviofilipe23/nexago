# Rei / Rainha da Praia · Parte B: portal do organizador — plano

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O organizador cria uma categoria Rei/Rainha da Praia, gera os grupos, acompanha a classificação individual, gera a segunda fase, monta a final com os parceiros escolhidos e vê o pódio, tudo no portal.

**Architecture:** O formato entra como mais um `TournamentBracketSystem`. A partida ganha um campo opcional `kob` no modelo do portal (mesmo padrão do `koc`), e as telas de duelo passam a montar os dois atletas de cada lado por ele. Rodízio, tabela e corte são portados para `frontend/shared/king-of-beach/` (o portal do atleta vai reusar) e travados contra o servidor por um arquivo de casos compartilhado. A tela de Chaveamento ganha um componente próprio para as três fases.

**Tech Stack:** Angular 20 (standalone, signals), Firestore Web SDK, Karma/Jasmine, callables da Parte A.

**Spec:** `docs/superpowers/specs/2026-12-21-rei-rainha-da-praia-design.md`

Plano irmão: A `2026-12-22-rei-rainha-da-praia-a-servidor.md` (**vem primeiro**; o contrato de dados e as callables estão na seção "Dados" de lá).

## Global Constraints

- Rótulos: formato "Rei/Rainha da Praia" na lista; título da categoria "Rei da Praia" (`gender: 'male'`) ou "Rainha da Praia" (`'female'`). Categoria mista não oferece o formato.
- Só no vôlei de praia (`sport === 'beachVolleyball'`), como o KOTC.
- Escolher o formato fixa `dispute: 'individual'` e esconde os chips de dupla/trio. Formato Rei não se troca depois que a categoria existe (rádios de formato desabilitados, com a explicação "Para mudar o formato, exclua a categoria e crie outra").
- Grupo de **4 a 8**; X (`qualifiers`) **0** (só com um grupo) ou **4 a 8**, menor que o total de vagas; `pointsPerWin` padrão **3**.
- Jogos por grupo 3 / 5 / 6 / 7 / 14; jogos por atleta 3 / 4 / 4 / 4 / 7. Aviso ao escolher 6 ou 7: "Com 6 ou 7 atletas no grupo, cada um joga 4 vezes e não chega a fazer dupla com todos."
- Fases na UI: "Classificatória", "Segunda fase", "Final". Nunca "kob" em tela.
- Fora do elenco, quem lê a partida usa `teamADescription`/`teamBDescription` ("Nome1 / Nome2").
- Nada de `confirm()` nativo: diálogos do painel. Erros de callable passam por mensagem amigável, nunca o texto cru.
- Tokens `--nx-*` do painel; nada de cor solta. Strings em português, código em inglês. Commits sem linha de co-autoria.
- Comandos (de `frontend/`): spec único `npx ng test organizer --watch=false --browsers=ChromeHeadless --include='**/<arquivo>.spec.ts'`; tipos `npx tsc -p projects/organizer/tsconfig.app.json --noEmit`.

## Review Focus

1. Número de pagos diferente do planejado (13 pagos para 3 grupos de 4) → a tela de gerar propõe 5 · 4 · 4, deixa ajustar e não publica divisão com grupo fora de 4–8. Task 4.
2. Empate cruzando a linha de corte → "Gerar segunda fase" abre a confirmação de ordem em vez de falhar com erro cru. Task 6.
3. Placar da classificatória corrigido depois de gerada a segunda fase → alerta com quem entrou e quem saiu, e botão de regerar só enquanto a segunda fase não começou. Task 6.
4. Organizador abre para edição um torneio com categoria de Rei e salva sem tocar nela → `kobConfig`, `teamSize: 1` e o formato voltam idênticos para o Firestore. Task 1.
5. Partida ainda em vaga (segunda fase não gerada) na agenda e na lista de jogos → aparece com o rótulo da vaga ("1º classificado / 4º classificado"), agendável, sem abrir placar. Task 7.

---

### Task 1: Modelo e mapper da categoria

**Files:**
- Modify: `frontend/projects/organizer/src/app/painel/data/tournament-create.model.ts` (`TournamentBracketSystem` :34, rótulos :376-394, `bracketSystemsForSport` :399, `SUPPORTED_BRACKET_SYSTEMS` :405, `TournamentCategoryDraft` :117, `BRACKET_FORMAT_FIRESTORE` :691, `bracketSystemFromRaw` :700, validação perto de :915)
- Modify: `frontend/projects/organizer/src/app/painel/data/tournament-create-mapper.ts` (`categoryToMap` :74, `categoryFromMap` :398)
- Test: `frontend/projects/organizer/src/app/painel/data/tournament-create.kob-roundtrip.spec.ts`

**Interfaces:**
- Produces:
  - `TournamentBracketSystem` ganha `'kingOfBeach'`; Firestore `'king_of_beach'`
  - `interface KobDraftConfig {groupCount: number; groupSize: number; qualifiers: number; pointsPerWin: number}`
  - `TournamentCategoryDraft.kob: KobDraftConfig` (sempre presente; padrão `DEFAULT_KOB_CONFIG = {groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3}`)
  - `kobTitle(gender: CategoryGender): string` → "Rei da Praia" / "Rainha da Praia"
  - `kobConfigError(config: KobDraftConfig): string | null` (mensagem em português ou `null`)
  - `withBracketSystem(category: TournamentCategoryDraft, system: TournamentBracketSystem): TournamentCategoryDraft` — ao escolher `kingOfBeach`, devolve cópia com `dispute: 'individual'`

- [ ] **Step 1: Teste falhando.**
  - `bracketSystemsForSport('beachVolleyball')` inclui `'kingOfBeach'`; `('beachTennis')` não.
  - `bracketSystemFromRaw('king_of_beach') === 'kingOfBeach'`.
  - **Review Focus 4:** `categoryFromMap(categoryToMap(cat))` para uma categoria `kingOfBeach` com `kob = {groupCount: 3, groupSize: 5, qualifiers: 4, pointsPerWin: 3}` devolve o mesmo `kob`; o map tem `bracketFormat: 'king_of_beach'`, `teamSize: 1`, `disputeType: 'individual'`, `kobConfig` igual. Categoria de outro formato **não** grava `kobConfig`.
  - `kobConfigError`: `groupSize` 3 ou 9 → erro; `qualifiers: 0` com `groupCount: 2` → erro; `qualifiers: 8` com `1 × 8` vagas → erro (precisa ser menor que o total); `{2, 4, 4, 3}` → `null`.
  - Validação do rascunho: categoria `kingOfBeach` com `gender: 'mixed'` → erro "Rei/Rainha da Praia precisa ser uma categoria masculina ou feminina"; em esporte que não é vôlei de praia → erro, como o KOTC (:915).
  - `withBracketSystem(cat, 'kingOfBeach').dispute === 'individual'`, sem mutar `cat`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.** Rótulo curto "Rei/Rainha da Praia"; descrição "Inscrição individual. As duplas mudam a cada rodada e a classificação é por atleta."
- [ ] **Step 4: Rodar e ver passar**, mais `--include='**/tournament-create*.spec.ts'`.
- [ ] **Step 5: Commit** — `feat(kob): formato Rei/Rainha da Praia no modelo do torneio`.

### Task 2: Rodízio, tabela e corte compartilhados

**Files:**
- Create: `frontend/shared/king-of-beach/rotation.ts`, `frontend/shared/king-of-beach/standings.ts`, `frontend/shared/king-of-beach/kob-cases.json`
- Create: `functions/test/kob-parity.test.mjs`
- Modify: `functions/package.json` (acrescentar `test/kob-parity.test.mjs` ao script `test`)
- Test: `frontend/projects/organizer/src/app/painel/data/kob-shared.spec.ts`

**Interfaces:**
- Produces (mesmos nomes e formas da Parte A, Tasks 1, 2 e 5; `teamId` sempre o id solo):
  - `rotation.ts`: `DOUBLES_ROTATION_SIZES`, `DoublesGame`, `doublesRotation(groupSize)`, `gamesPerAthlete(groupSize)`, `kobGroupSizes(athleteCount, groupCount): number[] | null` (`null` em vez de lançar), `kobSerpentineGroups(teamIds, sizes)`
  - `standings.ts`: `KobGame`, `KobRow`, `KobGroupTable`, `tallyKobGroup`, `rankKobGroup`, `kobTiedClusters`, `kobQualifiers`, `kobDivergence`
  - `kob-cases.json`: `{rotation: [{size, games}], standings: [{athleteIds, games, pointsPerWin, seedOrder, expectedOrder, expectedRows}], qualifiers: [{groups, count, expectedQualified, expectedCutTies}]}`

- [ ] **Step 1: Escrever `kob-cases.json`** com: a tabela completa de cada tamanho (4 a 8, copiada da Parte A, Task 1); os casos de tabela e de corte da Parte A, Task 2 (incluindo o grupo de 4 morto por W.O. e o corte entre grupos de tamanhos diferentes).
- [ ] **Step 2: Teste falhando nos dois lados.** `kob-shared.spec.ts` roda cada caso do JSON contra `frontend/shared/king-of-beach/*`. `functions/test/kob-parity.test.mjs` roda os mesmos casos contra `lib/doubles-rotation.js` e `lib/king-of-beach-standings.js`.
- [ ] **Step 3: Rodar e ver falhar** — o spec do portal falha (módulo inexistente); `cd functions && npm run build && node --test test/kob-parity.test.mjs` passa (o servidor já existe) ou acusa caso errado no JSON, que se corrige no JSON.
- [ ] **Step 4: Implementar** `rotation.ts` e `standings.ts` como porta direta dos módulos do servidor.
- [ ] **Step 5: Rodar e ver passar** nos dois lados.
- [ ] **Step 6: Commit** — `feat(kob): rodízio e tabela compartilhados, com paridade contra o servidor`.

### Task 3: Wizard de criação

**Files:**
- Modify: `frontend/projects/organizer/src/app/painel/eventos/wizard/criar-torneio.component.ts` (chips de disputa :275, rádios de formato :388-402, bloco de config do KOTC :440-466 como modelo, `selectBracket` :1266)
- Modify: `frontend/projects/organizer/src/app/painel/eventos/wizard/categoria-resumo.ts:63`, `frontend/projects/organizer/src/app/painel/eventos/categoria-detalhe.component.ts:45`
- Create: `frontend/projects/organizer/src/app/painel/data/kob-plan-summary.ts`
- Test: `frontend/projects/organizer/src/app/painel/data/kob-plan-summary.spec.ts`

**Interfaces:**
- Consumes: `KobDraftConfig`, `kobConfigError`, `withBracketSystem`, `kobTitle` (Task 1); `gamesPerAthlete`, `doublesRotation` (Task 2).
- Produces: `kobPlanSummary(config: KobDraftConfig): {spots: number; stage1Games: number; gamesPerAthlete: number; stage2Games: number; qualifierText: string; partialRotation: boolean}`

- [ ] **Step 1: Teste falhando.** `kobPlanSummary`:
  - `{3, 5, 4, 3}` → `spots: 15`, `stage1Games: 15`, `gamesPerAthlete: 4`, `stage2Games: 3`, `qualifierText: "Passam os três 1ºs e o melhor 2º"`, `partialRotation: false`.
  - `{2, 4, 4, 3}` → `qualifierText: "Passam o 1º e o 2º de cada grupo"`.
  - `{1, 8, 4, 3}` → `stage1Games: 14`, `qualifierText: "Passam os 4 primeiros do grupo"`.
  - `{4, 6, 6, 3}` → `qualifierText: "Passam os quatro 1ºs e os dois melhores 2ºs"`, `partialRotation: true`.
  - `{1, 5, 0, 3}` → `stage2Games: 0`, `qualifierText: "Sem segunda fase: os dois primeiros vão direto à final"`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar `kobPlanSummary`** e o bloco do wizard: campos "Grupos", "Atletas por grupo" (4 a 8), "Classificam para a segunda fase" (lista 4 a 8 limitada a menos que o total; opção "Sem segunda fase" só com 1 grupo) e "Pontos por vitória"; abaixo, o resumo em uma linha ("15 vagas · 15 jogos na classificatória, 4 por atleta · passam os três 1ºs e o melhor 2º · segunda fase com 4, mais 3 jogos · final") e o aviso de 6/7 quando `partialRotation`. Selecionar o formato usa `withBracketSystem`; os chips de disputa somem; em categoria já existente de Rei os rádios de formato ficam desabilitados com a explicação. `categoria-resumo.ts` e `categoria-detalhe` mostram `kobTitle(gender)` e o resumo.
- [ ] **Step 4: Rodar e ver passar**, mais `tsc --noEmit`.
- [ ] **Step 5: Commit** — `feat(kob): wizard da categoria Rei/Rainha da Praia`.

### Task 4: Gerar grupos e jogos

**Files:**
- Modify: `frontend/projects/organizer/src/app/painel/eventos/seeds.component.ts` (`BracketFormat` :75, `FORMAT_LABEL` :77, `formats` :1132, `publish()` :1914), `frontend/projects/organizer/src/app/painel/data/organizer-ops.service.ts:69-90` (`GenerateBracketParams.format`), `frontend/projects/organizer/src/app/painel/data/bracket-eligibility.ts:13`
- Create: `frontend/projects/organizer/src/app/painel/eventos/kob-grupos-editor.component.ts`, `frontend/projects/organizer/src/app/painel/data/kob-generation.ts`
- Test: `frontend/projects/organizer/src/app/painel/data/kob-generation.spec.ts`

**Interfaces:**
- Consumes: `kobGroupSizes`, `kobSerpentineGroups`, `doublesRotation` (Task 2); `generateCategoryBracket` (existente).
- Produces (em `kob-generation.ts`):
  - `interface KobGenerationDraft {sizes: number[]; groups: {id: string; teamIds: string[]}[]; qualifiers: number}`
  - `proposeKobGeneration(paidTeamIds: readonly string[], planned: KobDraftConfig): KobGenerationDraft | null` (`null` com menos de 4 pagos)
  - `kobGenerationError(draft: KobGenerationDraft, paidTeamIds: readonly string[]): string | null`
  - `kobRoundsPreview(group: {id: string; teamIds: string[]}, names: ReadonlyMap<string, string>): {round: number; sideA: string; sideB: string; sitsOut: string[]}[]`
  - `kobGenerationErrorMessage(reason: string | undefined): string` (traduz `kob_field_too_small`, `kob_invalid_layout`, `kob_invalid_qualifiers`, `kob_format_mismatch`)

- [ ] **Step 1: Teste falhando.**
  - **Review Focus 1:** `proposeKobGeneration(<13 ids>, {groupCount: 3, groupSize: 4, qualifiers: 4, pointsPerWin: 3})` → `sizes: [5, 4, 4]`, grupos A/B/C em serpentina cobrindo os 13, `qualifiers: 4`.
  - Pagos iguais ao planejado (12 para 3×4) → `sizes: [4, 4, 4]`.
  - Planejado inviável com os pagos (9 pagos, 3 grupos) → repropõe com menos grupos (`[5, 4]`), nunca devolve grupo fora de 4–8.
  - 6 pagos com `qualifiers: 6` → `qualifiers` rebaixado para o maior válido abaixo do total, ou `0` quando sobra um grupo só e nenhum X de 4+ cabe.
  - `kobGenerationError`: grupo de 3, soma diferente dos pagos, id repetido, `qualifiers >= total` → mensagem; rascunho válido → `null`.
  - `kobRoundsPreview` de um grupo de 5 → 5 linhas, cada uma com um nome em `sitsOut`, lados no formato "Ana / Bia".
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar** `kob-generation.ts` e o editor: quantidade de grupos (− / +), tamanho de cada grupo, atletas arrastáveis entre grupos (mesma interação do `groupsPreview` atual), X, e a prévia das rodadas por grupo. Em `seeds.component.ts`, categoria de Rei esconde o seletor de formato, mostra o editor e publica com `format: 'king_of_beach'`, `seeds`, `groupsPreview: draft.groups` e `bracketConfig: {groupCount, groupSize: maior tamanho, qualifiers, pointsPerWin}`. Botão de publicar desabilitado enquanto `kobGenerationError` não for `null`, com a mensagem ao lado.
- [ ] **Step 4: Rodar e ver passar**, mais `tsc --noEmit`.
- [ ] **Step 5: Commit** — `feat(kob): geração de grupos e jogos no portal`.

### Task 5: Partida com elenco no repositório

**Files:**
- Modify: `frontend/projects/organizer/src/app/painel/data/matches-repository.ts` (`TournamentMatch` :55, `rawMatchFromDoc` :321, rótulo da rodada :227, `listMatches` :681), `frontend/projects/organizer/src/app/painel/data/organizer-ops.service.ts` (novas callables)
- Create: `frontend/projects/organizer/src/app/painel/data/kob.ts`
- Test: `frontend/projects/organizer/src/app/painel/data/matches-repository.kob.spec.ts`

**Interfaces:**
- Produces:
  - Em `kob.ts`: `interface KobMatchState {stage: 1 | 2 | null; groupId: string; sideA: string[]; sideB: string[]; sitsOut: string[]; slots: {A: [string, string]; B: [string, string]} | null; finalists: {A: string; B: string} | null; isFinal: boolean; isPlaceholder: boolean}`; `kobStateFrom(matchType: string, data: Record<string, unknown>): KobMatchState | null`; `kobRoundLabel(state: KobMatchState, round: number): string`
  - `TournamentMatch.kob?: KobMatchState | null`
  - Em `organizer-ops.service.ts`: `kobBuildSecondStage(params: {tournamentId: string; categoryId: string; confirmedOrder?: string[]}): Promise<{qualified: string[]}>`; `kobBuildFinal(params: {tournamentId: string; categoryId: string; partners: [string, string]; confirmedOrder?: [string, string]}): Promise<{finalists: [string, string]}>`

- [ ] **Step 1: Teste falhando.**
  - Doc `kob_round` da fase 1 → `match.kob` com `stage: 1`, lados com 2 ids, `isPlaceholder: false`; `team1Label` = `teamADescription` (a chave de lado não tem doc em `teams`).
  - **Review Focus 5:** doc em vaga (lados vazios, `kobSlots`) → `isPlaceholder: true`, `team1Label === "1º classificado / 4º classificado"`.
  - `kobRoundLabel`: fase 1 grupo B rodada 2 → "Classificatória · Grupo B · Rodada 2"; fase 2 → "Segunda fase · Rodada 1"; final → "Final".
  - Doc de duelo comum → `kob` ausente ou `null`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar e ver passar**, mais `--include='**/matches-repository*.spec.ts'`.
- [ ] **Step 5: Commit** — `feat(kob): elenco da partida no modelo do portal`.

### Task 6: Tela das três fases

**Files:**
- Create: `frontend/projects/organizer/src/app/painel/chaveamento/kob-fases.component.ts`, `frontend/projects/organizer/src/app/painel/chaveamento/kob-fases.ts` (seletores puros), `frontend/projects/organizer/src/app/painel/chaveamento/kob-corte-dialog.component.ts`, `frontend/projects/organizer/src/app/painel/chaveamento/kob-final-dialog.component.ts`
- Modify: `frontend/projects/organizer/src/app/painel/chaveamento/chaveamento.component.ts` e `grupos.component.ts:520-560` (categoria de Rei renderiza `kob-fases` no lugar da tabela de grupos e da árvore)
- Test: `frontend/projects/organizer/src/app/painel/chaveamento/kob-fases.spec.ts`

**Interfaces:**
- Consumes: `tallyKobGroup`, `rankKobGroup`, `kobQualifiers`, `kobTiedClusters`, `kobDivergence` (Task 2); `TournamentMatch.kob`, `kobBuildSecondStage`, `kobBuildFinal` (Task 5).
- Produces (em `kob-fases.ts`):
  - `interface KobPhaseView {tables: {groupId: string; rows: (KobRow & {name: string; place: number; qualifying: boolean})[]}[]; complete: boolean; started: boolean}`
  - `interface KobCategoryView {config: KobDraftConfig; stage1: KobPhaseView; stage2: KobPhaseView | null; qualified: string[]; cutTies: string[][]; stage2Drift: ReturnType<typeof kobDivergence>; finalists: [string, string] | null; finalTie: string[] | null; finalDrift: ReturnType<typeof kobDivergence>; final: TournamentMatch | null; nextAction: 'wait_stage1' | 'build_stage2' | 'wait_stage2' | 'build_final' | 'wait_final' | 'done'}`
  - `buildKobCategoryView(input: {config: KobDraftConfig; groups: {id: string; teamIds: string[]}[]; matches: readonly TournamentMatch[]; names: ReadonlyMap<string, string>; stage2Snapshot: string[] | null; finalSnapshot: {finalists: [string, string]} | null}): KobCategoryView`
  - `kobPartnerOptions(categoryTeamIds: readonly string[], finalists: readonly [string, string], otherPartner: string | null): string[]`

- [ ] **Step 1: Teste falhando.**
  - Classificatória em andamento → `nextAction: 'wait_stage1'`; linhas com `qualifying` marcando quem estaria dentro do corte agora.
  - Classificatória completa, fase 2 em vaga → `'build_stage2'`, `qualified` com X ids.
  - **Review Focus 2:** grupo morto por W.O. cruzando o corte → `cutTies` não vazio (a tela abre `kob-corte-dialog` antes de chamar a callable, e manda `confirmedOrder`).
  - **Review Focus 3:** `stage2Snapshot` diferente do corte atual → `stage2Drift` com `added`/`removed`; `stage2.started === false` → a tela oferece regerar; `started === true` → só o alerta.
  - Fase 2 completa → `'build_final'`, `finalists` = dois primeiros; empate 2º/3º → `finalTie`.
  - `qualifiers: 0` → `stage2 === null` e `'build_final'` logo depois da classificatória.
  - `kobPartnerOptions(["a","b","c","d","e"], ["a","b"], "c")` → `["d","e"]`.
  - Final concluída → `'done'`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar seletores e telas.**
  - `kob-fases`: três seções (Classificatória, Segunda fase, Final). Tabela por atleta com J, V, D, Pts, PM, PS, Saldo e Aprov. (%); linha de corte desenhada; jogos por rodada abaixo de cada tabela ("Rodada 2 · Ana / Carla × Bia / Duda · folga: Eva").
  - Ação principal conforme `nextAction`: "Gerar segunda fase" (lista os classificados em ordem; com `cutTies`, abre `kob-corte-dialog` para ordenar os empatados) e "Montar a final" (`kob-final-dialog`: parceiro do 1º primeiro, depois o do 2º, busca por nome em `kobPartnerOptions`).
  - Alerta de divergência no padrão visual do `og-koc-drift` (`role="status"`, `data-warning="kob-stage2-drift"` / `"kob-final-drift"`), com "Regerar" só quando a fase seguinte não começou.
  - Erros das callables por `reason`: `kob_stage_incomplete` "Ainda há jogos em aberto nesta fase", `kob_next_stage_started` "A fase seguinte já começou; não dá mais para regerar", `kob_invalid_partner` "Escolha um atleta da categoria que não seja finalista nem o parceiro do outro", `kob_cut_tie` reabre o diálogo de ordem.
- [ ] **Step 4: Rodar e ver passar**, mais `tsc --noEmit`.
- [ ] **Step 5: Commit** — `feat(kob): classificação por atleta, segunda fase e final no Chaveamento`.

### Task 7: Jogos, agenda, placar e mesa

**Files:**
- Modify: `frontend/projects/organizer/src/app/painel/chaveamento/jogos.component.ts`, `agendamento.component.ts` (:1598, :2175+), `placar.component.ts:667`, `mesa-ao-vivo.component.ts` (:1637 jogadores, :1666 saque por slot)
- Create: `frontend/projects/organizer/src/app/painel/chaveamento/kob-match-view.ts`
- Test: `frontend/projects/organizer/src/app/painel/chaveamento/kob-match-view.spec.ts`

**Interfaces:**
- Consumes: `TournamentMatch.kob`, `kobRoundLabel` (Task 5).
- Produces (em `kob-match-view.ts`):
  - `kobSidePlayers(match: TournamentMatch, side: 'A' | 'B', profiles: ReadonlyMap<string, {name: string; photoUrl: string | null}>): {teamId: string; name: string; photoUrl: string | null}[]` (dois por lado; resolve pelo id solo)
  - `kobBusyTeamIds(match: TournamentMatch): string[]` (os 4 ids solo; `[]` em vaga)
  - `kobCanScore(match: TournamentMatch): boolean` (`false` em vaga)

- [ ] **Step 1: Teste falhando.** `kobSidePlayers` devolve os dois atletas de cada lado na ordem de `kob.sideA`/`sideB`, com nome e foto; id sem perfil cai no nome extraído da descrição ("Ana / Bia" → "Ana", "Bia"). `kobBusyTeamIds` devolve 4 ids para partida preenchida e `[]` para vaga. **Review Focus 5:** `kobCanScore` de vaga → `false`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar e ligar.**
  - `jogos`: rótulo da rodada por `kobRoundLabel`, folga ao lado, vaga sem botão de placar.
  - `agendamento`: conflito e descanso por atleta usando `kobBusyTeamIds` no lugar de `teamAId`/`teamBId`; vaga agendável com o rótulo da vaga.
  - `placar` e `mesa-ao-vivo`: nomes e fotos dos dois atletas de cada lado por `kobSidePlayers` (hoje a mesa buscaria um doc de equipe que não existe e mostraria "Atleta 1/2"); o saque por slot continua 1/2 dentro do lado.
- [ ] **Step 4: Rodar e ver passar**, mais `--include='**/chaveamento/*.spec.ts'` e `tsc --noEmit`.
- [ ] **Step 5: Commit** — `feat(kob): jogos, agenda, placar e mesa com o elenco da partida`.

### Task 8: Pódio e rótulos de inscrição

**Files:**
- Modify: `frontend/projects/organizer/src/app/painel/podio/podio.ts:42` (ramo ao lado de `kocPodium`), `frontend/projects/organizer/src/app/inscricoes/inscricoes.component.ts:709`
- Test: `frontend/projects/organizer/src/app/painel/podio/podio.kob.spec.ts`

**Interfaces:**
- Consumes: `TournamentMatch.kob` (Task 5); `categoryOps[catId].kobFinal` (contrato da Parte A).
- Produces: `kobPodium(final: TournamentMatch, kobFinal: {finalists: [string, string]; partners: [string, string]; third: string | null} | null): PodioResult | null`

- [ ] **Step 1: Teste falhando.** Final concluída com o lado A vencedor → 1º = `kobFinalists.A`, 2º = `kobFinalists.B`, 3º = `kobFinal.third`; lado B vencedor inverte 1º e 2º; final por W.O. → mesmo resultado; `kobFinal` ausente → 1º e 2º saem de `kobFinalists` e o 3º fica vazio; final não concluída → `null`. Os parceiros não aparecem em nenhuma posição.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar**, e na lista de inscrições trocar "duplas"/"equipes" por "atletas" quando a categoria é de Rei (o cabeçalho e o contador).
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(kob): pódio do Rei/Rainha e rótulos de inscrição individual`.

### Task 9: Verificação ponta a ponta

- [ ] **Step 1: Suíte e tipos** — `npx ng test organizer --watch=false --browsers=ChromeHeadless` e `npx tsc -p projects/organizer/tsconfig.app.json --noEmit` → PASS. `cd functions && npm test` (inclui `kob-parity`).
- [ ] **Step 2: Roteiro no navegador** contra o DEV com a Parte A publicada (o deploy é decisão do dono): criar torneio de vôlei de praia com categoria "Rainha da Praia" 2 grupos de 4, X=4; inscrever 8 atletas pela tela de nova inscrição; gerar; conferir 6 jogos + 3 vagas + final na lista e na agenda; lançar a classificatória pelo placar rápido e um jogo pela mesa ao vivo (dois nomes por lado); gerar a segunda fase; corrigir um placar da classificatória e ver o alerta; lançar a segunda fase; montar a final escolhendo uma eliminada como parceira; lançar a final; conferir o pódio.
- [ ] **Step 3: Segundo roteiro**: 1 grupo de 5, "Sem segunda fase"; declarar W.O. num jogo; conferir tabela e final.
- [ ] **Step 4: Registrar** o que foi conferido e o que não foi (overlay e LED ficam para a Parte E) no fim deste arquivo, em "Verificação".
