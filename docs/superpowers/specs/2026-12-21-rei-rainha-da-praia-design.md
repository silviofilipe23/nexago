# Rei / Rainha da Praia — desenho

**Data:** 21/12/2026 (revisto em 22/12) · **Status:** aprovado pelo dono em 22/12 para seguir ao plano de implementação (seção 9)
**Origem:** especificação técnica "Rei e Rainha da Praia" v1.0 (colada na conversa de 21/12).
**Revisão de 22/12 (decisão do dono):** o organizador escolhe a quantidade de grupos e
a quantidade de atletas em cada grupo. Caiu a premissa "grupos só de 4, inscritos em
múltiplo de 4". Ver seção 4.1.
**Segunda revisão de 22/12 (decisão do dono):** a competição tem três fases. A fase de
grupos é classificatória e leva X atletas à segunda fase, em que se forma um grupo
novo; os dois melhores desse grupo vão à final, e cada finalista escolhe qualquer
atleta como parceiro. Ver seção 4.2.

## 1. O que é e por quê

Nova modalidade de categoria: o atleta se inscreve **sozinho**, joga em **duplas que
mudam a cada rodada** e a classificação é **individual**. Num grupo de 4 (A, B, C, D)
saem três jogos, e cada atleta faz dupla uma vez com cada um dos outros três; grupos
maiores seguem um rodízio próprio do tamanho, sempre sem repetir parceiro.

São três fases: a **classificatória** em grupos, que leva X atletas adiante; a
**segunda fase**, um grupo novo só com os classificados, jogando o rodízio de novo; e
a **final**, entre os dois melhores da segunda fase, cada um com um parceiro que ele
escolhe. Quem vence a final é o Rei (categoria masculina) ou a Rainha (feminina).

O pedido é entregar isso no **portal do organizador**. A regra que orienta o desenho
vem da própria especificação: participação, partida e classificação são três coisas
separadas, e a dupla de uma rodada **não pode virar equipe permanente** no sistema.

## 2. O que já existe e muda o tamanho do trabalho

| Achado | Onde | Efeito |
|---|---|---|
| Inscrição individual completa (`teamSize: 1`): cria uma "equipe" de um atleta, sem convite de parceiro, taxa integral | `functions/src/tournament-individual-registration.ts`, `organizer-create-registration.ts`; app e portal do atleta já pulam o passo de dupla | RF01 e RF02 saem quase de graça. O "id do atleta" na competição é o `teamId` da equipe solo |
| Rodízio de 4 e de 5 e contagem por atleta, em funções puras e testadas | `functions/src/ladder/ladder-groups.ts` (`rotationFor`), `ladder-standings.ts` (`tallyGroup`, `rankGroup`, `tiedClusters`) | O algoritmo da seção 10 da especificação já está escrito para 4 e 5. Extrair para módulo comum e acrescentar as tabelas de 6, 7 e 8 |
| Vôlei de praia não oferece "individual" no wizard (`allowedTeamSizes: [2,3,4,5]`) | `frontend/shared/sports/catalog.generated.ts`, `tournament-create.model.ts` (`disputeOptionsForSport`) | O individual entra **acoplado ao formato**, não liberado no catálogo (senão apareceria para grupos/mata-mata) |
| Partida é estritamente `teamAId` × `teamBId`; nomes e fotos vêm de `teams` + perfis, com queda para `teamADescription`/`teamBDescription` | `matches-repository.ts` (`listMatches`), `duo-identity.ts`, `_teamViewModel` | Dá para manter o placar de duelo sem doc de equipe, desde que a descrição vá gravada |
| Classificação de grupo é **derivada** das partidas, não gravada; conta um time por lado e espera n(n−1)/2 jogos | `functions/src/group-standings.ts`, `buildGroupStandings` nos clientes | Não reaproveitar `poolId`: um grupo de Rei de 4 tem 3 jogos, não 6, e a tabela sairia por dupla |
| Gatilhos de ranking, rating, XP, liga, palpites e "seguir ao vivo" resolvem atletas a partir de UM doc de equipe por lado. Parte é protegida só por `isDuelMatch` (que hoje é "não é KOTC"); a pontuação de liga (`tryAwardLeagueStagePointsForMatch`) e a do ranking global (`tryAwardGlobalRankingForMatch`) não têm guarda própria por dentro (contam toda partida concluída fora de grupo) | `match-status.ts`, `tournament-ranking.ts`, `rating-triggers.ts`, `tournament-match-gamification.ts` | Precisam de exclusão explícita, com teste que trave, como o `koc-no-ranking.test.ts` |
| App da loja: o wizard do organizador regrava a categoria e derruba formato desconhecido para grupos; a tela de sorteio manda formato desconhecido como eliminatória simples | `tournament_create_mapper.dart:310`, `tournament_ops_logic.dart` | Versão antiga do app pode estragar ou sortear errado uma categoria de Rei: basta o organizador salvar o torneio pelo app para a categoria virar "grupos + mata-mata" e perder o `kobConfig`. Recusar a geração não basta; a categoria precisa ser reparada no servidor (seção 6) |
| "Minha partida" no app e no portal do atleta compara o `teamId` da inscrição com os dois lados | `matchInvolvesTeam`, `tournament-live.store.ts` | O atleta não se vê destacado até esses pontos lerem o elenco da partida |

