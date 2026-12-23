# Rei/Rainha da Praia

## Conceito
O atleta se inscreve **sozinho**, joga em **duplas que mudam a cada rodada** e a
classificação é **individual**. Quem vence a final é o Rei (categoria masculina) ou a
Rainha (categoria feminina).

- Código do formato: `king_of_beach`. Nos campos e nas callables o prefixo é `kob`.
  "kob" é nome de código e nunca aparece em tela.
- Não confundir com o [King of the Court](king-of-court.md) (`king_of_court`), que é por
  duplas fixas, com trono e fila.
- A partida é um duelo comum: dois lados, sets, W.O., mesa e quadra. O que muda é quem
  está em cada lado.
- A dupla de um jogo **não vira equipe**. Ela não tem doc em `teams`, inscrição nem histórico.

### Para quem
| Regra | Onde vale |
|---|---|
| Inscrição individual (`teamSize: 1`, `disputeType: "individual"`) | portal na criação; o gatilho de reparo mantém |
| Só vôlei de praia | portal do organizador |
| Categoria masculina ou feminina, nunca mista | portal do organizador |
| Não existe em liga | portal do organizador |
| Ao menos 4 atletas confirmados | servidor, na geração |

O servidor não confere esporte, gênero nem liga na geração. Quem barra é o portal.

"Confirmado" é a inscrição paga, fora da fila de espera e sem parceiro pendente
(`confirmedTeamIds`, a mesma regra dos outros formatos).

## As fases
A quantidade de fases, os grupos de cada uma e quantos passam são **escolha do organizador**.

1. **Classificatória.** De 1 a 26 grupos, de 4 a 8 atletas cada, jogando o rodízio do
   tamanho do grupo. Passam `qualifiers` atletas.
2. **Fases seguintes** (segunda, terceira, quarta e quinta). De nenhuma a quatro. Cada uma
   recebe quem passou da anterior, divide em um ou mais grupos e joga o rodízio com a
   **tabela zerada**. A divisão é em serpentina, pela ordem de classificação.
3. **Final.** Uma partida. Os dois que saem da última fase de grupos ficam em lados opostos,
   cada um com um parceiro que ele escolhe.

### O que o plano precisa cumprir
- Cada grupo de cada fase tem de 4 a 8 atletas, com tamanhos parelhos.
- Cada fase elimina alguém: passa menos gente do que entrou.
- A última fase de grupos classifica exatamente 2.
- **Direto à final** (`qualifiers` = 0): só com um grupo na classificatória.

Exemplo com 25 atletas: 5 grupos de 5 (passam 10), 2 grupos de 5 (passam 4), 1 grupo de 4
(passam 2) e final. São 25 + 10 + 3 + 1 = 39 jogos.

### Placar por fase
Cada fase de grupos e a final podem ter placar próprio: 1 set ou melhor de 3, set de 5 a 50
pontos e decisivo até o mesmo alvo ou menos. Sem placar próprio, vale o da categoria. Só existe
em esporte de set por pontos; nos outros, o servidor ignora o placar da fase.

**O parceiro da final** pode ser qualquer atleta confirmado na categoria, inclusive quem
caiu numa fase anterior. Não pode ser um dos finalistas, nem o mesmo para os dois. O 1º
colocado escolhe primeiro. Quem registra as escolhas é o organizador.

### Divisão dos grupos
- O planejado na categoria (`kobConfig`) é sugestão. A geração usa os confirmados do momento.
- Sem prévia do organizador, a divisão é a mais parelha, com os maiores primeiro (13 em 3
  grupos = 5, 4, 4), e a semeadura entra em serpentina.
- Com prévia (`groupsPreview`), ela manda. Os grupos podem ter tamanhos diferentes, desde
  que todos tenham de 4 a 8 e que a soma feche exatamente com os confirmados.

### Tamanhos de grupo
Ninguém repete parceiro e todos do grupo jogam o mesmo número de jogos. Fonte:
`functions/src/doubles-rotation.ts`.

