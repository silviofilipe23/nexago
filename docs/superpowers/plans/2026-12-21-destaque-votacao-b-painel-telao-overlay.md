# Votação do destaque · Parte B: painel do organizador, telão e overlay — plano

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Telas O1–O3 (item "Destaque"), telão T1, gráficos C1 na Transmissão e cards V1–V3 no overlay.

**Architecture:** Tudo no projeto Angular `frontend/projects/organizer`. Uma camada de dados (`painel/data/tournament-voting*.ts`) lê os documentos da Parte A; regras de tela ficam em arquivos puros com spec; componentes só desenham. O overlay segue lendo só documentos públicos e só exibindo.

**Tech Stack:** Angular (signals, standalone), Firebase JS SDK, Karma/Jasmine, `qrcode` (já instalado).

**Spec:** `docs/superpowers/specs/2026-12-21-destaque-da-categoria-votacao-design.md` · **Depende de:** Parte A (`2026-12-21-destaque-votacao-a-servidor.md`, seção "Dados").

## Global Constraints

- Textos exatamente como no canvas aprovado (https://claude.ai/artifact/CCHnQjoxAVjtcdtZ1AV2m1): O1–O3, T1, C1, V1–V3.
- Link da votação: `${environment.athleteAppUrl}/votacao/{tournamentId}/{categoryId}` (rota pública do portal, Parte C).
- Item "Destaque" só aparece com `appConfig/tournamentVoting.enabled === true` **e** papel `owner` ou `manager` (não `eventAdmin`, não `media`).
- Na reta final, nenhuma tela pública mostra números; o painel (O2/O3) continua mostrando, lido de `votingTallies`.
- Overlay: só lê `tournamentVoting/{tid}` e `votingStandings/{cat}`; nenhum controle na tela do ar.
- Ciclo da chamada (V1/V2): atraso 150 s, visível 20 s, intervalo 300 s; nunca no ar junto com o card de doação (cede para a doação).
- Prêmio dividido: R1/O3/T1/V3 empilham os nomes de `winners` com o selo "Prêmio dividido".
- `--nx-*` tokens e prefixo `og-`; confirmação com `OgConfirmDialogComponent`, nunca `confirm()`.
- Comandos (de `frontend/`): spec único `npx ng test organizer --watch=false --browsers=ChromeHeadless --include='**/<arquivo>.spec.ts'`; tipos `npx tsc -p projects/organizer/tsconfig.app.json --noEmit`.

## Review Focus

1. Overlay aberto antes de existir votação no torneio → nada no ar, sem erro no console (documento ausente = votação desligada).
2. Partida no ar de categoria sem votação, ou com votação `waiting`/`closed`/`cancelled` → V1/V2 não entram.
3. Recarregar o OBS com um "Mostrar agora" antigo no `control` → não reexibe (linha de base do primeiro snapshot).
4. "Destaque eleito" com a categoria ainda `closed` → botão travado no C1; o overlay também ignora o comando.
5. Organizador sem a chave `appConfig` (ou papel Mídia) abrindo `/painel/eventos/:id/destaque` pela URL → redirecionado para a visão geral.

Cada linha tem teste na task dona (Tasks 2, 5, 6).

---

### Task 1: Camada de dados da votação

**Files:**
- Create: `frontend/projects/organizer/src/app/painel/data/tournament-voting.ts` (tipos + parsers)
- Create: `frontend/projects/organizer/src/app/painel/data/tournament-voting-repository.ts`
- Modify: `frontend/projects/organizer/src/app/painel/data/organizer-ops.service.ts`
- Test: `frontend/projects/organizer/src/app/painel/data/tournament-voting.spec.ts`

**Interfaces:**
- Produces:
  - Tipos `VotingConfig`, `VotingStandings`, `VotingTally`, `VotingPhase` espelhando a seção "Dados" da Parte A.
  - `votingConfigFromRaw(raw: unknown): VotingConfig | null`, `votingStandingsFromRaw(raw: unknown): VotingStandings | null`, `votingTallyFromRaw(raw: unknown): VotingTally | null`
  - `watchVotingConfig(tid, onChange, onError?): Unsubscribe`, `watchVotingStandings(tid, onChange: (byCategory: Record<string, VotingStandings>) => void, onError?)`, `watchVotingStanding(tid, categoryId, onChange, onError?)`, `watchVotingTallies(tid, onChange, onError?)`, `loadVotingFlag(): Promise<boolean>`
  - `OrganizerOpsService.saveTournamentVotingConfig(input): Promise<{opened: string[]; cancelled: string[]}>`, `.announceTournamentVoting(tid, categoryId): Promise<void>`
  - `votingLink(athleteBaseUrl: string, tid: string, categoryId: string): string`

- [ ] **Step 1: Spec que falha**: parsers aceitam o doc completo; doc ausente → null; `phase` desconhecida → `waiting`; `leaders` ausente → `[]`; `votingLink('https://atleta.nexago.com.br/', 't1', 'c1')` → `'https://atleta.nexago.com.br/votacao/t1/c1'`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar** no molde de `broadcast-control-repository.ts` / `loadPlansMenuFlag()`.
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): dados da votação no painel`

### Task 2: Menu, rota e guarda do "Destaque"

**Files:**
- Modify: `frontend/projects/organizer/src/app/painel/shell/panel-nav.model.ts` (`tournamentNav`: item `{label: 'Destaque', icon: 'star', link: \`${base}/destaque\`, area: 'evento'}` depois de "Telão"; só com `opts.voting === true`)
- Create: `frontend/projects/organizer/src/app/painel/shell/voting-menu.service.ts` (`VotingMenuService.enabled` signal, como `PlansMenuService`)
- Modify: `frontend/projects/organizer/src/app/painel/shell/panel-shell.component.ts:446` (passa `voting`)
- Modify: `frontend/projects/organizer/src/app/app.routes.ts` (filhos de `eventos/:id`: `destaque`, `destaque/configurar`, `destaque/:categoryId`, com `canActivate: [votingAreaGuard]`)
- Create: `frontend/projects/organizer/src/app/painel/destaque/voting-area.guard.ts`
- Test: `panel-nav.model.spec.ts`, `app.routes.spec.ts`, `voting-area.guard.spec.ts`

