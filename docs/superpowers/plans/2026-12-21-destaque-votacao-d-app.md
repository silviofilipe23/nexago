# Votação do destaque · Parte D: app Flutter — plano

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Telas A1–A5, R1–R3 no app: card na página do torneio, votar, voto registrado, reta final, SMS, resultado, selo no perfil público e card para compartilhar.

**Architecture:** Feature nova `lib/features/tournament_voting/` em domain / application / infrastructure / presentation, no molde de `lib/features/prize_draw/`. Providers Riverpod escritos à mão; callable por `nexagoFunctions`. Uma rota filha `destaque/:categoryId` sob o torneio concentra A2–A5 e R1 por estado.

**Tech Stack:** Flutter, Riverpod, go_router, cloud_firestore, cloud_functions, share_plus.

**Spec:** `docs/superpowers/specs/2026-12-21-destaque-da-categoria-votacao-design.md` · **Depende de:** Parte A (seção "Dados", callables, erros e tipos de push).

## Global Constraints

- Callable sempre por `nexagoFunctions` (`lib/core/firebase/functions_region.dart`), nunca `FirebaseFunctions.instance`.
- Erros na tela por `friendlyErrorMessage(error, action: ...)`, com os textos de `details.reason` iguais aos da Parte C (`voting_closed`, `self_vote`, `teammate_vote`, `phone_taken`, `not_candidate`).
- Textos, estados e layout como no canvas aprovado (A1–A5, R1–R3); cores por `AppColors.brand` e `context.themeColors`; espaçamento `AppSpacing`.
- Candidatos vêm de `standings.candidates` (Parte A).
- `pending_phone` → `showPhoneVerificationSheet(context: context)`; com telefone confirmado, chama `castTournamentVote` de novo com o mesmo candidato.
- Card de compartilhar: 360×640 capturado a 3× (1080×1920, Stories) e 360×450 a 3× (1080×1350, Feed), por `captureBookingStoryPng` e `Share.shareXFiles`.
- Prêmio dividido: R1 e R3 mostram todos os nomes de `winners` e o selo "Prêmio dividido".
- Comandos (de `nexago_app/`): `flutter test <arquivo>`; `flutter analyze`; `dart format`.

## Review Focus

1. Torneio sem `tournamentVoting/{tid}` → página do torneio idêntica à de hoje (nenhum sliver vazio).
2. Push `tournament_voting_result` tocado com o app fechado → abre R1 da categoria certa.
3. Usuário fecha o sheet de SMS sem confirmar → voto continua pendente e a tela mostra A5 com "Seu voto em X está guardado".
4. Fase vira `final_stretch` com A3 aberta → % some ao vivo.
5. Perfil público de atleta sem prêmio → nenhum card de destaque e nenhum espaço vazio na aba de conquistas.

Cada linha tem teste na task dona (Tasks 2, 3, 4).

---

### Task 1: Domínio, dados e providers

**Files:**
- Create: `nexago_app/lib/features/tournament_voting/domain/tournament_voting.dart` (modelos imutáveis + `fromMap`)
- Create: `nexago_app/lib/features/tournament_voting/domain/tournament_voting_logic.dart` (puro)
- Create: `nexago_app/lib/features/tournament_voting/infrastructure/firestore_tournament_voting_repository.dart`
- Create: `nexago_app/lib/features/tournament_voting/infrastructure/callable_tournament_voting_service.dart`
- Create: `nexago_app/lib/features/tournament_voting/application/tournament_voting_providers.dart`
- Test: `nexago_app/test/features/tournament_voting/domain/tournament_voting_logic_test.dart`, `.../domain/tournament_voting_test.dart`

