# Mover dupla entre a chave principal e o qualify — design

## Por quê
Hoje o lado de cada dupla (qualify ou principal) é decidido só pela categoria em que ela se
inscreveu. O organizador não tem como dizer "esta dupla entra direto, esta joga o qualify":
o único caminho é remover a inscrição e inscrever de novo do outro lado.

## O que muda para o organizador
Tela **Inscrições** → gaveta da dupla: botão **"Mover para o qualify"** (dupla na principal) ou
**"Mover para a principal"** (dupla no qualify). Só aparece em categoria com vínculo de qualify.
A confirmação diz o destino, as vagas que sobram lá e, se a dupla já pagou algo e a taxa do
destino é diferente, mostra **já pago × taxa do novo lado × diferença** para acertar à mão.

## Regras (servidor é o gate)
- Lado de destino = a outra categoria do vínculo `tournaments/{id}.qualify`.
- Recusa: categoria sem vínculo; inscrição promovida (`createdVia: "qualify"`); inscrição na
  lista de espera; chave publicada/concluída em qualquer um dos dois lados; destino lotado
  (mesma contagem de ocupação do guard de inscrição: inscrições fora da fila de espera, contra
  `resolveCategoryCapacity`).
- A dupla inteira muda de lado, e a troca é recusada se algum atleta dela já tiver outra
  inscrição no destino (outra dupla ou reserva solo): nenhum atleta fica nos dois.
- Valor já pago fica como está (decisão do dono, 02/12/2026); nada é cobrado nem estornado.
- Todas as travas rodam ANTES de tocar em cobrança (e de novo na transação). Só então a cobrança
  PIX em aberto é cancelada e o `pixPending` marcado `cancelled` (`qualifySideMoved`); o doc
  `paid` fica, porque é o registro do pagamento. A próxima cobrança sai com a taxa do novo lado.

## Dados
- Callable nova `organizerMoveQualifySide({registrationId})`.
- Inscrição: `categoryId` passa a ser o do destino; ganha `qualifySideMovedAt/By`.
- Doc da equipe: `categoryId` atualizado só se apontava para a categoria de origem e é deste
  torneio (doc de equipe pode ser compartilhado entre torneios).
- Documento do torneio **não muda**: `directSpots`, `spots`, `maxTeams` ficam iguais.
- Atletas recebem push "sua dupla foi movida para …" (best-effort).

## Abordagens consideradas
1. **Botão por dupla na gaveta de Inscrições + callable de troca (escolhida)** — reaproveita a
   gaveta que já tem "Mover pra espera" e "Remover"; uma transação, sem apagar nada.
2. Tela de "montar a chave" arrastando duplas entre colunas — mais visual, muito mais código, e
   a seleção em lote não é necessária hoje.
3. Remover + reinscrever automatizado — perde histórico, pagamento e LGPD; descartada.

## Fora do escopo
Seed (`seed-qualify`) continua dividindo pela ordem da lista; tela de categoria sem o botão.