**Interfaces:**
- Produces: rotas `.../destaque` (O2, ou O1 se a votação está desligada), `.../destaque/configurar` (O1), `.../destaque/:categoryId` (O3); `votingAreaGuard` (flag ligada e `myRole` ∈ {owner, manager}, senão `UrlTree` para a visão geral).

- [ ] **Step 1: Specs que falham**: menu sem `voting` não tem "Destaque"; com `voting` tem, depois de "Telão"; Mídia continua só com Transmissão; as três rotas existem (`findRoute`); guarda nega `eventAdmin`, `media` e flag desligada.
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar.** **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): item Destaque no painel do torneio`

### Task 3: O1 · Ligar e configurar

**Files:**
- Create: `frontend/projects/organizer/src/app/painel/destaque/destaque-config.component.ts` (+ `.html`, `.scss`)
- Create: `frontend/projects/organizer/src/app/painel/destaque/voting-rules-text.ts`
- Test: `voting-rules-text.spec.ts`, `destaque-config.component.spec.ts`

**Interfaces:**
- Consumes: Task 1.
- Produces: `votingRulesText(awardName: string): string` — o texto do regulamento, exatamente:

```
Destaque da categoria ({awardName}): eleito por votação no app e no portal nexaGO. Vota qualquer conta nexaGO, uma vez por categoria; o voto é secreto. Atleta inscrito na categoria vale 3 votos nela; o público vale 1. Ninguém vota em si mesmo nem no parceiro. A votação abre quando a chave é publicada e fecha quando o placar da final é lançado. Contas criadas depois da abertura confirmam o celular por SMS; um voto por celular. Empate: vence quem tiver mais votos de atletas; depois, a melhor colocação na categoria. Persistindo o empate, o prêmio é dividido.
```

- [ ] **Step 1: Specs que falham**: `votingRulesText('Melhor jogador da competição')` igual ao texto acima; componente lista só categorias que não são qualify; feminina mostra a dica "Melhor jogadora da competição"; mista mostra campo de nome próprio; Salvar chama `saveTournamentVotingConfig` com o payload certo; categoria `closed`/`announced` aparece travada.
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar** (layout do O1; "Copiar texto para o regulamento" usa `navigator.clipboard` com aviso quando o navegador não deixa). **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): configurar a votação (O1)`

### Task 4: O2 acompanhar e O3 votação encerrada

**Files:**
- Create: `frontend/projects/organizer/src/app/painel/destaque/destaque-overview.component.ts` (+ html/scss) — O2
- Create: `frontend/projects/organizer/src/app/painel/destaque/destaque-category.component.ts` (+ html/scss) — O3
- Create: `frontend/projects/organizer/src/app/painel/destaque/destaque-view.ts` (puro: linha da tabela O2, rótulo de situação, KPIs)
- Create: `frontend/projects/organizer/src/app/painel/destaque/destaque-card.ts` (card PNG Stories/Feed com `share-canvas.ts`, molde de `podio-card.ts`)
- Test: `destaque-view.spec.ts`, `destaque-card.spec.ts`, `destaque-category.component.spec.ts`

**Interfaces:**
- Consumes: Task 1.
- Produces: `situationLabel(phase: VotingPhase): {text: string; tone: 'open' | 'hidden' | 'done' | 'wait'}` com os textos `ABERTA`, `PLACAR ESCONDIDO`, `ENCERRADA · FALTA ANUNCIAR`, `ANUNCIADA`, `AGUARDANDO A CHAVE`, `CANCELADA`; `overviewKpis(tallies, standings): {votes: number; athleteVoters: number; athleteTotal: number; publicVoters: number; newAccountsSms: number}` (soma de `newAccountVoters` dos tallies); `renderDestaqueCardPng(input, fmt: 'stories' | 'feed'): Promise<Blob | null>`.