| Atletas | Jogos do grupo | Rodadas | Jogos por atleta | Folgam por rodada | Rodadas de folga por atleta | Faz dupla com |
|---|---|---|---|---|---|---|
| 4 | 3 | 3 | 3 | 0 | 0 | todos os 3 colegas |
| 5 | 5 | 5 | 4 | 1 | 1 | todos os 4 colegas |
| 6 | 6 | 6 | 4 | 2 | 2 | 4 dos 5 colegas (parcial) |
| 7 | 7 | 7 | 4 | 3 | 3 | 4 dos 6 colegas (parcial) |
| 8 | 14 | 7 (2 jogos cada) | 7 | 0 | 0 | todos os 7 colegas |

**Por que 6 e 7 são parciais.** Cada jogo consome duas duplas. Seis atletas formam 15 pares
e sete formam 21. Os dois números são ímpares, então não há tabela em que todos façam dupla
com todos exatamente uma vez.

No grupo de 8, os dois jogos da rodada podem rodar ao mesmo tempo, em duas quadras.

## Pontuação e classificação
- Vitória vale `pointsPerWin`, inteiro a partir de 1 (padrão **3**, também para valor
  inválido). Derrota vale 0.
- A tabela é **derivada das partidas**, nunca acumulada. Corrigir um placar muda a tabela
  sozinho e reprocessar não duplica ponto.
- Só conta partida concluída.

### Ordem dentro do grupo
1. Pontos
2. Vitórias
3. Saldo de pontos de jogo
4. Pontos marcados
5. Menos pontos sofridos
6. Ordem de entrada no grupo (semeadura na classificatória, classificação nas fases seguintes)

### Comparação entre grupos
Vale no corte de toda fase com mais de um grupo e é sempre **por jogo**, porque quem está num grupo
maior pode jogar mais:

1. Pontos por jogo (ordena igual ao aproveitamento)
2. Saldo por jogo
3. Pontos marcados por jogo
4. Menos pontos sofridos por jogo
5. Letra do grupo

### Regra do corte
Entra-se por **colocação no grupo**: todos os 1ºs, depois todos os 2ºs, e assim por diante.
Quando o último nível não cabe inteiro, entram os melhores dele pela comparação entre grupos.

| Grupos | X | Classificados |
|---|---|---|
| 1 | 4 | os 4 primeiros do grupo |
| 2 | 4 | 1º e 2º de cada grupo |
| 3 | 4 | os três 1ºs e o melhor 2º |
| 3 | 6 | 1º e 2º de cada grupo |
| 4 | 6 | os quatro 1ºs e os dois melhores 2ºs |
| 5 | 10 | 1º e 2º de cada grupo |
| 3 | 2 | os dois melhores 1ºs |

### Empate na linha de corte
Se atletas dos dois lados do corte empatam em todos os critérios de resultado, a vaga não sai
calada. A callable recusa com `kob_cut_tie` e devolve `ties` (os empatados) e `proposed` (a
ordem sugerida). O organizador confirma enviando `confirmedOrder`.

- `confirmedOrder` é a lista completa de quem passa, na ordem: os que entram na
  fase a montar, ou dois na final.
- **Pode** trocar entre si, ou trazer para dentro, atletas do **mesmo empate que atravessa a
  linha**.
- **Não pode** mexer em quem não está nesse empate. Cada um continua na sua posição.
- Empate que fica todo dentro ou todo fora do corte não pede confirmação e não aceita
  troca. Vale a ordem da tabela.
- Empates se encadeiam. Se A1 e A2 só se separam pela semeadura, e A2 empata com B2, a vaga
  está em aberto entre os três.
- A lista precisa ser **alcançável**: tem de existir uma ordem dos empatados dentro de cada
  grupo que, passada pela regra do corte, dê exatamente aquela lista. Todos os 1ºs continuam
  entrando antes de qualquer 2º. Exemplo: 4 grupos, X = 4 e uma desistência em cada grupo.
  Vale qualquer lista com um dos empatados de cada grupo, em qualquer ordem; dois do mesmo
  grupo são recusados.
- Ordem confirmada que não bate mais com a tabela também volta como `kob_cut_tie`.

A mesma regra define os finalistas: um empate entre o 2º e o 3º pede confirmação.