## 3. Abordagens

**A. Dupla de rodada como doc em `teams` (descartada).** Cada par ganha uma equipe
marcada como temporária. Tudo que hoje desenha partida funcionaria sem mexer, inclusive
app antigo. Mas são 6 equipes sem inscrição e sem pagamento por grupo, numa coleção
que já tem regra "equipe só existe depois de paga", limpeza de órfãs, contadores de
vaga e listagem de inscritos. E é exatamente o que a especificação proíbe.

**B. Rodada sem lados, como o KOTC (descartada).** `teamAId`/`teamBId` vazios, elenco
na partida, callables e mesa próprias. É limpo, mas o jogo de Rei **é** um duelo de
sets e pontos: teríamos de refazer placar, mesa ao vivo, W.O., overlay e LED só para
chegar onde o duelo já está.

**C. Duelo com chave de lado + elenco na partida (escolhida).** A partida continua um
duelo comum. Cada lado tem duas identidades:

- `teamAId` / `teamBId`: uma **chave de lado** estável (ex.: `kobside_<solo1>_<solo2>`),
  sem doc em `teams`. Serve só para o placar saber quem venceu (`winnerId`, saque, W.O.).
- `kobSideA` / `kobSideB`: os dois `teamId` **solo** de quem está em cada lado. Serve
  para tudo que é sobre pessoas: classificação, conflito de agenda, avisos, fotos.
- `teamADescription` / `teamBDescription`: "Ana Souza / Bia Lima", para qualquer tela
  que ainda não conheça o formato.

Reaproveita placar, mesa, W.O., agenda e quadras como estão, não suja `teams`, e
tela antiga cai na descrição em vez de quebrar. O custo é uma guarda nos gatilhos que
exigem equipe fixa e um ponto único (`matchTeamIds`) que passa a devolver os ids solo.

## 4. Modelo

**Categoria** (`tournaments/{id}.categories[]`):

```
bracketFormat: "king_of_beach"
teamSize: 1, disputeType: "individual"      // os dois, sempre: sem teamSize o servidor lê como dupla
genderType: "male" | "female"               // define o rótulo Rei / Rainha
kobConfig: {
  groupCount: 3, groupSize: 4,   // fase classificatória, o planejado
  qualifiers: 4,                 // X: quantos vão à segunda fase (4 a 8; 0 = sem segunda fase)
  pointsPerWin: 3,
}
```

**Estado publicado** (`categoryOps[catId]`):

```
groupsPreview: [{id: "A", teamIds: [ids solo em ordem de semeadura]}, ...]   // composição real da fase 1 (o campo que os grupos já usam)
kobStage2: {qualified: [ids solo na ordem de classificação]}  // gravado ao gerar a fase 2
kobFinal: {finalists: [1º, 2º], partners: [parceiro do 1º, parceiro do 2º], third: 3º}
```