**Interfaces:**
- Produces:
  - `VotingConfig`, `VotingStandings`, `VotingCandidate`, `VotingBallot`, `VotingAward`, `enum VotingPhase {waiting, open, finalStretch, closed, announced, cancelled}` (`final_stretch` ↔ `finalStretch`; desconhecido → `waiting`)
  - `VotingScreenState votingScreenState({required VotingStandings? standings, required VotingBallot? myBallot})` com `enum VotingScreenState {unavailable, choose, voted, finalStretch, closedWaiting, result}` (mesma regra da Parte C, sem o estado de login: o app sempre tem sessão)
  - `CandidateRowState candidateRowState({required String viewerUid, required VotingCandidate candidate, required List<VotingCandidate> all})` → `enabled | self | teammate` (colega = mesmo `teamId`)
  - `String votingErrorText(String? reason)`
  - Providers: `votingConfigProvider` (`StreamProvider.autoDispose.family<VotingConfig?, String>`), `votingStandingsByCategoryProvider` (`family<Map<String, VotingStandings>, String>`), `votingStandingProvider` (`family<VotingStandings?, ({String tournamentId, String categoryId})>`), `myVotingBallotProvider` (mesma chave; `Stream.value(null)` sem uid), `athleteVotingAwardsProvider` (`FutureProvider.autoDispose.family<List<VotingAward>, String>`), `tournamentVotingServiceProvider`
  - `TournamentVotingService.castVote({required String tournamentId, required String categoryId, required String candidateUid}) → Future<CastVoteResult>` com `CastVoteResult {status: counted | pendingPhone, weight}`

- [ ] **Step 1: Testes que falham**: `fromMap` com doc completo e com campos ausentes; `votingScreenState` nos mesmos casos da Parte C (sem `login`); `candidateRowState`; `votingErrorText` dos cinco reasons e fallback.
- [ ] **Step 2: Rodar e ver falhar** — `flutter test test/features/tournament_voting/domain/`.
- [ ] **Step 3: Implementar** no molde de `prize_draw_providers.dart` e `firestore_prize_draw_repository.dart`.
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): domínio e dados da votação no app`

### Task 2: A1 na página do torneio e rota da votação

**Files:**
- Create: `nexago_app/lib/features/tournament_voting/presentation/widgets/tournament_voting_card.dart` (A1, com as outras categorias e a regra)
- Modify: `nexago_app/lib/features/tournaments/presentation/tournament_detail_page.dart` (sliver `TournamentVotingCard(tournamentId:)` depois de `PrizeDrawTournamentCard`, dentro de `SliverNexaContentWidth`)
- Modify: `nexago_app/lib/core/router/routes.dart` (`AppRoutes.tournamentVoting = '/torneios/:tournamentId/destaque/:categoryId'`, `AppRouteNames.tournamentVoting`)
- Modify: `nexago_app/lib/core/router/app_router.dart` (filho `destaque/:categoryId` do `GoRoute(path: AppRoutes.tournamentDetail)`, ~linha 2590)
- Modify: `nexago_app/lib/core/notifications/notification_navigation.dart` (`resolveNotificationRoute`: tipos `tournament_voting_result` e `tournament_voting_winner` → `/torneios/{tid}/destaque/{cat}`)
- Test: `test/features/tournament_voting/presentation/tournament_voting_card_test.dart`, `test/core/notifications/notification_navigation_tournament_voting_test.dart`

**Interfaces:**
- Consumes: Task 1.
- Produces: `TournamentVotingCard({required String tournamentId})`; rota nomeada `AppRouteNames.tournamentVoting` com `pathParameters: {'tournamentId', 'categoryId'}`.

- [ ] **Step 1: Testes que falham**: sem config → `SizedBox.shrink` (nenhum sliver visível); config com categoria `open` → "Votação aberta", "Seu voto vale 3" quando o usuário é candidato, top 3 e "Votar agora"; outras categorias com "Votar", "Você votou" ou "Em breve"; categoria `announced` mostra "Destaque eleito" com o(s) nome(s) e leva ao R1; só `cancelled`/`waiting` em todas → card oculto; toque em "Votar agora" navega para a rota nomeada; push dos dois tipos resolve a rota.
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar.** **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): card da votação na página do torneio`

