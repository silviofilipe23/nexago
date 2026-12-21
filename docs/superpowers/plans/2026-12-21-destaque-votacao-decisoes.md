# Votação do destaque — decisões tomadas na execução

Decisões que a execução (planos A–D) tomou onde spec, plano e canvas não respondiam. Cada linha: o que foi decidido — por quê — o que custa se estiver errado.

## Plano a-servidor

- R1: saveTournamentVotingConfig cria/atualiza `votingStandings/{cat}` em `waiting` para cada categoria ligada ainda sem chave publicada (com awardLabel/prizeText/candidates); openCategoryVoting cria o doc se faltar e sempre grava `candidates` — spec exige "Em breve"/W1 com candidatos — se errado, custo: um doc a mais por categoria.
- R2: closeCategoryVoting entrega push best-effort; se `onTournamentMatchCompletedAdvance` não declara os secrets de web push, adicioná-los às opções do trigger — push do vencedor é requisito do spec — custo: redeploy do trigger.
- T1-a: percentages([52,41,22,16,12]) = [36,29,15,11,9] (o exemplo do plano somava 99; o maior resto e a soma 100 do próprio plano vencem) — custo se errado: nenhum, só o teste.
- T1-b: sem disputa de 3º, colocação 3 só para perdedores de semifinal (tipo "semi*" com vencedor na final); quartas ficam 5 — conforme spec "melhor colocação".
- T4-a: "chave publicada" = categoryOps.{cat}.bracketStatus === "published"; "completed" não abre (votação perdida, organizador ligou tarde) — custo: organizador que liga depois da final não tem votação, coerente com "fechou não reabre".
- T4-b: standings `cancelled` = doc mínimo {tournamentId, categoryId, phase:"cancelled", awardLabel, prizeText, updatedAt} sem candidates/números; anúncio usa writer próprio (set completo com candidates + campos de announced, a partir do votingTallies gravado no fechamento).
- T4-c: telefone vazio (phoneIdentityKey "") → sem lock, vota pela conta. Lock de outro uid mas isSameAthlete=false (nascimentos diferentes) → voto permitido sem tocar no lock.
- T4-d: newAccount = firstOpenedAt existe && accountCreatedMs > firstOpenedAtMs (accountCreatedMs nulo conta como nova).
- T4-e: voto pendente de SMS NÃO toma o lock do telefone (e não é bloqueado por ele); o lock só é gravado/checado quando o voto conta. Conta nova só passa a contar com phoneVerified=true, então chega ao lock já confirmada (takeover sobre não confirmada). Impede conta nova sem SMS de "sequestrar" o número de outra pessoa — custo: duas contas novas confirmadas com o mesmo número continuam resolvidas pela regra normal.
- T4-f: categorias omitidas no save mantêm a config; desligar em `waiting` apaga o standings (pode religar); linha "Outros" de finalRows com uid "" — aceitos, B/C/D devem tratar uid "" como linha agregada.
- T5-a: anúncio automático roda no agendador tournamentVotingRecount (que declara secrets WEB_PUSH_*); trigger de partida só fecha (closeCategoryVoting) e manda o push `tournament_voting_closed` à gestão best-effort — se o trigger não tiver os secrets, deliverNotificationToUser grava a notificação in-app e o FCM; web push pode faltar — aceitável para aviso à gestão.
- T5-b: a chave appConfig/tournamentVoting só barra LIGAR na config; votações já abertas correm até o fim mesmo com a chave desligada — desligar a chave não deve apagar votos em andamento — custo: para parar tudo, é preciso desligar categoria por categoria.
- T5-c: push tournament_voting_closed usa url=/organizer/tournaments/{tid} (rota do app) e webUrl=/painel/eventos/{tid}/destaque/{cat} — padrão da casa (url = app, webUrl = portal) e teste-guarda organizer-notification-links — custo: nenhum; planos B/D roteiam por type/webUrl.
- T5-d: voto pendente só vira contado por re-voto; os clientes (planos C e D) DEVEM re-enviar o voto automaticamente logo após a confirmação do SMS (saída `verified` / retorno de showPhoneVerificationSheet) — preserva a proteção T4-e — custo: quem fecha o app no meio do SMS precisa votar de novo; a tela A4 mostra "Confirmar celular" enquanto pendente.
- T5-e: voterCount sai do standings público fora de `open` (candidateCount fica, é estrutural) — restrição global "fora de open, nenhum número" é do spec e vence o contrato — custo: B/C/D não mostram "N votos" na reta final.
- PA-final: a revisão final de toda a branch roda uma vez, depois dos planos A–D (mesmo branch, mesma funcionalidade) — revisar A isolado repetiria o trabalho — custo: problemas de A aparecem mais tarde.

