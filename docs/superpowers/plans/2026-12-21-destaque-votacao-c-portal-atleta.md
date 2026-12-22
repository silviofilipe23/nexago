# Votação do destaque · Parte C: portal do atleta — plano

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Votar pelo portal: link aberto do QR (W1), votar, voto registrado, reta final, SMS, resultado, selo no perfil público e chamada na página do torneio.

**Architecture:** Feature nova `votacao/` em `frontend/projects/athlete/src/app`, rota **pública** fora dos prefixos reivindicados pelos App Links (abre sempre no navegador, como `indicacao` e `ranking-escada`). Firestore e Functions só por `import()` dinâmico, no molde de `sorteios/data/raffle-api.ts`. Regras de tela em arquivo puro com spec.

**Tech Stack:** Angular (signals, standalone), Firebase JS SDK (dinâmico), Karma/Jasmine.

**Spec:** `docs/superpowers/specs/2026-12-21-destaque-da-categoria-votacao-design.md` · **Depende de:** Parte A (seção "Dados", callables e erros).

## Global Constraints

- Rotas: `votacao/:tournamentId` (escolher a categoria) e `votacao/:tournamentId/:categoryId` (votar/resultado). Sem guarda. **Não** adicionar `/votacao` ao `apple-app-site-association` nem ao manifest Android.
- Nada de Firestore/Functions no bundle inicial: tudo por `import()`.
- Textos e estados exatamente como no canvas aprovado (A2–A5, R1, R2, W1), em versão web.
- Sem login: mostra W1 (prêmio, parcial ou "Placar escondido", candidatos); "Entrar para votar" → `/entrar?redirect=<url>` e "Criar conta" → `/cadastro?redirect=<url>`, com `persistRedirectIntent`.
- `castTournamentVote` devolvendo `pending_phone` → abre `app-phone-verification`; ao confirmar, chama `castTournamentVote` de novo com o mesmo candidato.
- Mensagens de erro por `votingErrorMessage(error, fallback)`, mapeando os `details.reason` da Parte A: `voting_closed` "A votação já fechou.", `self_vote` "Não dá para votar em si mesmo.", `teammate_vote` "Não dá para votar no parceiro.", `phone_taken` "Este celular já votou nesta categoria.", `not_candidate` "Esse atleta não está mais na categoria.".
- Comandos (de `frontend/`): `npx ng test athlete --watch=false --include='projects/athlete/src/app/<path>.spec.ts'`; `npx tsc -p projects/athlete/tsconfig.app.json --noEmit`.

## Review Focus

1. Abrir o link de uma categoria sem votação ou de torneio inexistente → "Esta votação não está disponível", sem tela quebrada.
2. Voltar do login/cadastro → cai de novo na mesma categoria, não no `/painel`.
3. Atleta cujo voto anterior foi descartado (candidato saiu da categoria) → tela de votar, sem "seu voto".
4. Fase muda de `open` para `final_stretch` com a tela aberta → parcial some sem recarregar.
5. Prêmio dividido no resultado → todos os nomes, selo "Prêmio dividido".

Cada linha tem teste na task dona (Tasks 1 e 2).

---

### Task 1: Dados e regras de tela

**Files:**
- Create: `frontend/projects/athlete/src/app/votacao/data/voting-api.ts` (`VOTING_API` InjectionToken, molde de `raffle-api.ts`)
- Create: `frontend/projects/athlete/src/app/votacao/voting.logic.ts`
- Test: `frontend/projects/athlete/src/app/votacao/voting.logic.spec.ts`

**Interfaces:**
- Produces:
  - `VotingApi`: `watchConfig(tid, cb)`, `watchStandings(tid, cb: (byCat) => void)`, `watchStanding(tid, cat, cb)`, `watchMyBallot(tid, cat, uid, cb)`, `castVote(tid, cat, candidateUid): Promise<{status: 'counted' | 'pending_phone'; weight: 1 | 3}>`
  - Candidatos vêm de `standings.candidates` (Parte A): o W1 é sem login e `public_profiles` exige login.
  - `votingScreenState(input: {signedIn: boolean; standings: VotingStandings | null; myBallot: {candidateUid: string; weight: 1 | 3} | null; candidateUids: readonly string[]}): 'unavailable' | 'login' | 'choose' | 'voted' | 'final_stretch' | 'closed_waiting' | 'result'`
  - `votingErrorMessage(error: unknown, fallback: string): string`
  - `candidateRowState(viewerUid: string | null, viewerTeamMateUids: readonly string[], candidateUid: string): 'enabled' | 'self' | 'teammate'`