### W.O. e desistência
- O W.O. conta vitória e derrota, **sem pontos de jogo**: quem vence leva os pontos da
  vitória e saldo zero.
- Vale para o lado inteiro: os dois atletas do lado perdedor ficam com a derrota.
- **Desistência no meio do grupo é só W.O., jogo a jogo. Não há substituto.**
- Num grupo de 4, todo jogo usa os quatro. Uma desistência antes do primeiro jogo vira três
  W.O.: os três que ficam terminam com 2 vitórias e saldo zero, separados só pela semeadura.
- Num grupo de 5, sobra um jogo de verdade, aquele em que o desistente folgaria.
- Reverter o W.O. reabre a partida e a tabela se refaz. Reverter o W.O. da final também tira
  o campeão da categoria.

## Não pontua
| Área | Efeito | Guarda |
|---|---|---|
| Ranking global | não soma | `tryAwardGlobalRankingForMatch` |
| Ranking de liga | não soma | `tryAwardLeagueStagePointsForMatch` |
| Rating | não muda nível | `rating-engine.ts` |
| XP | não soma | `shouldProcessTournamentMatchXp` |
| Palpites | descartados; os demais do envio são gravados | `selectAllowedPicks` |
| Seguir ao vivo | sem push de acompanhamento | `match-live-follow-notify.ts` |
| Avanço de chave | não existe | `advanceBracketWinnerInternal` |

**Por quê.** É decisão de produto, a mesma do King of the Court. E há o motivo técnico: essas
áreas leem `teamAId` e `teamBId` como equipes inscritas, e aqui os lados são duplas de um jogo
só. As guardas de ranking, liga e avanço ficam **dentro** das funções porque o W.O. chama liga
e avanço direto, sem passar pelo gatilho.

`isKingOfBeachMatch` testa o prefixo do `matchType`, então um tipo novo `kob_*` já nasce
protegido.

**Palpites.** O app da loja oferece todo jogo agendado e manda o rascunho inteiro. O palpite em
partida de Rei é descartado e o resto do envio é gravado, inclusive o palpite de campeão. A
recusa com `kob_no_predictions` só acontece quando não sobra nada. Os outros motivos de recusa
(partida iniciada, por exemplo) continuam derrubando o envio inteiro.

O lembrete de partida e os avisos de quadra e de horário continuam: vão para os quatro
atletas do elenco.

## Modelo de dados

### Categoria (`tournaments/{id}.categories[]`)
`bracketFormat: "king_of_beach"`, `teamSize: 1`, `disputeType: "individual"` e
`kobConfig: {groupCount, groupSize, qualifiers, pointsPerWin, stages?, firstScoring?,
finalScoring?}` (o planejado).

- `qualifiers`: quantos passam da classificatória.
- `stages`: as fases **depois** da classificatória, em ordem: `[{groupCount, qualifiers,
  scoring?}]`. O `qualifiers` de cada uma é quantos **saem** dela; o da última é 2.
- `scoring`, `firstScoring` e `finalScoring`: `{bestOf, setTarget, decidingSetTarget}`.
- **Sem `stages`**, `qualifiers` maior que 0 quer dizer uma segunda fase de grupo único. É a
  forma das categorias antigas, e o painel continua gravando assim quando o plano é esse.

O "id do atleta" em todo o formato é o `teamId` da **equipe solo** criada na inscrição.

### Partida (`matches`)
| Campo | Conteúdo |
|---|---|
| `matchType` | `kob_round` (fases de grupos) ou `kob_final` |
| `kobStage` | `1` classificatória, `2` a `5` as fases seguintes, `null` na final |
| `kobGroupId` | id do grupo na fase 1 (`"A"` a `"Z"`, ou o id da prévia); nas seguintes, `"A"` a `"Z"` com vários grupos ou o número da fase (`"2"`) com um só; `"F"` na final |
| `round` | rodada; recomeça em 1 a cada fase |
| `teamAId`, `teamBId` | chave de lado sintética; vazia na vaga |
| `teamADescription`, `teamBDescription` | "Nome1 / Nome2", ou os rótulos da vaga |
| `kobSideA`, `kobSideB` | os dois ids solo de cada lado |
| `kobTeamIds` | os quatro ids solo do jogo; serve para "partidas deste atleta" |
| `kobSitsOut` | quem folga na rodada |
| `kobSlots` | `{A: [rótulo, rótulo], B: [rótulo, rótulo]}`, só enquanto é vaga |
| `kobFinalists` | `{A, B}` com o id solo do finalista de cada lado, só na final montada |