## Plano b-painel-telao-overlay

- RB1: overlayDestaqueView.pct = winners[0].pct (winners carregam uid,name,photoUrl,teamLabel,pct); prêmio dividido → pct null (só nomes + selo) — spec V3 mostra % no caso simples — custo: nenhum.
- RB2: O2 "votos" = soma de athleteVoters+publicVoters dos votingTallies; nunca ler voterCount do standings — T5-e — custo: nenhum.
- RB3: parsers expõem openedAtMs/closedAtMs/announcedAtMs (number|null, de Timestamp/{seconds}/number) — O3 mostra 'Anunciado às HH:mm' — custo: nenhum. Doc ausente → null nos watchers individuais (aceito).
- RB4: guarda do Destaque = dono (tournaments/{id}.managerId == uid) OU staff manager ativo; superadmin fica de fora no painel (rules de votingTallies só liberam dono/manager, a tela quebraria) — custo: suporte precisa entrar como dono para ver o Destaque.
- RB5: QR baixado em PNG (shareQrPngDataUrl, regra do share-qr.ts), menu de categoria quando há várias; link "Configurar" no cabeçalho do O2 aceito (sem ele não se volta ao O1) — custo: um link fora do canvas.
- RB6: assinaturas ampliadas (overlayVotoView com categoryName/tournamentId; overlayDestaqueView com categoryName e teamLabel) e votingLayersOf separado aceitos — mantêm specs existentes intactos — custo: nenhum.

## Plano c-portal-atleta

- RC1: myBallot inclui pendingPhone; voto pendente → estado `choose` com o candidato pré-selecionado e aviso "Confirme seu celular para o voto contar"; confirmar chama castVote → pending_phone → app-phone-verification → re-voto automático (T5-d) — custo: nenhum estado novo no canvas.
- RC2: colegas de equipe = candidates com o mesmo teamId do candidato cujo uid é o do visitante (standings.candidates); visitante fora da categoria → [] — sem leitura extra.
- RC3: nome da categoria e do torneio vêm do doc do torneio (leitura pública, por import() dinâmico); nunca mostrar categoryId cru.
- RC4: estado `unavailable` também para standings ausente e para torneio inexistente (Review Focus 1).
- RC5: em final_stretch, logado → sempre 'final_stretch' (A4: 'placar some, o voto continua'; mostra o voto atual se houver e deixa votar/trocar sem %); deslogado → 'login' (W1 com 'Placar escondido'). closed/announced deslogado → closed_waiting/result (aceito).
- RC6: closedBy só existe no votingTallies (gestão); a tela pública usa frase neutra "A votação fechou." no lugar de "A votação fechou quando a final terminou." — não mente quando fecha pelo prazo — custo: perde o contexto da final.
- RC7: ressalvas aceitas — "Ver o perfil de {nome}" (gênero); "· finalista" e "Você votou" fora por falta de dado; cadastro via redirect pula onboarding como no sorteio (registrar no final review); login sem frase de contexto para /votacao.
- RC8: só-anunciado na página do torneio usa card A1 com tag "Resultado" + "A votação fechou. Veja quem foi eleito." + "Ver resultado"; sem pódios no perfil web, Destaques fica logo abaixo de Conquistas — canvas não cobre — custo: troca de texto.

## Plano d-app

