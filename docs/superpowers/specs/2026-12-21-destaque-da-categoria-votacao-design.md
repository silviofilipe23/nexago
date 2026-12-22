# Destaque da categoria: votação do "Melhor jogador/jogadora da competição"

**Data:** 2026-12-21 · **Status:** aguardando aprovação do dono. As telas foram aprovadas pelo dono no canvas
[nexaGO · Votação do destaque da categoria](https://claude.ai/artifact/CCHnQjoxAVjtcdtZ1AV2m1)
(app, resultado, painel, telão, portal e overlay). Os códigos de tela citados aqui (A1, O2, V1…)
são os do canvas.

## Por quê

Os organizadores já premiam um destaque por categoria, fora do sistema. Na premiação de
referência, cada categoria tem "Melhor jogador(a) da competição" com prêmio em dinheiro e
medalha (R$ 200,00 em Iniciante e Intermediário M/F, R$ 100,00 no Open Feminino de 12 duplas),
entregue na arena junto com o pódio. Hoje esse nome sai da cabeça de alguém.

A votação põe essa escolha no nexaGO: atletas e torcida votam, o voto de quem jogou a
categoria pesa mais, o resultado sai antes da premiação e o vencedor ganha um selo público e um
card para compartilhar. Para a nexaGO, cada votação é um motivo para o atleta chamar a torcida,
e a torcida precisa de conta para votar.

O torneio de estreia ainda não tem data. O lançamento é **completo e simultâneo**: app, portal
do atleta, painel do organizador, telão e overlay entram juntos, sem estreia antecipada pela web.

## Objetivos

- Um destaque **por categoria**, eleito por votação, com resultado pronto antes da premiação.
- Voto de atleta da categoria vale mais que o do público, numa regra que cabe numa frase.
- Votar leva poucos toques no app e funciona pelo QR code sem o app instalado.
- O organizador liga, acompanha e anuncia sem fazer conta nem planilha.
- A transmissão (telão e overlay) chama a torcida para votar.

## Fora do escopo

- XP, pontos de ranking ou qualquer efeito da vitória no nível do atleta.
- Movimentar o dinheiro do prêmio: o pagamento é do organizador, como nos outros prêmios.
- Votação em ligas, em categorias de qualify ou por partida (o `MatchDetailMvpCard` continua mock).
- Peso configurável: o multiplicador é fixo pela plataforma.
- Reabrir uma votação fechada.

## O que não pode acontecer (anti-objetivos)

- **Vazar quem está na frente na reta final.** Esconder só na tela não basta: o número não pode
  estar em nenhum documento que o público consiga ler.
- **O organizador, ou qualquer pessoa, ver em quem cada um votou.** O voto é secreto.
- **Contas criadas em massa decidirem o resultado.**
- **O resultado ficar público antes da entrega na arena**, inclusive pela transmissão.

## As regras

Decididas pelo dono (não reabrir):

1. **Um vencedor por categoria**, a pessoa, não a dupla ou equipe. Única exceção: empate que
   sobrevive aos critérios de desempate (ver abaixo), em que o prêmio é dividido.
2. **Peso:** voto de atleta da categoria vale **3**; voto do público vale **1**.
3. O peso 3 vale **só na categoria em que o atleta joga**. Nas outras ele vota como público.
4. **Fecha sozinha quando a final da categoria é concluída no sistema** (placar da final lançado).
5. O destaque é **entregue na arena com a premiação**; prêmio em dinheiro + medalha, escrito pelo
   organizador.
6. **Proteção do voto:** conta que já existia antes da abertura vota direto; conta criada durante a
   votação só vota depois de confirmar o celular por SMS.

Propostas da sessão, mostradas nas telas aprovadas:

- **Votação desligada por padrão.** O organizador liga por torneio e escolhe as categorias (O1).
- **Nome do prêmio** escrito pelo organizador ("Melhor jogador da competição"). Em categoria
  feminina vira "jogadora" sozinho, pelo `genderType` da categoria; em mista o organizador escreve
  o texto.
- **Prêmio por categoria** em texto livre ("R$ 200,00 + Medalha"), mostrado a quem vota.
- **Candidatos** são os atletas das equipes **pagas** da categoria (`registrationPaid`), incluindo
  trio, quarteto e quinteto (`memberUids`). Qualify não tem destaque próprio: quem só jogou o
  qualify e não entrou na chave principal vota como público.
- **Quem vota:** qualquer conta nexaGO logada, uma vez por categoria. Ninguém vota em si mesmo nem
  em quem joga na mesma equipe.
- **Voto trocável** até a votação fechar. **Voto secreto.**
- **Abertura:** quando a chave da categoria é publicada (`categoryOps.{id}.bracketStatus` vira
  `published`). Se o organizador ligar a votação com a chave já publicada, abre na hora.
- **"Antes da abertura"** = antes da **primeira** abertura de votação do torneio (`firstOpenedAt`),
  comparado com a criação da conta no Auth (`metadata.creationTime`).
- **Um voto por celular, por categoria**, pela chave de telefone normalizado que a trava de conta
  gêmea já usa (`phoneIdentityKey`, com a mesma exceção de nascimentos diferentes para pai e filho
  que dividem o número). *Decisão do construtor do doc:* se o celular já votou por outra conta, o
  voto novo é recusado ("Este celular já votou nesta categoria"), **a não ser** que a conta nova
  tenha o número confirmado por SMS e a antiga não: aí o voto passa para a conta confirmada e o da
  outra é descartado. Isso impede alguém de digitar o número de outra pessoa para gastar o voto
  dela. Conta antiga sem telefone no cadastro vota pela conta.
- **Parcial em % dos pontos** enquanto aberta. **Some quando os dois finalistas estão definidos**
  (a partida final tem as duas equipes); daí até o fechamento é a "reta final" (A4, V2). O
  organizador continua vendo (O2).
- **Rede de segurança:** sem placar da final, fecha à meia-noite (SP) do último dia do torneio.
  Os cinco formatos de chave (`groups_knockout`, `single_elimination`, `double_elimination`,
  `king_of_court`, `round_robin`) têm partida final reconhecida por `isFinalMatchType`, então o
  fechamento pela final vale em todos.
- **Resultado:** o organizador recebe o vencedor por push no fechamento. O resultado fica público
  quando ele marca "Marcar como anunciado" (O3), ou sozinho **2 horas** depois do fechamento.
- **Desempate:** mais votos de atleta; depois, a melhor colocação na categoria. **Se ainda
  empatar, o prêmio é dividido (decisão do dono):** todos os empatados são destaques da categoria.
  Colegas de equipe e semifinalistas sem disputa de 3º dividem a colocação, então esse caso existe.
- **Depois do anúncio:** selo público no perfil (R2), card para compartilhar em Stories e Feed (R3),
  aviso para quem votou, destaque na página do torneio, card para o organizador baixar (O3).
- **Transmissão:** QR code no telão (T1); no overlay, chamada da votação em ciclo (V1), versão sem
  parcial na reta final (V2) e destaque eleito só depois do anúncio (V3). Tudo ligado pela tela
  Transmissão (C1), nunca pela tela do ar.
- **Regra escrita** na tela de votação e num texto pronto para o regulamento (O1).
- *Decisão do construtor do doc:* **mudanças depois de abrir.** Nome do prêmio e texto do prêmio
  podem ser editados até o fechamento. Desligar a votação de uma categoria aberta é permitido e
  **cancela** a votação dela (fase `cancelled`): some de todas as telas, os votos ficam guardados
  só para auditoria e não volta a abrir, como qualquer votação fechada. Ligar uma categoria nova
  com a chave publicada abre na hora.
- *Decisão do construtor do doc:* **"o organizador"** é a gestão do torneio (dono e gestores,
  como nas outras telas de gestão). Só ela lê a apuração (`tallies`), recebe o push do vencedor,
  configura e anuncia. O papel Mídia opera os gráficos da transmissão, que só leem documentos
  públicos, e não vê a apuração.

### Prêmio dividido

Quando o empate sobrevive aos dois critérios, todos os empatados são destaques da categoria:

- Cada um recebe o selo no perfil (R2), o próprio card para compartilhar (R3) e o aviso.
- R1, O3, o telão e o V3 mostram os nomes juntos, com o selo "Prêmio dividido". O canvas aprovado
  só desenha o caso de um vencedor; o caso dividido segue o mesmo layout com os nomes empilhados.
- O texto do prêmio aparece uma vez com "dividido entre os destaques". Quanto cada um recebe e a
  medalha extra são do organizador; a nexaGO não calcula valores.
- O push do fechamento ao organizador avisa que houve empate e o prêmio será dividido.
- O texto para o regulamento (O1) inclui a regra: "Persistindo o empate, o prêmio é dividido."

## Caminhos de construção considerados

Como contar os votos e publicar a parcial:

1. **Contar na hora:** cada voto soma, numa transação, no placar da categoria. A parcial é
   instantânea, mas no pico do QR do telão dezenas de votos disputam o mesmo documento, e parte
   deles falha e precisa de nova tentativa.
2. **Guardar cada voto e recontar a cada minuto (escolhido pelo dono).** Cada voto é um documento
   próprio, sem disputa. Uma função agendada recalcula a parcial das categorias abertas a cada
   minuto, e a apuração final é feita no fechamento, lendo os votos um a um. A parcial atrasa até
   1 minuto, o que serve para app, telão e overlay, e o resultado pode ser conferido depois.
3. **Recontar a cada voto (gatilho):** parcial instantânea, mas cada voto relê todos os outros, o
   custo cresce rápido e a disputa no placar continua.

## Desenho

### Dados (Firestore)

Tudo da votação mora em documentos próprios, **fora do doc do torneio**: escrever em
`tournaments/{id}` dispara `community-feed` e `search-keywords-sync` e acorda todo listener do
torneio (mesma lição do `broadcast/control`).

| Documento | Conteúdo | Quem lê | Quem escreve |
|---|---|---|---|
| `tournamentVoting/{tournamentId}` | configuração: ligada, nome do prêmio, categorias com votação e prêmio; `firstOpenedAt` | público | só servidor (callable do organizador) |
| `tournamentVoting/{tid}/standings/{categoryId}` | fase (`waiting`, `open`, `final_stretch`, `closed`, `announced`, `cancelled`), parcial em % (top 3 + "outros N") só na fase `open`, total de votantes; depois do anúncio, o vencedor e o "Como ficou" (R1) | público | só servidor |
| `tournamentVoting/{tid}/tallies/{categoryId}` | apuração completa: pontos, votos de atleta e de público por candidato, colocação, horário do fechamento | gestão do torneio | só servidor |
| `tournamentVoting/{tid}/ballots/{categoryId}_{uid}` | candidato, peso, chave de telefone, pendente de SMS, horários | o próprio votante | só servidor |
| `tournamentVoting/{tid}/phoneLocks/{categoryId}_{phoneKey}` | uid dono do voto daquele celular | ninguém | só servidor |

- O documento público de parcial **não leva número nenhum** fora da fase `open`. Na reta final o
  app, o portal, o telão e o overlay leem só a fase.
- O organizador vê a apuração (O2, O3) pelo `tallies`, que não tem a ligação voto→votante: o
  painel mostra pontos por candidato, nunca quem votou em quem.
- `ballots` com leitura só do dono, para o app mostrar "seu voto" (A3, R1).

### Servidor (Cloud Functions)

- **`saveTournamentVotingConfig`** (callable, gestão do torneio): valida e grava a configuração.
  Ligar com a chave já publicada abre a categoria na hora.
- **Abertura:** no gatilho de atualização do torneio, quando `categoryOps.{id}.bracketStatus` vira
  `published` numa categoria com votação ligada, a fase vai para `open` e `firstOpenedAt` é gravado
  se ainda não existir.
- **`castTournamentVote`** (callable, qualquer conta logada): confere a fase `open` ou
  `final_stretch`, que o candidato é atleta pago da categoria e não é o próprio votante nem colega
  de equipe, calcula o peso (3 se o votante é candidato da categoria, 1 se não), confere a regra da
  conta nova (criada antes de `firstOpenedAt` ou com `phoneVerified`) e, numa transação, grava o
  voto e o `phoneLock`. Conta nova sem SMS: o voto é gravado como **pendente** e não entra na
  contagem até o celular ser confirmado (A5). A checagem de criação da conta reaproveita o
  `account_before` do Sorteio (`raffles.ts`, `raffle-eligibility.ts`).
- **Recontagem a cada minuto** (`onSchedule`): para cada categoria em `open` ou `final_stretch`,
  lê os votos, descarta pendentes e votos em quem deixou de ser candidato, grava `tallies` e,
  se a fase for `open`, a parcial pública. Também faz as transições por tempo: `open` →
  `final_stretch` quando a final tem as duas equipes; fechamento pela rede de segurança da
  meia-noite (reaproveitar `tournamentOverAtMs`); `closed` → `announced` 2 horas depois do
  fechamento. Sem categoria aberta, o custo é uma consulta por minuto.
- **Fechamento pela final:** no mesmo ponto em que o servidor registra o campeão
  (`tryCompleteTournamentAfterFinal` em `organizer-match-ops.ts`, que grava
  `bracketStatus: "completed"`), a categoria com votação aberta é apurada lendo todos os votos,
  vai para `closed` e o organizador recebe o push com o vencedor. Fechou não reabre, mesmo se o
  placar da final for corrigido.
- **`announceTournamentVoting`** (callable, gestão): fase `announced`, grava o vencedor no
  documento público, dispara o aviso para quem votou e libera selo, card e gráfico V3.
- **Funções puras com teste**: peso, elegibilidade do votante, conjunto de candidatos, apuração,
  desempate (com a lista de vencedores quando o prêmio é dividido), transição de fase. Mesmo padrão do `overlay-doacao-cycle.ts` e do
  `tournament-completion.ts`.

### App (Flutter)

- **A1:** card da votação na página do torneio, dentro da categoria, com as outras categorias.
- **A2–A4:** tela de votar, voto registrado (com compartilhar o link) e reta final.
- **A5:** confirmação do celular por SMS antes de votar, reaproveitando o fluxo de verificação
  existente (`confirmPhoneVerification`).
- **R1:** resultado da votação; **R2:** selo "Melhor jogador(a) da competição" no perfil público,
  junto dos pódios (`athlete_podiums.dart`); **R3:** card para compartilhar (Stories/Feed).
- Push do aviso ao votante abre R1.

### Portal do atleta (web)

- **W1:** link aberto sem login (QR do telão e do overlay); votar pede entrar ou criar conta.
- As mesmas telas do app em versão web: votar, voto registrado, reta final, SMS, resultado e selo
  no perfil público.
- **O link do QR precisa de rota no app também.** Os App Links reivindicam prefixos como
  `/torneios`: no celular com o app instalado o link abre o app, e um caminho sem rota no app vira
  beco sem saída.

### Painel do organizador (web)

- Item novo **Destaque** no menu do torneio: **O1** ligar e configurar (com "Copiar texto para o
  regulamento"), **O2** acompanhar por categoria (com "Baixar QR code" e "Abrir no telão"), **O3**
  votação encerrada (vencedor, tabela de pontos, "Marcar como anunciado", "Baixar card do
  destaque", reaproveitando `painel/share/share-canvas.ts` e os cards de pódio).
- **Telão (T1):** QR code, prêmio e parcial; na reta final, "Placar escondido · resultado na
  premiação".
- **Transmissão (C1):** dois gráficos novos no registro `broadcast-graphics.ts`, no grupo
  "Votação do destaque": "Chamada da votação" (chave + "Mostrar agora") e "Destaque eleito" (só
  "Mostrar agora" por categoria, travado até o anúncio). Operam a gestão e o papel Mídia.

### Overlay da transmissão

- **V1** chamada da votação no canto superior direito, com QR code, prêmio e parcial da categoria
  da partida que está no ar; **V2** a mesma sem parcial na reta final; **V3** faixa do destaque
  eleito.
- O overlay continua só exibindo e lendo documentos públicos (`standings` e configuração).
- Ciclo da chamada: entra sozinha por **20 s a cada 5 min**, no mesmo canto do QR de doação; o ciclo
  alterna os dois e nunca mostra os dois juntos (estender `overlay-doacao-cycle.ts`).
- A chamada sai do ar sozinha quando a votação da categoria fecha.

### Lançamento

Lançamento único. Como o app depende da loja, o portal, o painel, o overlay e as funções vão para
o ar antes, mas **escondidos** por uma chave em `appConfig` (mesmo padrão dos brindes de
aniversário): enquanto ela estiver desligada, o item "Destaque" não aparece no painel e nenhum
organizador consegue ligar uma votação. A chave é ligada quando o build do app com as telas
estiver live nas duas lojas. Quem estiver num app antigo vota pelo portal (QR ou link).

## Decisões deixadas para quem constrói

- Nomes finais de coleções, campos e funções (os da tabela acima são sugestão).
- Como a recontagem acha as categorias abertas (consulta por fase ou índice próprio).
- Como o voto pendente de SMS passa a valer: na recontagem ou num gatilho da verificação.
- Animações, ordem dos commits e divisão em PRs.
- Testes: funções puras com unidade, rules com o emulador, widgets no Flutter e specs no Angular.
