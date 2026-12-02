# Remanejamento principal ↔ qualify por nível, na tela Equipes — design

## Por quê
A troca de lado de uma dupla (#1372) move uma dupla por vez e respeita a vaga do destino: com a
principal e o qualify cheios, nada se move. E a regra do dono é de nível: **as equipes de maior
habilidade garantem vaga na principal até ela encher; só depois as demais vão para o qualify.**

## O que muda (tela Equipes = `categorias/:catId/duplas`, na principal e no qualify)
1. **"Distribuir por nível"** (cabeçalho): junta as duplas dos dois lados, ordena pela pontuação
   de nível e põe as primeiras nas vagas diretas até encher; as demais vão para o qualify.
   Prévia do servidor (quem sobe, quem desce, com pontuação e diferença de taxa) → confirmar →
   aplica tudo numa transação. **Sempre segue a pontuação.**
2. **"Trocar com…"** (gaveta da dupla): escolhe uma dupla do outro lado e as duas trocam de lugar
   ao mesmo tempo — funciona com os dois lados cheios. Se a troca puser na principal uma dupla de
   pontuação **menor** que a que vai para o qualify, a confirmação **avisa e deixa trocar**
   (decisão do dono, 02/12/2026).

## Regras
- Pontuação = a do portal/sorteio (`teamStrength` em `functions/src/draw-pots.ts`, gêmea de
  `team-level-score.ts`): soma dos níveis declarados; rating composto desempata; dupla sem nível
  vai por último. Empate total: quem já está na principal fica, depois quem se inscreveu antes,
  depois o id (ordem reproduzível).
- Fora do remanejamento: lista de espera e vaga conquistada no qualify (`createdVia: "qualify"`).
- Travas de #1372 continuam: chave publicada/concluída em qualquer lado bloqueia; na troca, atleta
  que já tem outra inscrição do lado de destino bloqueia.
- Distribuição: principal recebe até `maxTeams` (descontadas as promovidas); o resto precisa caber
  no `maxTeams` do qualify, senão recusa. Principal sem limite de vagas recusa (senão "encher a
  principal" esvaziaria o qualify). Atleta de dupla movida que já tem outra inscrição do lado de
  destino (fila de espera inclusive) recusa, como na troca.
- Portal: inscrição legada (nome da categoria no lugar do id) é reconhecida; dupla paga que está
  na fila de espera não ganha "Trocar com…" (o `paymentStatus` esconde a fila — usa `waitlist`).
- Aplicar confere que o plano é o mesmo da prévia (`expectedMoves`); se as inscrições mudaram no
  meio, recusa com "revise a prévia".
- Dinheiro: igual a #1372 — valor pago fica, PIX aberto das duplas movidas é cancelado e marcado
  `cancelled`, a confirmação mostra a diferença de taxa.

## Dados
Só `categoryId` (inscrição e equipe deste torneio) + `qualifySideMovedAt/By`. O torneio não muda.

## Abordagens consideradas
- **Distribuição automática + troca manual (escolhida).**
- Só troca manual: não garante a regra de nível. Só automática: sem ajuste fino para dupla sem
  nível declarado ou nível errado.
- Prévia calculada no portal: descartada — o portal e o servidor leem perfis por caminhos
  diferentes; a prévia vem do servidor, que é quem aplica.