A composição pode diferir do planejado (seção 4.1).

**Partida** (`artifacts/{projectId}/public/data/matches`):

```
matchType: "kob_round" | "kob_final"
kobStage: 1 | 2            // 1 = classificatória, 2 = segunda fase (ausente na final)
kobGroupId: "A"            // não usa poolId nem isGroupMatch; a fase 2 tem um grupo só
round: 1..N                // N depende do tamanho do grupo (seção 4.1)
teamAId, teamBId           // chaves de lado
teamADescription, teamBDescription
kobSideA: [soloTeamId, soloTeamId]
kobSideB: [soloTeamId, soloTeamId]
kobTeamIds: [4 ids solo]   // quem joga ESTA partida; array-contains: "partidas deste atleta"
kobSitsOut: [ids solo]     // quem folga nesta rodada (grupos de 5, 6 e 7)
kobFinalists: {A: soloTeamId, B: soloTeamId}   // só na final
```

Campos `kob*` ficam fora das allowlists de mesário/gestor nas rules: só function grava.
As allowlists já são `hasOnly`, então isso não pede mudança de rules (o arquivo está
a 1,4 KB do teto de 256 KiB).

`teamADescription`/`teamBDescription` saem sempre como "Nome1 / Nome2": as telas que
caem na descrição separam os dois atletas pela barra.