- [ ] **Step 1: Specs que falham**: cada fase gera o rótulo acima; O2 mostra "Na frente agora" de `votingTallies` mesmo em `final_stretch`; O3 em `closed` mostra "Marcar como anunciado" (confirmação com `OgConfirmDialogComponent`) e chama `announceTournamentVoting`; em `announced` mostra "Anunciado às HH:mm" e não o botão; prêmio dividido lista os dois nomes e o selo; `renderDestaqueCardPng` devolve PNG 1080×1920 (stories) e 1080×1350 (feed). "Baixar QR code" e "Abrir no telão" (abre `/telao/{tid}?tela=votacao`) presentes no O2.
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar.** **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): acompanhar e encerrar no painel (O2, O3)`

### Task 5: Telão T1

**Files:**
- Create: `frontend/projects/organizer/src/app/painel/telao/telao-votacao.component.ts` (+ html/scss)
- Create: `frontend/projects/organizer/src/app/painel/telao/telao-votacao.ts` (puro: rotação de categorias)
- Modify: `frontend/projects/organizer/src/app/painel/telao/telao-screen.component.ts` (query `?tela=votacao` mostra só `og-telao-votacao`)
- Test: `telao-votacao.spec.ts`, `telao-votacao.component.spec.ts`

**Interfaces:**
- Produces: `telaoVotingCategory(nowMs: number, openCategoryIds: readonly string[], slotMs = 20000): string | null`.

- [ ] **Step 1: Specs que falham**: rotação a cada 20 s entre categorias `open`/`final_stretch`, na ordem da lista; nenhuma → `null` e a tela mostra "Nenhuma votação aberta agora"; em `open` mostra QR (`shareQrSvgDataUrl(votingLink(...))`), prêmio e top 3; em `final_stretch` mostra "Placar escondido · resultado na premiação" e nenhum %.
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar.** **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): telão da votação (T1)`

### Task 6: Transmissão C1 e overlay V1–V3

**Files:**
- Modify: `frontend/projects/organizer/src/app/painel/data/broadcast-control.ts` (ids `votingCall`, `votingWinner`; comandos `votingCallNowAt: number`, `votingWinnerNow: {categoryId: string; at: number} | null`)
- Modify: `frontend/projects/organizer/src/app/painel/transmissao/broadcast-graphics.ts` (grupo `votacao` = "Votação do destaque", depois de `partida`; `votingCall` 'chave+agora', `votingWinner` 'chave+agora'; `aparece` só com votação ligada no torneio)
- Modify: `frontend/projects/organizer/src/app/painel/transmissao/transmissao.component.ts` (+ html: lista por categoria do "Destaque eleito", botão travado até `announced`)
- Create: `frontend/projects/organizer/src/app/publico/overlay/overlay-voto.ts` (puro), `overlay-voto.component.ts` (V1/V2), `overlay-destaque.component.ts` (V3)
- Modify: `frontend/projects/organizer/src/app/publico/overlay/overlay-live.gateway.ts` (assina config e o standings da categoria da partida no ar)
- Modify: `frontend/projects/organizer/src/app/publico/overlay/overlay-page.component.ts` (ciclo com `doacaoCycle*` e os valores dos Global Constraints; `overlay-broadcast.ts` `overlayLayersOf`; `nextCommandStep` com os comandos novos)
- Test: `broadcast-control.spec.ts`, `broadcast-graphics.spec.ts`, `overlay-voto.spec.ts`, `overlay-broadcast.spec.ts`

**Interfaces:**
- Produces: `overlayVotoView(input: {config: VotingConfig | null; standings: VotingStandings | null; categoryId: string | null; athleteBaseUrl: string}): {mode: 'off' | 'open' | 'final_stretch'; categoryName: string; awardLabel: string; prizeText: string; link: string; leaders: {name: string; pct: number}[]}`; `overlayDestaqueView(standings: VotingStandings | null): {names: string[]; awardLabel: string; categoryName: string; prizeText: string; sharedPrize: boolean; pct: number | null} | null` (null fora de `announced`); `voteCornerShow(votoWants: boolean, doacaoShow: boolean): boolean` (= `votoWants && !doacaoShow`).

- [ ] **Step 1: Specs que falham**: `broadcastControlFromRaw` sem os campos novos → `votingCall`/`votingWinner` ligados e comandos zerados; grupo "Votação do destaque" só quando `aparece`; `overlayVotoView` → `off` para config ausente, categoria sem votação, fases `waiting`/`closed`/`announced`/`cancelled`; `open` com 3 líderes; `final_stretch` sem `leaders`; `overlayDestaqueView` → null antes de `announced`; `voteCornerShow(true, true)` → false; comando `votingWinnerNow` presente no primeiro snapshot não exibe (linha de base).
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar** (V1/V2 no canto superior direito, `fixed; top:32px; right:32px`, painel opaco; V3 faixa central inferior, 12 s no ar). **Step 4: Rodar e ver passar.** Depois: suíte do organizer inteira e `tsc --noEmit`.
- [ ] **Step 5: Commit** — `feat(votacao): votação na transmissão e no overlay`

## Release (Parte B)

Deploy do portal do organizador no DEV junto com a Parte A. Com `appConfig/tournamentVoting` desligada, o item "Destaque" não aparece e os gráficos não têm o que exibir.
