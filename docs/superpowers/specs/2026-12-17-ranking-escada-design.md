# Ranking Escada: lista única, grupos de 4 e sobe e desce por rodada

**Data:** 2026-12-17 · **Status:** aprovada. Os pontos P1 a P5 e as decisões marcadas
"trocável" seguem as propostas do documento de dúvidas enviado ao organizador; a Fase 1
está em implementação (núcleo e backend primeiro).

## Por quê

Um organizador de padel regional roda o ranking da temporada 2026 (de 01/02 a
dezembro) inteiro pelo WhatsApp e por uma planilha: inscrição por mensagem, resultado no grupo, lista
atualizada à mão, cobrança num Pix de pessoa física. São mais de 100 jogadores e
uma rodada nova a cada 21 dias, e um único resultado atrasado trava a chave de
todo mundo.

O nexaGO não consegue rodar esse evento hoje:

- A **liga** é um circuito de etapas. Cada etapa é um torneio, e os pontos saem
  da colocação (`league-ranking.ts`). Não existe lista que sobe e desce.
- O **torneio** parte de dupla fixa. Toda partida tem `teamAId`/`teamBId`, e aqui
  o parceiro muda a cada jogo.
- Quem marca o jogo, quando e onde é **o próprio grupo**, não o organizador. O
  nexaGO não tem prazo de agendamento nem W.O. automático por falta de
  agendamento.

O formato não é exclusivo do padel. O mesmo regulamento serve para beach tennis
e tênis, e há outros rankings de clube no mesmo modelo.

## O formato, em uma página

- **Lista única por divisão** (ex.: Masculino e Feminino), ordenada da posição 1
  em diante. A ordem inicial vem do ano anterior.
- **Categoria é uma etiqueta** ao lado do nome (A, B, C). Ela não separa a lista:
  jogadores de categorias diferentes caem no mesmo grupo.
- **Rodada de 21 dias**, de segunda a domingo da 3ª semana. No início, a lista é
  cortada em **grupos de 4** pela posição (1–4, 5–8…).
- **Três jogos de duplas por grupo, com parceiro girando**, de modo que cada um
  joga uma vez com cada outro.
- **Classificação individual no grupo** e **sobe e desce**: o 1º sobe 2 grupos, o
  2º sobe 1, o 3º desce 1 e o 4º desce 2.
- **O grupo marca o próprio jogo**, em qualquer dia, hora e lugar. Prazo vencido
  vira W.O.

## Escopo

### Fase 1 (esta spec)

1. Ranking Escada como tipo novo de competição: temporada, divisões e lista
   ordenada de atletas com posição, categoria e status.
2. Geração da rodada: grupos e jogos com o rodízio fixo.
3. Placar lançado pelos atletas, com confirmação e correção pelo organizador.
4. Sobe e desce automático no fechamento da rodada.
5. Página pública do ranking, que substitui a planilha.
6. Agendamento mínimo no app (propor, aceitar, fixar a data) e W.O. automático
   pelos prazos.

O agendamento mínimo do item 6 entra na Fase 1 porque o W.O. automático depende
dele: sem a proposta e o aceite registrados no app, o servidor não tem como saber
quem descumpriu o prazo.

### Etapas seguintes (fora desta spec, registradas para não se perderem)

- **Fase 2: coringa.** A partir do 8º dia, um atleta de fora entra no lugar de
  quem levou W.O., ou de quem está machucado ("Departamento Médico", liberado a
  qualquer momento). O coringa joga e não pontua. Com o coringa, o grupo com um
  W.O. passa a ser jogado, em vez de virar "grupo não jogado" (ver Fase 1, W.O.).
  Há também a regra de "mais de dois W.O. no mesmo grupo": o 1º e o 2º chamam
  2 coringas.
- **Fase 3: inscrição paga em parcelas.** Duas cobranças Pix/cartão (Asaas) com
  vencimento por atleta. A parcela vencida tira o atleta do ranking. A taxa da
  Nexa depende do ponto pendente P3.
- **Fase 4: finais da temporada.** Os 4 melhores de cada categoria pela posição
  na lista geral viram um torneio comum do nexaGO, com campeão por categoria.