**Partidas das fases seguintes nascem como vagas.** A primeira geração já cria os
jogos da fase 2 e a final, com lados vazios e `kobSlots` descrevendo quem vai jogar
("1º classificado / 4º classificado × 2º / 3º"; "1º da 2ª fase + parceiro × 2º da 2ª
fase + parceiro"). É o que deixa o organizador montar a grade do dia inteiro logo
cedo, o mesmo recurso do KOTC (`kocRoundIsPlanned`). Gerar a segunda fase e montar a
final **preenchem** essas partidas; não criam outras.

**Classificação individual:** derivada das partidas, nunca acumulada. Isso entrega a
idempotência e o recálculo da seção 12 da especificação por construção: corrigir um
placar muda a tabela sozinho, e reprocessar não duplica ponto. Por atleta: jogos,
vitórias, derrotas, pontos (vitórias × `pointsPerWin`), pontos marcados, sofridos,
saldo e aproveitamento.

- **No grupo:** pontos → vitórias → saldo → pontos marcados → menos pontos sofridos →
  ordem de semeadura (a ordem da especificação). Dentro de um grupo todos jogam o
  mesmo número de jogos, então a soma é justa.
- **Entre grupos (só para o corte da classificatória, seção 4.2):** a mesma ordem, mas
  **por jogo**: aproveitamento → saldo por jogo → pontos marcados por jogo → menos
  pontos sofridos por jogo. Com todos os grupos do mesmo tamanho dá exatamente a ordem
  da especificação; com tamanhos diferentes (um grupo de 4 joga 3 vezes, um de 5 joga
  4) é o que mantém a comparação justa.
- A tabela vale **por fase**: a segunda fase começa zerada, sem carregar resultado da
  classificatória.

### 4.1 Grupos configuráveis

O organizador define **quantos grupos** e **quantos atletas por grupo**. Cada tamanho
tem um rodízio fixo, conferido por script (ninguém repete parceiro, todos do grupo
jogam o mesmo número de jogos):

| Atletas no grupo | Jogos do grupo | Jogos por atleta | Faz dupla com | Folga por jogo |
|---|---|---|---|---|
| 4 | 3 | 3 | todos os 3 colegas | ninguém |
| 5 | 5 | 4 | todos os 4 colegas | 1 |
| 6 | 6 | 4 | 4 dos 5 colegas | 2 |
| 7 | 7 | 4 | 4 dos 6 colegas | 3 |
| 8 | 14 (7 rodadas de 2 jogos) | 7 | todos os 7 colegas | ninguém |

- **6 e 7 são rodízio parcial, e isso é matemática, não escolha:** um jogo consome
  duas parcerias, e 6 atletas formam 15 pares, 7 formam 21, números ímpares. Não existe
  tabela em que todos façam dupla com todos exatamente uma vez. Sem repetir parceiro
  e com jogos iguais para todos, o máximo é 4 jogos por atleta. O wizard avisa isso
  ao escolher 6 ou 7.
- **Limite de 4 a 8 nesta entrega.** Acima disso existe rodízio completo para 9, 12,
  13…, mas o grupo fica longo (9 atletas = 18 jogos; 12 = 33). Entra depois, só
  acrescentando tabela.
- **Planejado × real.** `groupCount × groupSize` vira a sugestão de vagas da categoria.
  Na hora de gerar, o número de pagos pode ser outro: a tela propõe a divisão mais
  parelha (13 atletas em 3 grupos = 5 · 4 · 4) e o organizador ajusta a quantidade de
  grupos e o tamanho de cada um. Vale qualquer combinação em que todo grupo tenha de
  4 a 8 e a soma feche com os atletas pagos; com menos de 4 pagos não gera.
- **Ordem dos jogos.** As tabelas saem ordenadas para espalhar as folgas (ninguém
  parado ou em quadra por muitos jogos seguidos) e, no grupo de 8, com os dois jogos
  de cada rodada podendo rodar em paralelo em duas quadras.

### 4.2 As três fases

**Fase 1, classificatória.** Os grupos da seção 4.1. Classifica **X** atletas, definido
pelo organizador na criação da categoria, de 4 a 8 (é o tamanho do grupo da fase 2).

Quem são os X: entra-se por **colocação no grupo**. Primeiro todos os 1ºs lugares,
depois todos os 2ºs, e assim por diante. Quando o último nível não cabe inteiro,
entram os melhores daquele nível pela comparação entre grupos (por jogo, seção 4).

| Grupos | X | Classificados |
|---|---|---|
| 1 | 4 | os 4 primeiros do grupo |
| 2 | 4 | 1º e 2º de cada grupo |
| 3 | 4 | os três 1ºs + o melhor 2º |
| 3 | 6 | 1º e 2º de cada grupo |
| 4 | 6 | os quatro 1ºs + os dois melhores 2ºs |

Empate que atravessa a linha de corte e sobra depois de todos os critérios aparece
sinalizado, e o organizador confirma a ordem antes de gerar a fase 2.

**Fase 2, segunda fase.** Um grupo novo com os X classificados, com o rodízio do
tamanho X (seção 4.1) e tabela zerada. A ordem de entrada no grupo é a ordem de
classificação. Os **dois primeiros** vão à final.

**Fase 3, final.** Uma partida. O 1º e o 2º da fase 2 ficam em lados opostos e cada um
escolhe o parceiro entre **qualquer atleta inscrito na categoria**, inclusive
eliminado na classificatória. Só não vale o outro finalista nem o parceiro já
escolhido pelo outro. O 1º colocado escolhe primeiro. O organizador registra as
escolhas no painel.

**Pódio.** Rei/Rainha = o finalista do lado vencedor; vice = o outro finalista; 3º
lugar = o 3º da fase 2. O parceiro escolhido joga a final mas não entra no pódio por
ela: fica com a colocação que conquistou na fase em que parou.

**Categoria pequena.** Com um grupo só na fase 1, a segunda fase é opcional
(`qualifiers: 0`): os dois primeiros do grupo vão direto à final. Sem isso, um Rei
da Praia de 4 ou 5 atletas jogaria o mesmo grupo duas vezes.

**X na geração.** X precisa ser menor que o total de atletas da categoria; quando
não é (menos inscritos que o planejado), a tela de gerar pede um X novo ou, com um
grupo só, oferece pular a segunda fase.

**Correção de placar entre fases.** Os classificados (e depois os finalistas) ficam
gravados como retrato quando a fase seguinte é gerada, e é o retrato que vale.
Corrigir um jogo da fase anterior continua recalculando a tabela dela. Se a tabela
passar a divergir do retrato, o painel mostra um alerta com a diferença e oferece
regerar a fase seguinte, o que só é possível enquanto nenhum jogo dela começou. Depois
disso o alerta fica e a competição segue com o retrato. Não há bloqueio de edição:
mesa e mesário gravam o placar direto no documento da partida, e bloquear isso
exigiria regra nova num arquivo de rules sem espaço.

## 5. Fluxo no portal do organizador

1. **Criar categoria.** No wizard, "Rei/Rainha da Praia" entra na lista de formatos.
   Escolher o formato fixa a disputa em individual e esconde os chips de dupla/trio.
   Configura quantidade de grupos, atletas por grupo (4 a 8), quantos se classificam
   para a segunda fase (X), pontos por vitória e o placar do jogo (os campos de
   sets/pontos que já existem). O wizard mostra na hora o que a escolha significa:
   vagas, total de jogos, jogos por atleta e quem se classifica ("3 grupos de 5 = 15
   vagas, 15 jogos na classificatória; passam os três 1ºs e o melhor 2º; segunda fase
   com 4, mais 3 jogos; final").
2. **Inscrições.** O caminho individual que já existe (atleta pelo app/portal, ou o
   organizador pela tela de nova inscrição com um atleta).
3. **Gerar grupos e jogos.** Na tela de gerar chave: lista de atletas pagos em ordem
   de semeadura, a divisão em grupos (planejada, ou reproposta se o número de pagos
   mudou) com ajuste de quantidade e tamanho, distribuição em serpentina com ajuste
   manual (o mesmo `groupsPreview` dos grupos), e a prévia das rodadas de cada grupo,
   com quem folga. Publicar chama `generateCategoryBracket` com o formato novo.
4. **Rodar.** Agenda, chamada para quadra, placar rápido, mesa ao vivo e W.O. são os
   de sempre. A mesa passa a montar os dois atletas de cada lado pelo elenco da partida.
5. **Classificação.** Em Chaveamento › Grupos, categoria de Rei mostra a tabela por
   atleta de cada grupo, com a linha de corte e quem está se classificando, mais os
   jogos por rodada ("Rodada 2 · Ana / Carla × Bia / Duda · folga: Eva").
6. **Gerar a segunda fase.** Com a classificatória encerrada, o painel mostra os X
   classificados na ordem (seção 4.2), sinaliza empate na linha de corte para o
   organizador confirmar, e gera o grupo novo. A segunda fase roda como a primeira:
   agenda, placar, mesa, tabela.
7. **Montar a final.** Com a segunda fase encerrada, o painel mostra os dois
   finalistas e o organizador registra o parceiro que cada um escolheu, primeiro o do
   1º colocado. A busca lista todos os atletas da categoria, menos os indisponíveis.
8. **Encerrar.** A final é uma partida comum. O finalista do lado vencedor é o Rei ou
   a Rainha (`championTeamId` = o id solo dele); o outro finalista é o vice; o 3º
   lugar é o 3º da segunda fase.

## 6. Servidor

- Formato novo em `organizer-category-ops.ts`: conjunto de formatos aceitos, mínimo de
  4 atletas, validação da divisão (todo grupo de 4 a 8, soma igual aos pagos),
  montagem dos grupos, construtor das partidas (módulo próprio,
  `king-of-beach-builder.ts`).
- O rodízio sai de `ladder/` para um módulo comum usado pelos dois (a contagem do
  Rei é própria: lê `winnerId`, porque W.O. não tem sets). O módulo
  ganha as tabelas de 6, 7 e 8 e um teste de propriedade por tamanho: parceiro nunca
  repete, jogos iguais por atleta, ninguém nos dois lados nem em dois jogos da mesma
  rodada. O Ranking Escada segue usando só 4 e 5.
- `match-status.ts`: `isKingOfBeachMatch` (prefixo `kob `) e uma guarda
  "duelo de equipe fixa" para ranking, rating, XP, liga, palpites, seguir ao vivo e
  avanço de chave. A partida de Rei segue sendo duelo para placar, mesa e W.O.
- `matchTeamIds` (agenda) devolve os ids solo: conflito e descanso por atleta, aviso
  de chamada para a quadra e de mudança de horário chegam nos quatro.
- Corte da classificatória: função pura que recebe as tabelas dos grupos e X e
  devolve os classificados em ordem, mais os empates que cruzam a linha (seção 4.2).
- `kobBuildSecondStage` (callable): valida que a fase 1 terminou, calcula os
  classificados (aceita a ordem confirmada pelo organizador para empate na linha),
  grava `kobStage2` e cria as partidas do grupo novo. Refazer só enquanto a fase 2 não
  tem placar.
- `kobBuildFinal` (callable): valida que a fase anterior terminou (a 2, ou a 1 quando
  `qualifiers: 0`), pega os dois primeiros, recebe os dois parceiros, valida que são
  atletas da categoria e distintos dos finalistas e entre si, grava `kobFinal` e cria
  a `kob_final`. Refazer só enquanto a final não tem placar.
- Divergência entre fases: função pura que compara a tabela atual com o retrato
  gravado e devolve a diferença para o alerta do painel (seção 4.2). Sem bloqueio.
- Campeão: `tryCompleteTournamentAfterFinal` (`organizer-match-ops.ts`) grava
  `championTeamId = winnerId`. Na `kob_final` o `winnerId` é uma chave de lado: ali
  ele precisa ser trocado pelo id solo do finalista daquele lado.
- As guardas ficam **dentro** de `advanceBracketWinnerInternal` e de
  `tryAwardLeagueStagePointsForMatch`, não só no gatilho: `declareMatchWalkover`
  chama as duas direto, e o avanço legado copiaria uma chave de lado para a rodada
  seguinte.
- `teamAppearsInAnyMatch` passa a olhar também `kobTeamIds` (array-contains). Hoje
  ele só consulta `teamAId`/`teamBId`: a equipe solo de um atleta de Rei pareceria
  nunca ter jogado e seria apagada ao remover a inscrição.
- Lembrete de partida (`notification-endpoints.ts`) pula jogo sem doc de equipe:
  passa a resolver os atletas pelo elenco.
- `tournament-completion.ts`: `kob final` conta como final; campeão = finalista do
  lado vencedor.
- **Proteção da categoria contra cliente antigo.** O formato Rei é fixado na criação
  da categoria: não se troca depois (para mudar, exclui-se a categoria e cria-se
  outra). Um gatilho na escrita do torneio compara antes e depois e, para toda
  categoria que era `king_of_beach` e continua existindo, restaura `bracketFormat`,
  `teamSize`, `disputeType` e `kobConfig` se um cliente os derrubou, e remove
  `categoryOps[catId].bracketFormatOverride` diferente de `king_of_beach` (a tela de
  formato do app grava esse campo direto). É por gatilho, e não por rule, porque o
  dono do torneio pode escrever qualquer campo e as rules não têm espaço.
- `generateCategoryBracket` decide o formato pela categoria gravada, não pelo pedido:
  categoria `king_of_beach` recusa geração em outro formato, e o inverso.

## 7. Fora desta entrega

- **Não pontua ranking, rating nem XP**, como o KOTC (decisão de 20/09). A
  especificação lista a integração com o ranking individual como evolução.
- Palpites, Sorteio ao Vivo, telão, transmissão, tabela no overlay e no LED. O placar
  de overlay/LED da partida deve funcionar pela descrição; a conferir.
- Grupos com mais de 8 atletas (seção 4.1), e por isso X acima de 8.
- O finalista escolher o parceiro pelo app ou portal. Nesta entrega a escolha é
  registrada pelo organizador.
- Mais de um grupo na segunda fase, ou mais fases intermediárias.
- Critérios de desempate configuráveis. A ordem da especificação fica fixa; o
  organizador resolve o empate restante ao gerar a fase seguinte.
- Check-in prévio dos participantes. Os grupos saem dos inscritos pagos, como nos
  outros formatos; ausência se resolve regerando antes do primeiro jogo.
- Ligas: o wizard de etapa não oferece o formato.
- Categoria mista ("Rei e Rainha" na mesma chave).

**O que não pode acontecer:** dupla de rodada aparecendo como equipe inscrita, em
ranking ou em histórico de dupla; ponto contado duas vezes; categoria de Rei sorteada
como eliminatória por um cliente antigo.

## 8. Entregas

(Letras para as entregas de código; números para as fases da competição.)

| Entrega | Conteúdo | Depende de |
|---|---|---|
| A. Servidor | formato, rodízios de 4 a 8, geração da fase 1, corte, segunda fase, final, guardas, agenda, conclusão, testes | — |
| B. Portal do organizador | wizard, gerar grupos, classificação com linha de corte, gerar segunda fase, mesa com elenco, final com escolha de parceiro, pódio | A |
| C. Portal do atleta | minhas partidas, parceiro por rodada, classificação individual, classificados, finalistas | A |
| D. App Flutter | o mesmo de C + wizard/sorteio do organizador no app | A, build na loja |
| E. Transmissão e telão | tabela individual no telão, overlay e LED; Sorteio ao Vivo | B |

A e B são o pedido. Enquanto C e D não saem, o atleta não tem destaque de "minha
partida" nem a tabela individual. No portal do atleta os jogos aparecem pelo nome das
duplas. No app da loja é pior: a fase aparece com o texto técnico cru ("kob_round")
e os jogos são tratados como jogos de chave. O KOTC passou pelo mesmo até o app
aprender o formato. Na entrega B entram também: a mesa ao vivo montar os dois atletas
de cada lado pelo elenco (hoje mostraria "Atleta 1/2").

## 9. Decisões

**Fechadas pelo dono (22/12):**

- O organizador escolhe a quantidade de grupos e de atletas por grupo (seção 4.1).
- Três fases: classificatória em grupos → grupo novo com X classificados → final entre
  os dois melhores, cada um escolhendo qualquer atleta como parceiro (seção 4.2).
- **Desistência no meio do grupo: só W.O., jogo a jogo**, como nos outros formatos. Sem
  substituto. Consequência aceita: num grupo de 4 todo jogo usa os quatro atletas,
  então uma desistência transforma os três jogos em W.O.; os três que ficaram terminam
  com 2 vitórias e saldo zero (o W.O. apaga os sets) e a ordem entre eles sai da
  semeadura, com o organizador confirmando o empate se ele cruzar a linha de corte.
  Quem desistiu fica com 0 vitórias. No grupo de 5 sobra um jogo de verdade.

**Propostas de quem desenhou, apresentadas ao dono em 22/12 e mantidas sem objeção:**

1. **Quem são os X.** Por colocação no grupo (todos os 1ºs, depois os 2ºs…), e o
   último nível completado pelos melhores na comparação por jogo (seção 4.2).
   Alternativa: os X primeiros de uma classificação geral única, ignorando o grupo.
2. **X de 4 a 8**, e segunda fase com tabela zerada.
3. **Parceiro na final:** qualquer atleta inscrito na categoria, menos o outro
   finalista e o parceiro já escolhido; o 1º escolhe primeiro; o organizador registra.
4. **Categoria de um grupo só pode pular a segunda fase** (`qualifiers: 0`).
5. **Grupos de tamanhos diferentes** são permitidos quando o número de pagos não
   fecha (13 atletas = 5 · 4 · 4). Alternativa: exigir todos iguais e deixar o
   excedente na lista de espera.
6. **Limite de 8 atletas por grupo** nesta entrega.
7. **Esporte.** Nascer só no vôlei de praia. Nada no motor é específico (o placar vem
   do perfil do esporte): liberar beach tennis e futevôlei é uma linha no wizard.
8. **Formato Rei não se troca depois de criada a categoria** (seção 6).
9. **Correção de placar entre fases vira alerta, não bloqueio** (seção 4.2).
10. **Jogos da fase 2 e a final já nascem como vagas** na primeira geração, para a
    grade do dia (seção 4).
11. **Não pontua ranking, rating nem XP**, como o KOTC.
12. **Entregas C e D** depois do primeiro evento rodado pelo portal, não neste ciclo.
