# Torneio com qualify

01/12/2026. Qualify = pré-etapa de uma categoria: as equipes jogam por um número fixo de
vagas na chave principal, onde encontram quem entrou direto. A regra já estava descrita em
`docs/business-rules/playin.md`; nada a implementava.

Começa pelo servidor e pelo portal do organizador. Portal do atleta e páginas públicas
recebem só o ajuste de rótulo. O app Flutter fica para depois (ver "Leitores antigos").

## Decisões do dono

1. **Qualify é uma categoria irmã ligada à principal**, não uma fase dentro da mesma
   categoria.

## Decisões minhas (trocáveis; o dono ainda não opinou)

2. **Entrada direta continua como hoje:** inscrição aberta na principal até lotar as vagas
   diretas. Quem quiser entrada só por convite usa o que já existe (torneio por link, passe
   de vaga). Alternativa: principal fechada por padrão quando há qualify.
3. **Classificado não paga de novo.** Pagou a taxa do qualify; a inscrição na principal
   nasce quitada. Alternativa: cobrar a diferença (exige fluxo de cobrança novo).
4. **Quem cai no qualify não pontua** em liga nem no ranking global. O rating (Elo) conta,
   porque são partidas de verdade. Alternativa: faixa de pontos `qualify`.
5. **A chave principal é sorteada depois do qualify.** Publicar a principal antes, com vagas
   "Q1…QN", fica fora.
6. **Formato do qualify: só eliminatória.** Qualify em grupos fica fora.

## Abordagens

| Caminho | Por que sim / por que não |
|---|---|
| **Categoria irmã** (escolhida) | Para app e portais já publicados o qualify é só mais uma categoria: inscrição, pagamento, chave e jogos funcionam sem atualização. Custa um passo de promoção e exceções em encerramento e ranking. |
| Fase na mesma categoria | Bate em "uma chave por categoria": o gerador apaga todas as partidas da categoria, `categoryOps` guarda um `bracketStatus` só, a numeração das partidas é por categoria, e todo leitor deduz fase de `matchType`/`round`/`poolId`. Builds antigos misturariam as duas fases na mesma chave. |
| Torneio separado | Duplica página, pagamento e comunicação para o que é um evento só. |

## Modelo

O vínculo fica num mapa no **topo do documento do torneio**, fora de `categories[]`:

```
tournaments/{id}
  qualify: {
    <id da categoria de qualify>: {
      mainCategoryId: <id da principal>,
      spots: N,            // vagas na chave principal
      directSpots: D       // vagas diretas da principal
    }
  }

categories[]  (categoria de qualify: uma categoria comum)
  bracketFormat: "qualify_knockout"
  maxTeams / spotsTotal / spots: teto de inscritos NO QUALIFY
  entryFee / entryFeeCents: taxa do qualify
  genderType, disputeType, teamSize, level, minLevel, bestOf…: copiados da principal
  categoryName: "<nome da principal> · Qualify"
```

- **Por que fora de `categories[]`:** o wizard do app já publicado remonta cada categoria
  do rascunho, sem repassar chave desconhecida, e regrava o array inteiro
  (`nexago_app/lib/features/organizer/data/tournament_create_mapper.dart:70, 471-545`).
  Uma edição pelo app apagaria o vínculo, e a partir daí o qualify viraria categoria comum
  (sem trava, pontuando, torneio sem fechar). O app grava com `update`, então campo de topo
  que ele não conhece sobrevive.
- O vínculo só vale se as duas categorias existem em `categories[]`. Vínculo órfão é
  ignorado e o painel oferece limpar.
- **`maxTeams` da principal = `directSpots` + classificados já promovidos.** Começa igual a
  `directSpots`; sobe uma a uma na promoção. Assim cliente antigo não oferece vaga
  reservada. O número de vagas diretas é sempre lido de `directSpots`, nunca deduzido do
  teto.
- Vaga direta que sobrar continua aberta para inscrição, pelas regras de hoje, até a chave
  principal ser publicada.
- Uma principal tem no máximo um qualify. Qualify não tem qualify.
- `N ≥ 1`. O teto do qualify precisa ser maior que N.
- Partidas do qualify levam `qualify: true` (gravado só por Cloud Function; as rules já
  restringem criação de partida a admin).

## Chave do qualify (`qualify_knockout`)

Construtor novo, puro, ao lado dos outros em `functions/src/category-bracket-builders.ts`.

- T equipes pagas, N vagas. São **N seções**, cada uma uma eliminatória simples de tamanho
  `2^k`, com o menor `k ≥ 1` tal que `N · 2^k ≥ T`. O vencedor de cada seção se classifica.
- Seeds distribuídos em serpentina entre as seções; dentro da seção, `standardSeedSlots`.
  Folgas caem nos melhores seeds, uma por partida no máximo.