- **A mesma letra existe em fases diferentes.** Um grupo só se identifica com `kobStage` e
  `kobGroupId` juntos.
- Com 6 grupos ou mais existe um grupo "F" na classificatória. Para achar a final, use o
  `matchType`, nunca o `kobGroupId`.
- `isGroupMatch` é `false` e `poolId` é vazio de propósito. A tabela de grupos comum é por
  equipe e espera todos contra todos.

### Chave de lado
`teamAId` e `teamBId` recebem `kobside_<id>_<id>`, com os dois ids solo em ordem. É estável:
a mesma dupla gera sempre a mesma chave. Não existe doc em `teams` para ela.

**Por quê.** Placar, mesa, saque e W.O. precisam de um id por lado para gravar `winnerId`. A
chave dá isso sem criar equipe falsa, que sujaria inscritos, vagas e histórico de dupla. Tudo
que é sobre **pessoas** lê `kobSideA`, `kobSideB` e `kobTeamIds`. A tela que não conhece o
formato cai na descrição.

`teamAppearsInAnyMatch` também consulta `kobTeamIds`. Sem isso, a equipe solo pareceria nunca
ter jogado e poderia ser apagada com a inscrição.

### Vagas
A geração já cria **todas** as partidas do dia, inclusive as das fases seguintes e a final. As que
ainda não têm atletas nascem com lados vazios e `kobSlots` ("1º classificado"; vindo de vários
grupos, "1º do Grupo A" ou "1º melhor 3º"; "1º da 2ª fase" e "parceiro" na final). Montar a fase seguinte **preenche** essas partidas e não cria outras.
Horário e quadra marcados na vaga ficam. O `checkIn` e a marca de lembrete enviado
(`sentReminder`) são apagados quando o elenco muda.

**Vaga não se joga.** Partida de Rei com `kobTeamIds` vazio não vai à quadra e não recebe
placar nem resultado: as callables recusam com `kob_match_vacant`. O W.O. já é recusado porque
não há lado vencedor.

A mesa também grava direto no doc, e isso o servidor não barra. Por isso, status e placar numa
vaga são tratados como **resíduo**:

- a vaga nunca conta como começada, então não trava a montagem da fase;
- montar a fase devolve a partida a agendada e apaga placar, vencedor, horários reais e pontos
  lançados (`kobSlotResidueReset`); agenda e quadra ficam;
- vaga de final "encerrada" não conta como final concluída no fechamento do torneio.

### Estado publicado (`categoryOps[cat]`)
| Campo | Conteúdo | Quem grava |
|---|---|---|
| `bracketConfig` | o plano **efetivo**: `groupCount` real, `groupSize` do maior grupo, `qualifiers`, `pointsPerWin`, `stages` e os placares por fase | geração |
| `groupsPreview` | composição real dos grupos da fase 1 | geração |
| `kobStage2` a `kobStage5` | `{qualified, groups, builtAt}`: quem entrou na fase, em ordem, e a divisão. Retrato antigo sem `groups` = um grupo só | `kobBuildSecondStage` |
| `kobFinal` | `{finalists, partners, third, builtAt}` | `kobBuildFinal` |
| `championTeamId` | id solo do campeão | gatilho de conclusão |

`kobStageN` e `kobFinal` são **retratos**. É o retrato que vale para a competição, mesmo que a
tabela da fase anterior mude depois.

## Callables e recusas
As três exigem login e gestão do torneio.

| Callable | Entrada própria | Efeito |
|---|---|---|
| `generateCategoryBracket` | `format: "king_of_beach"`, `seeds`, `groupsPreview`, `bracketConfig`, `force` | apaga as partidas da categoria e cria todas de novo |
| `kobBuildSecondStage` | `stage` de 2 a 5 (opcional; padrão 2) e `confirmedOrder` (opcional) | preenche a fase pedida e devolve `qualified` |
| `kobBuildFinal` | `partners: [do 1º, do 2º]`, `confirmedOrder` (opcional) | preenche a final e devolve `finalists` |