- [ ] **Step 1: Spec que falha**: `votingScreenState` → `unavailable` sem standings ou `waiting`/`cancelled`; `login` sem sessão em `open`; `choose` sem voto ou com voto em uid que não é mais candidato; `voted` com voto válido em `open`; `final_stretch`; `closed_waiting` em `closed`; `result` em `announced`. `votingErrorMessage` mapeia os cinco reasons. `candidateRowState` → `self`/`teammate`/`enabled`.
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar.** **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): dados e regras da votação no portal`

### Task 2: Telas públicas de votação

**Files:**
- Create: `frontend/projects/athlete/src/app/votacao/votacao.routes.ts`
- Create: `frontend/projects/athlete/src/app/votacao/votacao-torneio.component.ts` (+ html/scss) — lista de categorias com votação (equivalente ao card A1)
- Create: `frontend/projects/athlete/src/app/votacao/votacao-categoria.component.ts` (+ html/scss) — W1, A2, A3, A4, A5, R1 conforme `votingScreenState`
- Modify: `frontend/projects/athlete/src/app/app.routes.ts` (rota pública `votacao`, comentário igual ao de `indicacao` explicando por que fica fora dos prefixos reivindicados)
- Test: `votacao-categoria.component.spec.ts`, `app.routes.spec.ts` (se existir; senão no spec do componente)

**Interfaces:**
- Consumes: Task 1; `app-phone-verification` (`verified` output); `persistRedirectIntent`.

- [ ] **Step 1: Specs que falham**: sem sessão mostra "Entrar para votar" e "Criar conta" com `redirect` = URL atual; com sessão e `open` mostra a busca, os candidatos com barra de %, "você" e "seu parceiro" desabilitados e "Confirmar voto em {nome}"; `pending_phone` abre a verificação e, após `verified`, chama `castVote` de novo; `voted` mostra "Voto registrado", "Seu voto valeu {peso}", "Compartilhar link" (`navigator.share`, com cópia de link como alternativa) e "Trocar meu voto"; `final_stretch` mostra "Placar escondido" e mantém a escolha; `result` mostra vencedor(es), "Como ficou", "Seu voto foi em X e valeu N" e "Como foi decidido".
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar.** **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): votar pelo portal do atleta`

### Task 3: Chamada na página do torneio e selo no perfil público

**Files:**
- Create: `frontend/projects/athlete/src/app/votacao/votacao-chamada.component.ts` — card "Votação do destaque aberta" com link para `/votacao/:tid`
- Modify: a aba `visao-geral` do `TournamentShellComponent` (`tournaments/tournament-shell.component.ts` e o componente da visão geral): inserir `app-votacao-chamada` quando houver categoria `open`/`final_stretch`/`announced`
- Create: `frontend/projects/athlete/src/app/profile/voting-awards.ts` (lê `votingAwards` `where uid == && orderBy announcedAt desc`)
- Modify: `frontend/projects/athlete/src/app/profile/athlete-public-profile.component.{ts,html,scss}` — seção "Destaques" visível para qualquer visitante (fora do `@if (gamificationExtras())`)
- Test: `votacao-chamada.component.spec.ts`, `voting-awards.spec.ts`, `athlete-public-profile.component.spec.ts`

**Interfaces:**
- Produces: `awardTitle(award: VotingAwardDoc): string` → `"{awardLabel} · {tournamentName} · {categoryName} · {year}"`, com " · Prêmio dividido" quando `sharedPrize`.

- [ ] **Step 1: Specs que falham**: chamada oculta sem votação; visível com categoria aberta; perfil de outro atleta mostra "Destaques" com o selo e "Eleito por votação"; sem prêmios, seção oculta; `awardTitle` com e sem prêmio dividido.
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar.** **Step 4: Rodar e ver passar.** Depois: suíte do athlete inteira e `tsc --noEmit`.
- [ ] **Step 5: Commit** — `feat(votacao): chamada no torneio e selo no perfil público`

## Release (Parte C)

Deploy do portal do atleta no DEV junto com A e B. Sem votação ligada, as rotas respondem "Esta votação não está disponível".
