# Grupos + mata-mata: classificação pelas melhores campanhas

**Data:** 2026-12-11 · **Status:** aprovado pelo dono na conversa

## Por quê

No formato grupos + mata-mata o organizador só escolhe "N classificados por
grupo". Com 6 grupos (33 duplas) isso dá 12 ou 18 classificados, nunca 16. O
organizador quer oitavas de final cheias com as 16 melhores campanhas do
torneio, cruzando 1×16, 2×15… pela ordem da campanha.

## O que muda

Um segundo modo de classificação para o mata-mata, escolhido pelo organizador:

- **Por grupo** (como hoje): `qualifiersPerGroup` por grupo.
- **Melhores campanhas**: `overallQualifiers = K` (4, 8, 16 ou 32, até o número
  de duplas). Passam as K melhores de UMA classificação geral com todas as
  duplas, sem olhar a colocação no grupo — um 3º de um grupo pode passar no
  lugar de um 2º de outro.

### Regras do modo "melhores campanhas"

- Classificação geral: mesmos critérios da comparação entre grupos que já
  existe, sempre por MÉDIA por jogo (grupos têm tamanhos diferentes):
  vitórias → saldo de sets (só em placar por sets) → saldo de pontos →
  pontos feitos. Empate total: melhor colocação no próprio grupo, depois a
  ordem dos grupos.
- Duas duplas do mesmo grupo nunca ficam invertidas em relação à tabela do
  grupo (lá o confronto direto desempata antes dos pontos feitos): as posições
  que o grupo conquistou na geral são mantidas, e a ordem entre as duplas dele
  segue a tabela do grupo.
- W.O. conta como jogo disputado com 0 × 0 pontos, igual à tabela do grupo.
- Chave: eliminatória simples semeada, K vagas, sem folgas (K é potência
  de 2). Vaga `{overall: n}`, texto "Melhor campanha", "2ª melhor campanha"…
  Cruzamento padrão de cabeças: 1×K, 2×(K−1)…
- A ordem é exata: a troca que evita reencontro de grupo NÃO roda neste modo.
- Correção de placar de grupo antes de o mata-mata começar refaz as vagas;
  depois, só marca `qualifierDrift` (regra já existente das vagas por campanha).

### Onde o valor mora

- `tournaments/{id}.categories[].overallQualifiers` (0/ausente = por grupo).
- `categoryOps[cat].bracketConfig.overallQualifiers` na chave publicada.
- A callable `generateCategoryBracket` lê `bracketConfig.overallQualifiers`
  quando o cliente manda `bracketConfig`; sem `bracketConfig`, cai na categoria.
- Sorteio ao Vivo: a sessão copia o valor da categoria (`config.overallQualifiers`)
  e repassa na publicação.

### Retrocompatibilidade (app já nas lojas)

O app só conhece `qualifiersPerGroup`. Neste modo a chave publicada grava
`bracketConfig.qualifiersPerGroup = ceil(K / grupos)` (limitado ao menor
grupo) só como valor de compatibilidade. Efeitos conhecidos no app até um
build novo: "Top N de cada grupo avançam" e zona verde por grupo; uma dupla
classificada abaixo de N no grupo vê "eliminada" no Focus até o jogo ser
chamado. Os portais leem `overallQualifiers` e mostram o texto certo.

## Abordagens consideradas

1. **Classificação geral pura (escolhida pelo dono).** É o pedido literal.
2. **N por grupo + melhores da colocação seguinte** (2 por grupo + 4 melhores
   3ºs). Protege quem ficou no topo do grupo e não gera "eliminada" falso no
   app, mas não é "as 16 melhores campanhas". Descartada pelo dono.
3. **Sem código: 8 grupos × 2.** Dá 16, mas com grupos menores e cruzamento
   fixo (1ºA × 2ºH), não 1×16 por campanha.

## Fora do escopo

- App Flutter (leitura do modo novo e telas do organizador no app).
- K fora de potência de 2 (folgas) neste modo.
- Formatos existentes: nada muda.