As recusas de regra saem como `failed-precondition`, com o motivo em `details.reason`:

| `reason` | Quem emite | Quando |
|---|---|---|
| `kob_format_mismatch` | as três | gerar categoria de Rei em outro formato, ou o inverso; montar fase de categoria que não é de Rei |
| `kob_field_too_small` | geração | menos de 4 atletas confirmados |
| `kob_invalid_layout` | as três | grupo fora de 4 a 8, atleta repetido, grupo malformado no pedido, prévia que não bate com os confirmados, quantidade ou identificação de grupo inválida; na montagem, chave não gerada, final inexistente ou número de vagas diferente do rodízio |
| `kob_invalid_qualifiers` | geração | o plano das fases não fecha: grupo fora de 4 a 8, fase que não elimina ninguém, última fase que não deixa 2, fases demais, ou X = 0 com mais de um grupo |
| `kob_invalid_scoring` | geração | placar de alguma fase fora do que a mesa aceita |
| `bracket_has_results` | geração | já há partida em andamento, concluída ou com vencedor, e o pedido veio sem `force` (regra comum a todos os formatos) |
| `kob_no_second_stage` | `kobBuildSecondStage` | a fase pedida não existe no plano |
| `kob_stage_incomplete` | `kobBuildSecondStage`, `kobBuildFinal` | falta jogo concluído e com vencedor na fase anterior, ou ela ainda não foi gerada |
| `kob_cut_tie` | `kobBuildSecondStage`, `kobBuildFinal` | empate na linha de corte sem confirmação, ou ordem confirmada que a tabela não permite ou que o corte por nível não alcança |
| `kob_next_stage_started` | `kobBuildSecondStage`, `kobBuildFinal` | a fase a montar já começou, ou alguma fase depois dela já começou |
| `kob_invalid_partner` | `kobBuildFinal` | parceiro que é finalista, repetido ou sem inscrição confirmada |
| `kob_draw_unsupported` | criação do Sorteio ao Vivo | categoria de Rei; os grupos são montados em "Gerar grupos" |
| `kob_no_predictions` | envio de palpite | o envio só tem partidas de Rei |
| `kob_match_vacant` | `submitMatchResult`, `updateLiveMatchScore`, `callMatchToCourt`, `releaseMatchAfterCheckIn`, `validateMatchResult` | a partida ainda não tem atletas definidos |

"Começou" é ter elenco e estar em andamento, concluída, com vencedor ou com set lançado.

## Regerar e corrigir

| O quê | Até quando | Efeito |
|---|---|---|
| Chave inteira | a qualquer momento; com resultados, só com `force` | apaga tudo, inclusive agenda, os retratos das fases e o campeão |
| Fase seguinte à classificatória | enquanto nem ela nem as posteriores começaram | recalcula os classificados e preenche de novo; as fases posteriores e a final já montadas **voltam a ser vaga** e os retratos delas são apagados |
| Final | enquanto ela não começou | recalcula os finalistas e grava os parceiros; serve também para trocar um parceiro |

Regerar uma fase mantém horário e quadra das partidas.

**Placar corrigido depois.** Corrigir um jogo da fase anterior não é bloqueado e recalcula a
tabela. Se a tabela deixa de permitir o retrato gravado, há **divergência**: quem entraria,
quem sairia e se a ordem mudou (`kobStageDrift`). É alerta para o organizador, que pode
regerar enquanto o prazo acima permite. Depois disso, a competição segue com o retrato.

- Um empate que o organizador resolveu não é divergência.
- Com jogo reaberto na fase anterior não há comparação.
- O alerta não diz qual jogo mudou nem o placar antigo. O servidor não guarda isso.
- Nada é regerado sozinho.

**Por que alerta e não bloqueio.** A mesa grava o placar direto no doc da partida. Bloquear
exigiria rule nova, e o arquivo de rules está no teto de tamanho.