- `matchType: "knockout"`, `round` de 1 a k, `matchNumber` contínuo, `winnerAdvance` dentro
  da seção. **Sem `Final` e sem `Third Place`:** uma `Final` concluída encerraria a
  categoria com campeão.
- A última rodada tem N partidas **sem `winnerAdvance`**. O avanço legado (`round + 1`,
  `ceil(matchNumber / 2)`) não pode rodar para partida com `qualify: true`.
- `T ≤ N`: não há o que disputar. O gerador recusa (`qualify_not_needed`) e o painel oferece
  "classificar todos" — a promoção roda direto sobre os inscritos pagos.
- Entra por `generateCategoryBracket` como os outros formatos (mesma lista de pagos, mesma
  regra de `seeds`, mesma trava de regeneração). Sorteio ao vivo (`drawSessions`) não cobre
  qualify nesta versão.

## Promoção

Função pura de planejamento + aplicação em transação, num módulo novo
(`functions/src/qualify-promotion.ts`). Dois gatilhos, a mesma função:

- o trigger de partida concluída, quando a categoria é de qualify e todas as partidas da
  última rodada têm vencedor;
- callable `organizerPromoteQualifiers` (refazer à mão; e o caso `T ≤ N`).

Para cada vencedor da última rodada:

1. **Equipe:** documento novo em `teams` com o mesmo elenco e `categoryId` da principal.
   Mantém o invariante "um teamId = uma chave" (`functions/src/tournament-pair-team.ts`),
   igual a uma dupla inscrita em duas categorias do mesmo torneio.
2. **Inscrição na principal:** `isPaid: true`, `paidAmount: 0`, `waitlist: false`,
   `createdVia: "qualify"`, `qualifiedFrom: { categoryId, inscriptionId, teamId }`.
   Id determinístico derivado da inscrição do qualify: rodar duas vezes não duplica.
3. **Teto da principal = `directSpots` + promovidos**, na mesma transação. Precisa de um
   planejador novo exportado em `functions/src/tournament-category-capacity.ts`: o
   `planCategoryCapacityExpansion` de hoje devolve `null` quando a categoria não está
   lotada, e `writeCapacity` é privado.

Ao final: `categoryOps[qualify].bracketStatus = "completed"`, sem `championTeamId`, e push
aos classificados.

**A promoção é uma sincronização, não um evento.** O alvo é sempre "os vencedores da
última rodada, se todas as partidas dela estão decididas; senão, ninguém". Toda vez que
roda, ela compara o alvo com as inscrições `createdVia: "qualify"` da principal:

- **Principal sem chave publicada:** cria as que faltam e remove as que sobram (inscrição,
  equipe e a vaga no teto). Cobre placar corrigido, W.O. revertido na última rodada e
  chave do qualify regenerada com `force`. Se a última rodada deixa de estar decidida, o
  qualify volta para `published` e a trava do sorteio da principal volta junto.
- **Principal com chave publicada:** nada é mexido. Grava
  `categoryOps[qualify].qualifyDrift` e o painel avisa o organizador, no espírito do
  `qualifierDrift` dos grupos. Regenerar a chave do qualify nesse estado é recusado
  (`main_bracket_published`).

A reversão de W.O. (`functions/src/match-walkover-revert.ts`) hoje só reabre
`bracketStatus` para `Final`; para partida de qualify quem reabre é a sincronização.

**Inscrição promovida que sai.**
- `organizerRemoveFromCategory`: remove e **desce o teto em 1**
  (`planCategoryCapacityShrink`), para a vaga não ficar aberta a qualquer um. Não há
  estorno automático: o valor pago está na inscrição do qualify, e é lá que o organizador
  reverte o pagamento se quiser devolver.
- `organizerRevertRegistrationPayment` não se aplica à inscrição promovida (recusa).
- O atleta não cancela sozinho uma inscrição promovida; vai pelo pedido ao organizador.

Substituto de classificado que desistiu: vaga extra, como hoje. Sem "lucky loser"
automático.

## Travas no servidor

- **Sorteio da principal:** `runGenerateCategoryBracket` e `createDrawSession` recusam
  (`qualify_pending`) enquanto existir vínculo válido apontando para ela e o
  `bracketStatus` do qualify for diferente de `completed`. Sem exceção: qualify sem
  inscritos se resolve desligando o qualify no wizard; com 1 a N inscritos, com
  "classificar todos".
- **Inscrição cruzada:** atleta com inscrição ativa na principal não se inscreve no qualify
  dela, e o contrário. Entra nos guards de `functions/src/tournament-registration-guards.ts`.
- **Encerramento:** `allCategoryFinalsComplete` ignora categorias de qualify. Sem isso o
  torneio nunca fecha, porque o qualify não tem `Final`.
