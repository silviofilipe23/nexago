# Notas das rules do Firestore

Explicações longas que saíram do `firestore.rules` para o arquivo caber no limite de
256 KiB das rules (o deploy recusa acima de 262.144 bytes). Cada seção é apontada por um
comentário curto no ponto da regra.

## Nível só sobe

Regra `athleteLevelRanks()` e vizinhas, no bloco de `users`.

O próprio atleta nunca reduz um nível já salvo — nem os legados
(`level`, `sportProfile.level`, que clientes antigos ainda escrevem)
nem o canônico por esporte (`sportOnboarding.levelsBySport`, única
escrita dos clientes novos). Downgrade só via super admin (suporte).
Primeira definição é livre (campo ausente/valor desconhecido →
rank -1); sobrescrever nível conhecido por valor inválido é bloqueado.

JANELA DE CORREÇÃO (15/08/2026): o ratchet POR ESPORTE só passa a
valer depois que `sportOnboarding.levelLocked.{SPORT_CODE}` vira
`true` — gravado só pelo trigger de backend na 1ª inscrição ativa
naquele esporte (Task 1, `functions/src/tournament-level-lock.ts`).
Antes do lock o dono pode descer livremente naquele esporte
(autocorreção da autoavaliação inicial). Os campos legados globais
(`level`, `sportProfile.level`) NÃO têm granularidade por esporte,
então continuam ratcheted SEMPRE, lock ou não. O dono nunca escreve
o próprio lock — só o backend (`levelLockedUnchanged()` abaixo).
Escada de 7 níveis para TODOS os esportes: Iniciante 1/2 (0/1),
Intermediário 1/2 (2/3), Avançado 1/2 (4/5), Open (6). Em 15/08/2026
open foi renumerado de 5→6 (rank 4, antes vago, passou a Avançado 1)
para abrir os dois degraus de Avançado; a partir daqui a numeração é
fixa por compatibilidade com athleteRatings.levelRank — não reordenar
de novo. Legados se comportam como o degrau inferior do split
(iniciante→0, intermediario→2).
Lookup por map literal (barato) em vez de cadeias de `in` sobre listas:
a guarda roda para 10 esportes por update e a versão com ternários
estourava o limite de expressões avaliadas por request. O literal é
montado UMA vez por request (`let ranks` em athleteLevelsNotDowngraded,
que o rules avalia sob demanda e reaproveita) e desce por PARÂMETRO até
cada comparação. Medido no emulador em 17/08/2026: com o literal dentro
da função que rankeia, 5 esportes alterados numa tacada já estouravam o
teto — e QUALQUER negação estourava, mesmo em perfil de um esporte só,
porque o caminho negado ainda paga os ramos `isSuperAdmin()` /
pré-cadastro e o match seguinte. Montando uma vez: 9 esportes (10 com
padel, depois da função única `sportLevelOk` — medido em 05/10/2026) mais os
dois legados globais cabem, e a negação volta a vir da regra.