## Agenda
- **Vagas são agendáveis.** O dia inteiro pode ir para a grade antes de se saber quem joga.
- **Piso por fase.** No auto-agendamento, uma fase só começa depois do fim do último jogo já
  agendado das fases anteriores da categoria. Se uma fase anterior tem jogo aberto em outro
  dia mais à frente, a partida não entra neste dia e volta em `skipped` com o motivo.
- **Conflito por atleta.** Vale quando o auto-agendamento evita conflito de atleta. Conta o elenco (`kobTeamIds`), não a chave de lado. Na vaga, os
  rótulos fazem o papel de elenco, para "1º classificado" não cair em dois jogos ao mesmo
  tempo. O rótulo "parceiro" fica fora da conta.
- **Sem descanso mínimo entre jogos de Rei da mesma categoria.** Só não podem se sobrepor. O
  rodízio é contínuo, e o descanso padrão deixaria a quadra vazia. Contra jogos de outra
  categoria, o descanso mínimo do torneio continua valendo.

## Proteção contra cliente antigo
O app antigo regrava `categories[]` inteiro ao salvar o torneio e troca o formato que não
conhece por grupos + mata-mata. A tela de formato dele grava `bracketFormatOverride` direto.

O gatilho `onTournamentUpdatedProtectKobCategory` compara antes e depois. Para toda categoria
que era Rei e continua no torneio, ele:

- restaura `bracketFormat`, `teamSize` e `disputeType`;
- restaura o `kobConfig` anterior, se o novo é inválido e o anterior era válido;
- corrige `bracketFormatOverride` para `king_of_beach` se a chave está publicada ou concluída,
  ou apaga o campo se não está.

As demais edições ficam. Editar `kobConfig` com valores válidos e excluir a categoria
continuam permitidos.

**Consequência: o formato não muda depois de salvo.** O gatilho trata toda troca como estrago.
Para mudar, exclua a categoria e crie outra.

A geração também decide pela categoria gravada: um pedido em outro formato é recusado. Para
cobrir os segundos entre o estrago e o reparo, ela trata como Rei a categoria que tem
`bracketFormat`, `bracketFormatOverride` ou um `kobConfig` válido do formato. Resta uma janela:
categoria **sem chave publicada** cujo `kobConfig` o app antigo também apagou.

## Campeão e pódio
| Posição | Quem é |
|---|---|
| 1º (Rei/Rainha) | o finalista do lado vencedor da final |
| 2º | o outro finalista |
| 3º | o melhor da fase anterior que não é finalista (`kobFinal.third`) |

- Tudo com **ids solo**. O `winnerId` da final é uma chave de lado; `kobChampionTeamId` troca
  pelo finalista daquele lado antes de gravar `championTeamId`.
- Não há jogo de 3º lugar.
- **O parceiro da final não sobe ao pódio por ela.** Se o parceiro é o 3º da fase anterior,
  segue em 3º.
- Encerrar a final conclui a categoria e fecha a votação do destaque. O torneio conclui quando
  todas as categorias têm a final concluída.

## O que o atleta vê
Uma partida é do atleta quando a **equipe solo** dele está em `kobSideA` ou `kobSideB`. O lado
dele sai do elenco, e a vitória é `winnerId` igual à chave desse lado. Comparar `teamAId` com a
equipe do atleta nunca funciona aqui. Vale igual para portal, app e servidor.

- **Tabela.** A categoria abre nela, no portal e no app, enquanto a pontuação muda. Em cada grupo,
  colocação, jogos, vitórias, saldo e pontos, e embaixo de cada atleta o que ele fez rodada a
  rodada: os pontos da dupla dele no jogo, folga, W.O. ou a jogar. Jogo ao vivo mostra o placar do
  momento, mas só entra na conta quando termina. Com mais de um grupo há a lista da fase inteira,
  na ordem do corte e por jogo. Com a final montada, a categoria passa a abrir em "Fases" (jogos,
  final e pódio). Antes do sorteio só existe "Fases".
- **Partida.** Quem está no elenco não é espectador: vê o jogo pelo próprio lado, com o parceiro
  daquela rodada. Confronto direto entre equipes, link de equipe e XP não existem no formato.