- **Marcar o jogo com reserva de quadra.** O grupo reserva a quadra pelo app
  (`arenaBookings` + `bookingInvites`, até 4 jogadores) e divide o valor
  (`arena-booking-split.ts`). Isso liga o ranking à receita de reservas.
- **Depois:** card de compartilhar do grupo e da rodada, gestão pelo app do
  organizador, reabrir rodada fechada, o grupo na Agenda do atleta e o rating
  (se P1 mudar).

## Regras do formato (Fase 1)

### Lista, posições e categorias

- Uma temporada (`ladder`) tem uma ou mais **divisões**. Cada divisão tem lista,
  grupos e categorias próprios, e todas seguem o mesmo calendário de rodadas.
- A posição é um inteiro de 1 a N, sem buracos. Quem sai (exclusão ou
  desistência) é retirado e a lista sobe: "em seu lugar subirá o próximo
  ranqueado".
- **Categorias** são uma lista ordenada por divisão, da mais forte para a mais
  fraca (ex.: `['A','B','C']`). Cada atleta tem uma categoria.
- **Promoção automática de categoria:** quem termina a rodada alocado no
  **Grupo 1** e tem categoria abaixo da primeira passa para a primeira ("Jogador
  da B ou C que chegar ao Grupo A vira A"). O regulamento não fala de outras
  promoções, nem de rebaixamento de categoria. Na Fase 1 não há nenhum dos dois
  automático, e o organizador troca a categoria à mão.
- **Lista inicial:** o organizador importa a ordem do ano anterior. Novatos da
  abertura entram **no fim do bloco da categoria deles**: "na rodada inicial…
  novos jogadores entram embaixo da última posição de sua categoria".
- **Novato no meio da temporada:** entra **no fim da lista** na próxima rodada
  gerada depois da inscrição dele.

### Calendário da rodada

- `roundDurationDays` (padrão 21). A rodada começa às 00:00 de segunda-feira e
  termina às 23:59 do domingo do 21º dia, no fuso do ranking (padrão
  `America/Sao_Paulo`).
- **Janela de apuração:** até as 12:00 da segunda seguinte, para o placar de
  quem jogou no domingo. Nesse horário a rodada **fecha sozinha** e a próxima é
  publicada. O organizador pode fechar antes, e um aviso no domingo à noite lista
  os grupos pendentes.
- Uma temporada de fevereiro a dezembro tem cerca de 15 rodadas.

### Grupos e rodízio

Grupo de 4, com p1 a p4 na ordem da lista:

| Jogo | Lado A  | Lado B  |
|------|---------|---------|
| 1    | p1 + p4 | p2 + p3 |
| 2    | p1 + p2 | p3 + p4 |
| 3    | p1 + p3 | p2 + p4 |

Grupo de 5: ver o ponto pendente P2. A recomendação é um rodízio de 5 jogos em
que cada um folga uma vez e joga uma vez com cada outro (jogo k, com k de 1 a 5,
deixa p(k) de fora):

| Jogo | Folga | Lado A  | Lado B  |
|------|-------|---------|---------|
| 1    | p1    | p2 + p5 | p3 + p4 |
| 2    | p2    | p3 + p1 | p4 + p5 |
| 3    | p3    | p4 + p2 | p5 + p1 |
| 4    | p4    | p5 + p3 | p1 + p2 |
| 5    | p5    | p1 + p4 | p2 + p3 |

O **responsável pelo agendamento** é o último do grupo (p4, ou p5). O **mais bem
ranqueado** (p1) desempata a data quando não há consenso.

### Placar

- Cada jogo usa o `scoringProfile` do esporte no catálogo, com `bestOf`
  sobrescrito pelo ranking. No padel, o perfil do catálogo (`sets_games`, 6 games,
  `noAd`, tie-break até 7 no 6×6, vence por 2 games) com `bestOf: 1` reproduz o
  regulamento: set único até 6 games, 40 iguais sem vantagem, 5×5 vai a 7 e 6×6
  vai ao tie-break até 7. A validação é a de `validateScoreSets`
  (`functions/src/sports/scoring.ts`).
- **Set interrompido** (acabou o horário da quadra): o jogo pode ser lançado com
  `interrupted: true` e o placar parcial. A validação de set completo é pulada.
  Vence quem fez mais games, e o empate (ex.: 3×3) não dá vitória a ninguém. Os
  games contam no saldo: "contam os games jogados até a interrupção".

### Classificação do grupo

Por atleta, somando os jogos do grupo:

1. Mais vitórias.
2. Maior saldo de games.
3. **Desempate lançado no app:** jogo de simples, tie-break até 7 ou sorteio,
   como os empatados combinarem. Qualquer um dos empatados registra quem ficou na
   frente.
4. Sem desempate registrado até o fechamento: fica na frente quem tinha a melhor
   posição no início da rodada. *(Decisão minha, trocável.)*

O organizador pode **impor a ordem final do grupo** até o fechamento. Isso cobre
o acordo entre os jogadores do item 10.2 (o machucado fica em 4º) e os casos
omissos do item 13.

### Sobe e desce

No fechamento, cada atleta classificado recebe um **grupo-alvo** = grupo atual +
deslocamento, limitado ao 1º e ao último grupo:

| Colocação no grupo de 4 | 1º | 2º | 3º | 4º |
|---|---|---|---|---|
| Deslocamento | −2 | −1 | +1 | +2 |

(No grupo de 5: −2, −1, 0, +1, +2.)

A **nova lista** é montada assim:

1. Ordena todos por **(grupo-alvo, colocação no grupo, grupo de origem)**.
2. Retira os excluídos e quem desistiu.
3. Anexa os novatos no fim, na ordem de inscrição.
4. Corta em grupos pelo tamanho (4, ou a regra de P2).
5. Dentro de cada grupo novo, ordena por **(grupo de origem, colocação)**, ou
   seja, quem veio de grupo mais alto fica na frente. A posição geral é a
   concatenação dos grupos.

Esse corte reproduz a tabela do regulamento sem regra especial. No topo, o Grupo
1 recebe 5 candidatos (1º e 2º do 1, 1º e 2º do 2, 1º do 3). Como a colocação
ordena antes da origem, o 2º do Grupo 2 é quem sobra e fica no 2 ("o segundo
colocado permanece no Grupo B"). O Grupo 1 fica com 1º e 2º do 1 e os primeiros
do 2 e do 3, e o 3º e o 4º do 1 descem 1 e 2 grupos, como na tabela. No fim da
lista acontece o espelho, que o regulamento não descreve: o 3º do penúltimo
grupo fica onde está, em vez de cair. Os casos da tabela do regulamento (Grupos
A a D) entram como vetor de teste.

### W.O. e prazos (automáticos)

Dia 1 = segunda-feira de início, no fuso do ranking. Um sweeper agendado
(`onSchedule`, padrão de `friendly-match-sweepers.ts`) aplica os prazos de forma
idempotente.

| Quando | O que o servidor faz |
|---|---|
| Dia 1 | Publica a rodada. Push para cada atleta com o grupo, os adversários e quem é o responsável. |
| Dia 3 | Lembrete ao responsável que ainda não propôs data. |
| Fim do dia 5 | Responsável sem nenhuma proposta registrada leva **W.O.** |
| Fim do dia 7 | Quem não respondeu a nenhuma proposta (sem aceite, recusa ou contraproposta) leva **W.O.** *(interpretação do item 9; ver P4)* |
| Do dia 6 ao 7 | Sem consenso, p1 pode **fixar** uma das datas propostas ("prevalece a data do atleta com maior ranking"). |
| Início do dia 8 | Sem data fechada nem fixada, o servidor fixa a proposta com mais aceites (empate: a aceita pelo mais bem ranqueado, depois a mais cedo). Quem recusou a data fixada leva **W.O.** |
| Fechamento | Grupo com data e sem placar fica **não jogado** e todos permanecem no grupo. Não conta W.O., porque não dá para saber de quem foi a falha. O organizador é avisado antes. |

**Efeito do W.O. na Fase 1 (sem coringa):** um único W.O. inviabiliza o grupo,
porque todo jogo tem os 4. O grupo vira **não jogado**: quem levou W.O. desce 2,
o mesmo que um 4º lugar ("sendo estes rebaixados"; o regulamento não diz
quantos grupos), e os presentes **permanecem** (deslocamento 0), na ordem de
entrada. Na Fase 2 o coringa substitui isso pelos jogos de verdade.

- **3 W.O. seguidos** (`consecutiveWalkovers`) excluem o atleta do ranking, com
  push para ele e para o organizador. O contador zera quando ele joga uma rodada.
- **W.O. no meio do confronto** (lesão ou abandono): o organizador zera os jogos
  do atleta e impõe a ordem do grupo. Na Fase 1 é manual.
- O organizador pode **anular um W.O.** até o fechamento.

### Lançar o placar

- Qualquer um dos 4 lança os 3 jogos de uma vez, depois da data marcada. Os
  outros recebem push e têm **24 h para contestar** (ou até o fechamento, o que
  vier antes). Sem contestação, o placar fica confirmado.
- **Contestação** vai para o organizador, que confirma ou corrige. Contestação
  sem resposta no fechamento: vale o placar lançado e o grupo fica marcado
  `closedWithDispute`. *(Decisão minha, trocável; o motivo é não travar a rodada
  de 100+ atletas.)*
- O organizador edita qualquer placar até o fechamento. Depois do fechamento não
  há edição na Fase 1.

## Modelo de dados

Tudo em **coleções novas**, escritas **só por Cloud Functions** (callables e
sweeper). O cliente só lê.

O jogo do ranking **não vai para `artifacts/{appId}/public/data/matches`**. Oito
triggers escutam essa coleção: rating, ranking global, gamificação, palpites,
Live Activity, seguir partida, avanço de chave e qualify. Todos assumem
torneio e dupla fixa. Coleção própria isola o formato e já entrega a
recomendação de P1 sem nenhum código.

```
ladders/{ladderId}
  managerId, name, sport, seasonYear, timezone
  status: draft | open | running | closed | cancelled
  divisions: [{id, label, gender, categories: ['A','B','C']}]
  roundDurationDays (21), firstRoundStartsOn (segunda), currentRound
  scoringProfile (do catálogo, bestOf sobrescrito)
  groupSizePolicy (P2), entryFee (informativo na Fase 1)

ladders/{ladderId}/entries/{athleteId}
  divisionId, position, category
  status: invited | active | excluded | withdrawn
  consecutiveWalkovers, joinedAt, startsAtRound
  paidManually (bool: o organizador marca, sem cobrança no app na Fase 1)
  history: [{round, group, place, delta, position, walkover}]   (≤ ~15 itens/ano)

ladders/{ladderId}/rounds/{roundNumber}
  startsAt, endsAt, closesAt, status: open | closed
  orderSnapshot: {divisionId: [athleteId…]}   (lista no início, para o histórico)

ladders/{ladderId}/groups/{round}_{divisionId}_{index}
  round, divisionId, index, athleteIds (p1..pN)
  schedule: {proposals: [{id, by, startsAt, place, answers: {uid: yes|no}}],
             fixed: {proposalId, by: athlete|p1|server}, deadlines…}
  games: [{sideA: [uid,uid], sideB: [uid,uid], sets, interrupted, winner}]
  result: {status: none|reported|confirmed|contested, reportedBy, reportedAt}
  walkovers: {uid: reason}, tiebreak: [uid…], manualOrder: [uid…]
  standings (calculado no fechamento), closedWithDispute
```

- **Telefone não entra nesses docs.** O "chamar no WhatsApp" do grupo usa uma
  callable que devolve o contato só para quem é do grupo e para o organizador,
  como no contato do atleta na gaveta do organizador.
- **Rules:** `ladders` e as subcoleções têm leitura pública (é o ranking aberto) e
  escrita negada ao cliente. O gestor é `managerId`, como em `leagues`, mais os
  admins.

### Callables (Fase 1)

| Callable | Quem chama |
|---|---|
| `ladderCreate` / `ladderUpdate` (só em rascunho) | organizador |
| `ladderImportEntries` (ordem inicial e categoria; cada atleta pela conta nexaGO) | organizador |
| `ladderJoin` (aceitar convite / se inscrever pelo link) | atleta |
| `ladderSetCategory`, `ladderRemoveEntry`, `ladderMarkPaid` | organizador |
| `ladderProposeDate`, `ladderAnswerProposal`, `ladderFixDate` | atleta do grupo |
| `ladderReportResult`, `ladderContestResult`, `ladderReportTiebreak` | atleta do grupo |
| `ladderOrganizerSetResult`, `ladderSetManualOrder`, `ladderSetWalkover` / anular | organizador |
| `ladderCloseRound` (fecha e gera a próxima; também roda no sweeper) | organizador / servidor |
| `ladderGroupContacts` | atleta do grupo / organizador |

O núcleo (rodízio, classificação, sobe e desce, prazos) fica em **funções puras**
em `functions/src/ladder/`, testadas sem Firestore. As callables só leem,
chamam o núcleo e gravam numa transação.

**Como ficou na implementação (backend da Fase 1):**
- As ações da tabela acima viraram **duas callables com `action`**:
  `ladderOrganizerAction` (`create`, `update`, `importEntries`, `listInvites`,
  `setCategory`, `markPaid`, `removeEntry`, `publishFirstRound`, `closeRound`,
  `setResult`, `setManualOrder`, `setWalkover`, `fixDate`) e `ladderAthleteAction`
  (`join`, `proposeDate`, `answerProposal`, `fixDate`, `reportResult`,
  `contestResult`, `reportTiebreak`, `groupContacts`). O agendado é
  `ladderDeadlineSweeper` (a cada 15 min). Menos endpoints para deployar.
- As subcoleções se chamam `ladderEntries`, `ladderRounds` e `ladderGroups`, e os
  tokens de convite ficam em `ladderInvites/{token}`, que só o servidor lê.
- No grupo, os W.O. são gravados como lista `[{uid, reason}]` (lista é trocada
  inteira no merge; num mapa o W.O. anulado não sumiria). O sweeper acha os grupos
  pelo campo `nextSweepAt`, sem índice composto.
- Avisos sem `url` até o app ter a tela do ranking (o app abre `url` como está).

## Atleta sem conta e a lista inicial

Entrar no ranking exige conta nexaGO, com o cadastro básico do onboarding.

**Regra vigente (18/12/2026, decisão do dono):** o organizador escolhe cada atleta
**pela conta**, na busca de atleta do painel, e não só pelo nome. Atleta sem conta
não entra. O painel aceita colar a lista do ano anterior para manter a ordem, mas
cada linha só é importada depois de ganhar uma conta; a linha sem conta trava a
importação até ser vinculada ou tirada da lista. Também dá para montar a lista
direto pela busca ("Adicionar atleta"). O servidor (`importEntries`) recusa linha
sem `athleteId` e não gera mais convite. Quem ainda não tem conta cria no app e
depois entra pela busca.

**Antes dessa regra** a linha sem conta virava `invited`, com link de convite para
mandar no WhatsApp. Esses convites continuam valendo (retrocompatibilidade):

- **Antes da rodada 1**, o convidado guarda a posição importada. Se não aceitar
  até a geração da rodada 1, perde a posição: quando aceitar, entra como novato,
  no fim da lista.
- Convidado não entra em grupo.
- O painel continua mostrando "Convites pendentes" enquanto existir algum, e o
  `join` com token segue aceitando o link.

## Superfícies (Fase 1)

- **Portal do organizador (web):** "Ranking Escada" no chooser de Novo evento.
  Wizard curto: nome, esporte, divisões, categorias, data da 1ª rodada,
  duração. Depois: importar a lista, painel da rodada (grupos, situação do
  agendamento, placares, pendências, W.O.), corrigir placar, ordem manual,
  fechar a rodada, histórico.
- **App do atleta:** entrada pelo hub Competir. Telas: meu grupo da rodada
  (adversários, rodízio, prazos, "chamar no WhatsApp"), propor e responder
  datas, lançar e contestar placar, ranking da divisão com filtro de categoria.
  Push em cada marco da tabela de prazos.
- **Portal do atleta (web):** página pública e compartilhável do ranking: posição,
  foto, categoria, grupo atual, seta de movimento (+2 a −2), W.O. e histórico por
  rodada.

**Retrocompatibilidade:** são coleções novas, então app e portais antigos não
leem nada disso e nada quebra. Para o atleta usar, é preciso um **build novo do
app** antes da 1ª rodada da próxima temporada (a de 2026 abriu em 01/02, então a
de 2027 deve abrir no começo de fevereiro), contando a revisão da loja. O portal web já serve de
página pública enquanto o build não sai.

## Decisões (antes pontos pendentes)

Todas seguem a recomendação abaixo. Se o organizador corrigir alguma no documento
de dúvidas, a mudança entra no núcleo (`functions/src/ladder/`).

**P1. Rating e ranking global: recomendo que NÃO contem na Fase 1.**
O cálculo de rating (`rating-engine.ts`) e o ranking global
(`tournament-ranking.ts`) exigem `tournamentId`, `teamAId` e `teamBId` e são
disparados por trigger em `matches`. O jogo do ranking não tem nenhum dos três.
Com a coleção separada, nada é contado sem esforço nenhum. Contar no rating é
viável depois, porque cada jogo é 2×2 com atletas conhecidos e o Glicko é por
atleta, mas pede adaptar a entrada do motor e decidir o peso de um jogo de 1 set.
Ranking global por colocação não se aplica: não há pódio.

**P2. Lista que não fecha em múltiplo de 4: recomendo grupos de 5 no fim da
lista.** Com N = 4k + r, os r últimos grupos ficam com 5 (r de 0 a 3, desde que
k ≥ r), com o rodízio de 5 jogos acima e o deslocamento −2, −1, 0, +1, +2.
Todo mundo joga, e cada um faz 4 jogos.
Alternativas descartadas:
- Folga: os r últimos ficam sem jogar e mantêm a posição. É mais simples, mas
  deixa gente 21 dias parada.
- Grupo de 3: não fecha jogo de duplas.

Custo do grupo de 5: 5 jogos pedem mais tempo de quadra, cerca de 3h (contra as
2h que o regulamento usa de exemplo no item 10.1).

**P3. Taxa da Nexa: recomendo 8% sobre cada parcela paga pelo app, como no
torneio** (`TOURNAMENT_FEE_PERCENT`, com a comissão negociada do organizador até
o teto de 20%). Na Fase 1 não há cobrança no app (`paidManually`), então não há
taxa. A taxa só nasce com as parcelas (Fase 3). Alternativa: valor fixo por
atleta por temporada. É mais fácil de explicar, mas foge do padrão dos torneios.

**P4. Leitura de dois trechos ambíguos do regulamento (confirmar com o
organizador):**
- Item 9, "o jogador do grupo que não for contatado não se manifestar,
  automaticamente ganha W.O.". Li como "quem não responde à proposta leva W.O."
  (prazo no fim do dia 7).
- Item 6, "mais de dois W.O. no mesmo grupo". Li como "dois ou mais". Só importa
  na Fase 2, com coringa.

**P5. Nome dos grupos: recomendo números (Grupo 1, 2, 3…).** O regulamento chama
grupos de A, B, C…, as mesmas letras das categorias, e o próprio exemplo mistura
"Grupo A" com "Categoria A".

## Riscos a verificar no plano

- **Fechamento automático com contestação aberta:** vale o placar lançado. Se o
  dono preferir "não jogado", muda uma linha do núcleo, mas precisa ser decidido
  antes.
- **Concorrência no fechamento:** o sweeper e o botão do organizador podem fechar
  ao mesmo tempo. O fechamento precisa ser uma transação com trava por
  `rounds/{n}.status`.
- **Tamanho do fechamento:** com ~30 grupos por divisão, cabe numa execução, mas
  a escrita das ~120 `entries` precisa de lotes (`BulkWriter` / lotes de 500).
- **Fuso:** os prazos são em horário local. Funções em Iowa e Firestore em São
  Paulo, então nada de `new Date()` sem fuso explícito.
- **Push em massa no dia 1:** 100+ envios por rodada. Usar o caminho de
  notificação em lote que já existe.

## Ordem de entrega

1. Núcleo puro em `functions/src/ladder/` (rodízio 4/5, classificação, sobe e
   desce, prazos, set interrompido), com testes que incluem a tabela do
   regulamento como vetor.
2. Coleções, rules, callables e sweeper, com testes de rules e de fluxo.
3. Portal do organizador: criar, importar, painel da rodada, fechar.
4. App do atleta: meu grupo, agendamento, placar, ranking e push. Depois, o
   release na loja.
5. Página pública no portal do atleta.

Depois da Fase 1: coringa → parcelas → finais, e a reserva de quadra pelo grupo
quando couber.
