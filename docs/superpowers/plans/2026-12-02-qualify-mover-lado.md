# Mover dupla entre principal e qualify — plano

**Spec:** `docs/superpowers/specs/2026-12-02-qualify-mover-lado-design.md`

## Task 1 — regra pura (`functions/src/qualify-side-move.ts`)
- `qualifySideMoveTarget(tournament, registration)` → `{fromCategoryId, toCategoryId, toSide}`
  ou `{reason, message}` (sem vínculo, promovida, fila de espera, chave publicada).
- `qualifySideCapacityBlock(capacity, occupied)` → bloqueio "lotado" ou `null`.
- `qualifySideTeamPatch({team, tournamentId, fromKeys, toCategoryId})` → patch ou `null`.
- Teste: `functions/src/qualify-side-move.test.ts` (node:test).

## Task 2 — callable (`functions/src/organizer-qualify-side-move.ts`)
- `organizerMoveQualifySide({registrationId})`: auth, `assertCanManageTournament`, valida fora,
  cancela PIX aberto, transação revalida (ocupação do destino) e grava inscrição + equipe;
  `pixPending` aberto vira `cancelled` antes; push best-effort. Exportar em `index.ts`.
- Teste de emulador: `functions/test/qualify-side-move.callables.test.mjs`.

## Task 3 — painel
- `inscriptions-repository.ts`: mapear `paidAmount` (reais).
- `inscricoes/qualify-side-move.ts` (puro): destino da linha e texto da confirmação com a
  diferença de taxa; spec Karma.
- `InscricaoRow.qualifyMove`, ação `qualify-move`, botão na gaveta, `moveQualifySide` no
  `organizer-ops.service.ts`, confirmação no `inscricoes.component.ts`.

## Task 4 — verificação
`npm test` em functions (unit), `npm run test:callables` (só o arquivo novo + qualify),
Karma dos specs novos, `ng build organizer`.