- **Pôster.** Fotos e nomes dos dois atletas de cada lado, pelos perfis das equipes solo.
- **Histórico e estatísticas.** Os jogos contam em jogos, vitórias, aproveitamento e sequência. A
  linha mostra a dupla adversária, "com" quem o atleta jogou e a fase pelo nome do formato. A
  dupla de um jogo não aparece em "minhas duplas".
- **Título.** Só o finalista do lado vencedor. Para o parceiro escolhido, a final conta como
  vitória, não como título.
- **Como achar os jogos.** `kobTeamIds array-contains <equipe solo>`, somado às consultas por
  `teamAId` e `teamBId`, sem repetir partida.

- **Modo Focus.** Fala da campanha individual: posição no grupo, quem passa, folga, próximo jogo
  com o parceiro e desfecho. Um empate na linha de corte é o organizador quem confirma, então a
  tela não dá a vaga por certa: o portal diz "Pela tabela, você..." até a fase seguinte ser
  montada, e o app avisa do empate. Quem ficou de fora lê que ainda pode ser escolhido para a final, até ela ter elenco.
- **Prêmio garantido** da final só aparece para o finalista, nunca para o parceiro escolhido.

### Tela bloqueada do iPhone
O card da próxima partida usa o mesmo estado dos outros formatos, então não depende de mudança
na extensão do iPhone (`next-match-live-activity-kob.ts`).

- Diz com quem o atleta joga: "Com Fabi · Grupo A · Rodada 2". Com dois primeiros nomes iguais no
  jogo, vai o nome todo. Em jogo o parceiro sai da linha, que divide espaço com o set.
- Acabados os jogos do atleta, o card **espera** só enquanto a fase seguinte à última que ele
  jogou está em aberto. Se ela foi montada sem ele, o dia terminou.
- Ser escolhido como parceiro da final não segura o card de ninguém: qualquer inscrito pode ser.
  Se for escolhido, o card volta quando ele abrir o Modo Focus.

## Rules e índices
**Nenhuma rule nova e nenhum índice novo.**

- As atualizações de partida pela mesa e pela gestão já passam por lista fechada de campos
  (`hasOnly`). Nenhum campo `kob*` está nela, então só function e admin gravam.
- O arquivo `firestore.rules` está perto do teto de 256 KiB do deploy. Por isso a proteção da
  categoria é por gatilho e a correção entre fases é por alerta.
- As consultas são por igualdade ou por campo único (`kobTeamIds` com `array-contains`), que os
  índices automáticos cobrem.

## Limitações conhecidas
- **Votação do destaque sem candidatos.** Equipe de um atleta não recebe `registrationPaid`, e
  a lista de candidatos depende desse campo. Vale para toda categoria individual e é anterior
  ao formato.
- **Cascata de atraso é por quadra.** Um atraso numa quadra não empurra os jogos das outras.
- **Agendamento manual não confere a ordem das fases.** Dá para marcar a final antes das
  fases de grupos. Conflito de atleta sai como aviso, sem bloquear; só quadra ocupada bloqueia.
- **Jogo cancelado trava a fase.** Ele não conta como concluído. Para seguir, o jogo precisa de
  resultado ou W.O.
- **Empate entre 1º e 2º não pede confirmação.** Os dois são finalistas de qualquer forma, e a
  ordem da tabela define quem escolhe o parceiro primeiro.
- **O gatilho de reparo não tem nova tentativa.** Se uma execução falhar, a categoria só é
  reparada se outra escrita voltar a derrubar o formato.
- O organizador registra o parceiro da final. O atleta não escolhe pelo app nem pelo portal.
- Grupos acima de 8, mais de quatro fases entre a classificatória e a final e critérios de
  desempate configuráveis não existem.
- O parceiro campeão não recebe título próprio.
- **A retrospectiva do ano não conta estes jogos.** `year-recap-callable.ts` ainda lê a partida
  por equipe.
- O story de campanha não existe no app para este formato, só o card de campanha do portal.
- **No app do atleta**, a tabela, as fases e as telas de "O que o atleta vê" só aparecem a partir do build
  da loja que levar estas mudanças.