- RD1: VotingBallot carrega pendingPhone; votingScreenState ganha o estado `pendingPhone` (open/final_stretch, ballot pendente em candidato válido) → A5 (voting_pending_phone_view) com "Seu voto em {nome} está guardado e entra assim que o celular for confirmado." e ação que reabre o sheet e re-vota (T5-d). Pendente em quem saiu da categoria → choose. — o app tem a tela A5 no canvas; o portal (RC1) não — custo: um estado a mais.
- RD2: em final_stretch, sempre `finalStretch` (A4: placar some, o voto continua; mostra o voto atual e deixa votar/trocar sem %), exceto ballot pendente → `pendingPhone`.
- RD4: "Como foi decidido" termina com a frase neutra "A votação fechou." (closedBy só no votingTallies).
- RD5: permission-denied/erro no stream do próprio ballot = null (sem voto), sem quebrar a tela; após castVote, invalidar o provider do ballot daquela categoria para reabrir o listener (o doc já existe). A correção da rule fica para a onda final.
- RD6: "Ver o perfil de {primeiro nome}" no lugar de "do" (gênero).
- RD7: link de compartilhar = `$kAthletePortalBaseUrl/votacao/{tid}/{cat}`.
- RD8: A1 em final_stretch sem nomes nem % ("Placar escondido" do canvas) — nomes em ordem vazariam o ranking e leaders só existe em open; textos fora do canvas aceitos (Ver meu voto, Encerrada, Destaque de cada categoria, folha da regra); categoryNames vindo de categoryOffers aceito; chips do topo omitidos — custo: ajuste visual.
- RD9: A5 usa o sheet de telefone existente com botão "Confirmar celular" (não o formulário inline do canvas); A4 mantém a busca; botões em rodapé fixo; telas encerrada/indisponível/erro com textos do portal — reaproveita fluxo de SMS já testado — custo: ajuste visual.
- RD10: botão do R1 "Compartilhar seu destaque" (canvas não tem); card com foto do vencedor único (anel dourado + estrela), estrela do canvas no dividido/sem foto; "DESTAQUE" em caixa alta; erro dos pódios mostra só o erro de hoje; toque no selo abre o R1 — custo: troca de texto/visual.
- RF1: server Minor 3 not changed (would add a new reason to 3 clients); app _localBallot fix (item 17) removes its realistic symptom — custo: re-voto pendente sobre contado continua respondendo "counted" com o candidato antigo.
- RF2: incluídos na onda itens baratos além da triagem (telão awardLabel, inbox do portal, dono antes do staff, card do app com anunciadas sem flag, A5 tenta votar antes do SMS, sobreposição do overlay, monitor da Transmissão, folha de regras, botões do card) — custo: onda maior.
- RF3: item 4 aceito como feito (bracket já completo → sem doc waiting, sobra apagada; não abre-e-fecha para não anunciar "Ninguém votou" com push numa categoria sem votação) — custo: O1 não avisa que nada vai abrir.
- RF4: item 17 aceito como feito (local cede quando o remoto tem o mesmo candidato ou difere do snapshot anterior ao voto) — custo: server Minor 3 segue sem sinal no app.
- RF5: residuais estacionados (sem 2ª onda): custo crescente/serial da cura de waiting (lifecycle.ts:381); título "melhor jogador" do overlay V1/V2; server Minor 3; O1 sem aviso de bracket concluído; ano do selo de 3 jeitos; texto "dividido entre os destaques"; minBuildNumber junto com a flag — ficam para o dono decidir — custo: leituras extras por minuto em torneios abandonados e texto masculino no overlay.

## Pendências estacionadas (não corrigidas nesta branch)

- Leitura da cura de `waiting` cresce e é serial (`functions/src/tournament-voting-lifecycle.ts` ~381): docs `waiting` de torneio apagado ou com chave nunca publicada são relidos todo minuto. Paralelizar e apagar o `waiting` quando o torneio sumir/for cancelado.
- Overlay V1/V2 ainda diz "Vote no melhor jogador da competição" em categoria feminina (`overlay-voto.component.ts`); usar `awardLabel` como no telão.
- Re-voto que sairia pendente sobre voto já contado responde `counted` e mantém o candidato antigo (`tournament-voting-cast.ts` ~131).
- O1 não avisa quando a categoria ligada já tem a chave concluída (nada vai abrir).
- Ano do selo calculado de 3 jeitos (servidor: data do torneio; portal: fuso do aparelho; app: data do anúncio).
- Texto do prêmio dividido ("dividido entre os destaques") do spec não aparece; só o selo "Prêmio dividido".

## Ordem de deploy (DEV `volley-track-dev-4596c`)

1. Índices (`firestore.indexes.json`) e esperar construir: override de grupo `votingStandings.phase` + compostos `votingBallots (categoryId, updatedAt desc)` e `votingAwards (uid, announcedAt desc)`. O agendador `tournamentVotingRecount` roda a cada minuto desde o deploy, mesmo com a chave desligada, e falha sem o índice de grupo.
2. Rules (`wc -c firestore.rules` = 260.667 de 262.144).
3. Functions num deploy parcial, de worktree limpo: `saveTournamentVotingConfig`, `castTournamentVote`, `announceTournamentVoting`, `tournamentVotingRecount` + `generateCategoryBracket`, `publishDrawSession`, `onTournamentMatchCompletedAdvance`.
4. Portais (organizador e atleta) — tudo atrás da chave.
5. Build do app (corte de versão pubspec + pbxproj), lojas, e só então a chave: `cd functions && node scripts/set-tournament-voting-flag.js --project volley-track-dev-4596c --enabled true --yes` (de preferência junto com o `minBuildNumber`, porque builds antigos não têm a rota do push de resultado).