- **Ranking:** `tryAwardLeagueStagePointsForMatch` (`functions/src/league-ranking.ts`, que
  também cobre `tryAwardGroupsPlacements`) e `tryAwardGlobalRankingForMatch`
  (`functions/src/tournament-ranking.ts`) saem cedo para categoria de qualify. Sem isso, a
  última rodada de `knockout` seria lida como semifinal e daria pontos de 3º lugar.
- **Palpite de campeão:** não existe para categoria de qualify.

Um helper só decide "esta categoria é qualify?" (existe vínculo válido em
`tournament.qualify[categoryId]`), usado por todos os pontos acima.

## Portal do organizador

**Wizard (`criar-torneio.component.ts`, construtor de categoria).** Card novo "Qualify"
abaixo do card "Formato":

```
[x] Esta categoria tem qualify
    Vagas diretas na chave principal   [ 12 ]   (é o campo "Vagas" de hoje)
    Vagas via qualify                  [  4 ]
    Limite de inscritos no qualify     [ 16 ]
    Taxa do qualify                    [ R$ 60,00 ]
    Início do qualify                  [ data/hora ]
    → Chave principal com até 16 equipes
```

- No rascunho o qualify é um campo da categoria principal
  (`TournamentCategoryDraft.qualify`), não uma categoria solta na lista. O mapper grava
  **duas** entradas em `categories[]` mais o mapa `qualify`, e na leitura dobra a entrada
  de qualify de volta para dentro da principal. "Vagas diretas" lê e grava `directSpots`;
  o `maxTeams` da principal é gravado como `directSpots` + promovidos.
- Validações: `diretas + N` dentro dos tamanhos da dupla eliminatória (4–27 ou 32) quando a
  principal é DE; N e teto travados depois que a chave do qualify é publicada; desligar o
  qualify é bloqueado se ele já tem inscrição.
- Disponível só quando a principal é grupos + mata-mata, eliminatória simples ou dupla.
  King of the Court fica fora.

**Lista de categorias do evento.** O qualify aparece aninhado sob a principal, com etiqueta
"Qualify" e "N vagas na chave principal".

**Telas da categoria de qualify.** As mesmas rotas de hoje (`duplas`, `seeds`, `chave`,
`jogos`, `agendamento`).
- `seeds`: formato fixo "Qualify"; prévia mostra seções, rodadas e folgas.
- `chave`: uma coluna por rodada, última coluna "Classificados". Rótulo das partidas:
  "Qualify · Rodada N".
- Sem pódio. No lugar, a lista de classificados e o botão "Classificar" (chama
  `organizerPromoteQualifiers`) quando a promoção automática não rodou.

**Telas da principal.**
- `duplas`: enquanto o qualify não termina, aviso "Aguardando N classificados do qualify";
  KPI de vagas como "12 diretas + 4 via qualify". Promovidos com selo "via qualify".
- "Sortear chave" desabilitado com o motivo, espelhando a trava do servidor.
- `seeds`: classificados entram no fim da ordem (comportamento atual para quem não está em
  `seeds`); o organizador reordena.

## Leitores antigos e outros portais

- **Portal do atleta, páginas públicas, Live Activity:** rótulo "Qualify · Rodada N" para
  partidas de categoria de qualify. Hoje o rótulo sai da distância até a última rodada (ou
  da contagem de jogos) e a rodada decisiva do qualify viraria "Final"/"Quartas".
- **App já publicado:** vê o qualify como categoria comum de eliminatória simples. Inscreve,
  paga e mostra a chave. Rótulo de rodada pode sair errado até a atualização do app.
- **Cards de descoberta** somam vagas e pegam a menor taxa entre categorias; o qualify
  entra na conta. Aceito: a taxa do qualify é mesmo o menor preço de entrada.

## Riscos a verificar no plano

- Editar o torneio pelo app antigo preserva o vínculo, mas pode mexer nas duas categorias:
  o `maxTeams` da principal volta do rascunho do app (mesmo valor, salvo se o organizador
  mudar), e o app pode excluir a categoria de qualify. Vínculo órfão já é tratado; conferir
  se a exclusão de categoria com inscritos é barrada no app.
- `categoryId` legado gravado como nome da categoria: todo casamento passa por
  `findCategoryIndex`.

## Ordem de entrega

1. Servidor: helper de qualify, construtor, promoção, travas, exceções de encerramento e
   ranking. Testes de função pura para construtor e plano de promoção; teste do trigger.
2. Portal do organizador: modelo, mapper (ida e volta), wizard, lista, telas do qualify e
   da principal.
3. Rótulos no portal do atleta, páginas públicas e Live Activity.
4. App Flutter: depois, em desenho próprio.

## Fora

- Chave principal publicada antes do qualify, com vagas "Q1…QN".
- Qualify em grupos ou King of the Court.
- Sorteio ao vivo do qualify.
- Cobrança de diferença de taxa; pontos de ranking para eliminados no qualify.
- "Lucky loser" automático.
- Vagas de final de liga (`grandFinalSpots`) alimentadas por etapas.