### Task 3: Tela de votação (A2–A5, R1)

**Files:**
- Create: `nexago_app/lib/features/tournament_voting/presentation/tournament_voting_page.dart` (escolhe o corpo por `votingScreenState`)
- Create: `.../presentation/widgets/voting_choose_view.dart` (A2), `voting_registered_view.dart` (A3), `voting_final_stretch_view.dart` (A4), `voting_pending_phone_view.dart` (A5), `voting_result_view.dart` (R1)
- Create: `.../application/tournament_voting_actions.dart` (votar, tratar `pendingPhone`, erros por `friendlyErrorMessage`)
- Test: `test/features/tournament_voting/presentation/tournament_voting_page_test.dart`

**Interfaces:**
- Consumes: Tasks 1–2; `showPhoneVerificationSheet`.
- Produces: `TournamentVotingPage({required String tournamentId, required String categoryId})`.

- [ ] **Step 1: Testes que falham**: `choose` com banner "Vale 3" para candidato, busca filtrando nomes, "você"/"seu parceiro" desabilitados, botão "Confirmar voto em {nome}"; `pendingPhone` abre o sheet (fake) e, com telefone, chama `castVote` de novo; sheet fechado sem telefone → A5 com "Seu voto em {nome} está guardado e entra assim que o celular for confirmado."; `voted` com "Voto registrado", parcial, "Compartilhar link" (`nexaShareUri` com `https://atleta.nexago.com.br/votacao/{tid}/{cat}`) e "Trocar meu voto"; `finalStretch` sem % e com seleção mantida; `result` com vencedor(es), "Como ficou", "Seu voto foi em X e valeu N", "Como foi decidido" e "Ver o perfil do {primeiro nome}".
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar.** **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(votacao): votar no app`

### Task 4: Selo no perfil (R2) e card para compartilhar (R3)

**Files:**
- Modify: `nexago_app/lib/features/athlete/presentation/public_profile/widgets/public_profile_achievements_tab.dart` (card "Melhor jogador(a) da competição" antes dos pódios, um por prêmio; contador "destaque" no resumo)
- Create: `nexago_app/lib/features/tournament_voting/presentation/share/voting_share_card.dart` (Stories e Feed) e `voting_share_card_page.dart` (alternar Stories/Feed, "Compartilhar", "Salvar imagem")
- Modify: `routes.dart`/`app_router.dart` (filho `destaque/:categoryId/card`, aberto do R1 só para o vencedor)
- Test: `test/features/tournament_voting/presentation/voting_share_card_test.dart`, `test/features/athlete/public_profile_achievements_voting_test.dart`

**Interfaces:**
- Consumes: Task 1 (`athleteVotingAwardsProvider`).

- [ ] **Step 1: Testes que falham**: perfil sem prêmios → sem card de destaque; com 1 prêmio → título, "{torneio} · {categoria} · {ano}" e "Eleito por votação"; prêmio dividido → "Prêmio dividido"; card Stories renderiza 360×640 e Feed 360×450 com nome, categoria, "Eleito por votação" e a marca nexaGO; botão de card só aparece no R1 para quem está em `winners`.
- [ ] **Step 2: Rodar e ver falhar.** **Step 3: Implementar.** **Step 4: Rodar e ver passar.** Depois: `flutter analyze` sem avisos novos e a suíte de `test/features/tournament_voting/`.
- [ ] **Step 5: Commit** — `feat(votacao): selo no perfil e card do destaque`

## Release (Parte D) e ligar a votação

1. Corte de versão do app (pubspec + pbxproj) com as Partes A–D na `main`; envio às lojas.
2. Com o build live nas duas lojas: subir o `minBuildNumber` como sempre (`set-min-app-version.js`) se o dono quiser forçar.
3. Ligar a chave: `cd functions && node scripts/set-tournament-voting-flag.js --project volley-track-dev-4596c --enabled true --yes`. Só a partir daqui o organizador vê "Destaque" no painel.
