# NexaGO — Monetização: sem mensalidade, taxa sobre o que passa pela plataforma

> Modelo de cobrança do NexaGO para arenas, centros de treinamento (CTs), professores e
> organizadores. Fonte da verdade é sempre o código citado em cada seção; este documento resume.
>
> Última atualização: 07/12/2026.

---

## Sumário

1. [Visão geral](#1-visão-geral)
2. [Quem paga o quê](#2-quem-paga-o-quê)
3. [Arenas](#3-arenas)
4. [Centros de treinamento](#4-centros-de-treinamento)
5. [Professor independente](#5-professor-independente)
6. [Torneios (organizadores)](#6-torneios-organizadores)
7. [Cartão de crédito](#7-cartão-de-crédito)
8. [Saques](#8-saques)
9. [Modelo comercial 2027 (rascunho)](#9-modelo-comercial-2027-rascunho)
10. [Como voltar a cobrar por plano](#10-como-voltar-a-cobrar-por-plano)
11. [Referências de código](#11-referências-de-código)

---

## 1. Visão geral

**Decisão de 24/11/2026 (PR #1342): o sistema não tem mensalidade.** Toda arena e todo CT usam
todas as funções, sem trava nem limite por plano. O NexaGO ganha **só nos pagamentos que passam
pela plataforma**, no estilo marketplace (iFood): listar e operar é grátis, a receita é um
percentual sobre o que o cliente recebe online.

Consequências práticas:

- **Cadastro não é receita.** A métrica é o volume pago pela plataforma (GMV): reservas, planos de
  horário, mensalidades de aula, cobranças do CRM, clubinho e inscrições.
- A taxa é sempre **descontada do recebedor** (arena/CT/professor/organizador recebe líquido). O
  atleta paga o preço anunciado, exceto quando a regra do torneio põe a taxa por cima (seção 6) e
  no acréscimo do cartão (seção 7).
- Pagamento feito fora do app (dinheiro, Pix direto) não gera taxa. O produto precisa tornar o
  caminho pelo app o mais fácil: cobrança automática, multa e juros, bloqueio de inadimplente,
  reserva que só confirma paga e conciliação pronta.

---

## 2. Quem paga o quê

| Cliente | Mensalidade | Taxa NexaGO (padrão) | Editável sem deploy? |
|---|---|---|---|
| **Arena** | Nenhuma | 8% sobre o recebido online (5% no clubinho), piso R$ 1,50 | Sim: backoffice › Arenas › Taxas, com exceção por arena e produto |
| **Centro de treinamento** | Nenhuma | 5% sobre as cobranças online das mensalidades | Não: constante no código |
| **Professor independente** | Nenhuma | 5% sobre as cobranças aos alunos | Não: constante no código |
| **Organizador de torneio** | Nenhuma | 8% por inscrição, piso R$ 1,50 | Sim: backoffice › Torneios › Taxas, com exceção por torneio e comissão por organizador |
| **Atleta** | — | Não paga taxa NexaGO; no cartão paga o processamento e a antecipação | Taxas do cartão vêm da conta Asaas |

---

## 3. Arenas

### 3.1 Funções liberadas

Uma chave por camada, todas ligadas:

| Camada | Chave | Arquivo |
|---|---|---|
| Functions | `ARENA_FEATURES_UNLOCKED` + `arenaFeatureTier` (toda arena = Elite) | `functions/src/arena-entitlement.ts` |
| Rules | `arenaFeaturesUnlocked()` | `firestore.rules`, `storage.rules` |
| App | `kArenaFeaturesUnlocked` | `nexago_app/lib/features/arena/domain/arena_plan.dart` |
| Portal da arena | `ARENA_FEATURES_UNLOCKED` | `frontend/projects/arena/src/app/painel/data/arena-plan.model.ts` |

Com as chaves ligadas: PDV/comandas, estoque, promoções, equipe e cargos, acesso por área, horários
fixos, relatórios, clubinho, aulas e quadras ilimitadas valem para todas as arenas. Dono, equipe,
cargo e área continuam sendo exigidos nas rules. O menu "Planos" do portal, o atalho "Plano" e o
banner de cobrança do app não aparecem.

### 3.2 Taxa sobre o que a arena recebe online

Produtos taxados (`ARENA_FEE_PRODUCTS`): **reservas** (avulsa e cota de amigo), **planos de
horário**, **aulas**, **cobranças do CRM** (mensalista, pacote) e **clubinho**.

Cascata (`resolveArenaFeePercent`, em `arena-fees.ts`), da mais específica para a geral:

1. **Exceção da arena** para aquele produto (`arenaFees/{arenaId}`), vigente se `until` estiver
   vazio ou ainda não tiver passado (data civil de SP). Motivos: Parceria comercial, Campanha de
   lançamento, Arena piloto, Correção de cadastro.
2. **Padrão da plataforma** (`appConfig/arenaFees`): clubinho tem % próprio; os demais seguem a
   tabela pelo **plano pago titular** da arena.

| Plano pago titular | Taxa padrão |
|---|---|
| Sem plano (o caso normal agora) | **8%** |
| Starter | 8% |
| Pro | 6% |
| Elite | 5% |
| Clubinho (qualquer plano) | 5%, sem piso |

- **Piso:** R$ 1,50 por transação (`FEE_FLOOR_REAIS`), nunca maior que o próprio valor. Taxa 0%
  isenta de vez, sem piso.
- **Faixa aceita:** 0 a 20%, até duas casas decimais.
- Mudar a taxa só vale para pagamentos confirmados depois da mudança. Histórico em `arenaFeesLog`.

> **Arena Fundadora / campanha de lançamento:** use a exceção por arena (motivo "Campanha de
> lançamento", com `until`) para dar taxa reduzida sem deploy.

### 3.3 Planos pagos (Starter / Pro / Elite)

Continuam no código (`functions/src/arena-plans.ts`, cobrança recorrente Asaas em
`arena-subscription.ts`), mas **não são oferecidos** no app nem no portal. Com as funções liberadas,
um plano pago só muda dinheiro:

| | Starter | Pro | Elite |
|---|---|---|---|
| Mensal | R$ 99 | R$ 249 | R$ 499 |
| Anual | R$ 1.080 | R$ 2.736 | R$ 5.484 |
| Taxa padrão | 8% | 6% | 5% |
| Tarifa de saque | R$ 1,75 | R$ 1,75 | isento |

Ativação única de R$ 97 na primeira assinatura (`ACTIVATION_FEE_CENTS`). Tiers legados:
`parceiro` é lido como `elite`; `essencial` (grátis extinto) é lido como "sem plano".

A titularidade do plano pago (`arenaEntitledTier`) segue valendo para taxa e saque: `active` tem;
`overdue` tem por 7 dias após `planActiveUntil`; `canceling` tem até `planActiveUntil`; o resto
não. O job `finalizeLapsedArenaPlans` (`arena-plan-sweeper.ts`) encerra planos vencidos.

> Pode fazer sentido oferecer de novo um plano sem taxa para arenas de alto volume, onde o
> percentual passa a pesar mais que uma mensalidade. Hoje não há tela para isso.

---

## 4. Centros de treinamento

- **Sem mensalidade do sistema.** A "Assinatura NexaGO" no backoffice (Centros) é só um registro
  manual de plano, situação e fatura (`setTrainingCenterSubscription`), sem cobrança automática.
  Neste modelo, fica sem cobrança.
- **Taxa:** 5% sobre as mensalidades dos alunos cobradas online
  (`CENTER_CHARGE_FEE_PERCENT`, em `training-center-billing-model.ts`). O restante vai para o CT
  pelo split do Asaas.
- A cobrança é recorrente por matrícula mensal ativa (`training-center-subscription-model.ts`):
  vencimento fixo ou na data de entrada, primeiro mês proporcional ou cheio, multa e juros,
  pendência no check-in após 20 dias e suspensão após 45 (configuráveis pelo CT).
- **É a receita mais previsível do modelo:** mensalidade de aluno é recorrente e cobrada todo mês
  sem esforço do CT.

---

## 5. Professor independente

- **Sem mensalidade.** Taxa de **5%** sobre as cobranças aos alunos
  (`PROFESSOR_CHARGE_FEE_PERCENT`, em `professor-wallet-model.ts`), com multa de 2% e juros de 1%
  ao mês para o aluno em atraso.
- O professor recebe por subconta Asaas (`professor-wallet.ts`).

---

## 6. Torneios (organizadores)

Cascata (`resolveTournamentFeeRule`, em `tournament-fees.ts`):

1. **Exceção do torneio** (`tournamentFees/{tournamentId}`): modo padrão, personalizado ou isento,
   com `until`. Motivos: Parceria comercial, Evento beneficente, Campanha de lançamento, Correção
   de cadastro.
2. **Comissão negociada** no cadastro do organizador (`organizers/{uid}.commissionPercent`, 0 a
   20%), com o piso do padrão.
3. **Padrão da plataforma** (`appConfig/tournamentFees`): **8%** com piso de **R$ 1,50**
   (teto do piso: R$ 20).

**Quem paga** (`payer`): o organizador (desconto no repasse; padrão), o atleta (taxa por cima do
preço) ou dividido (metade por cima, metade no repasse). Com comissão do cadastro do organizador,
quem paga é sempre o organizador. A regra é congelada na confirmação do pagamento: mudar a taxa só
vale para novas inscrições.

O organizador recebe na carteira (`organizerWallets/{uid}`) o bruto menos a taxa e saca por Pix
(seção 8). Tela no app: `organizer_financial_page.dart`. Pagamentos só pelo Asaas; o caminho
Mercado Pago está desativado.

---

## 7. Cartão de crédito

No cartão, o atleta paga por cima o **processamento** (R$ fixo + %) e a **antecipação** (% ao mês
proporcional aos dias até o recebimento), lidos da conta Asaas (`GET /v3/myAccount/fees`). Sem
resposta do Asaas, valem R$ 0,49 + 2,99%, 1,25% ao mês e D+32. O recebedor fica no preço; a taxa
NexaGO incide sobre o preço, não sobre o acréscimo. Código: `card-anticipation-fee.ts`.

---

## 8. Saques

| Quem | Tarifa | Aprovação |
|---|---|---|
| Arena | R$ 1,75 por saque Pix (`ARENA_WITHDRAWAL_FEE_REAIS`); Elite pago isento | — |
| Organizador | — | Automático até R$ 500; acima, revisão no backoffice (Financeiro › saques) |

A tarifa de saque da arena segue o plano **pago**, não a chave de funções liberadas.

---

## 9. Modelo comercial 2027 (rascunho)

O backoffice tem a tela **Arenas › Modelo comercial** (`arena-billing-model.ts`,
`backoffice-arena-billing.ts`), regra do dono de 08/11/2026: faixas por **reservas pagas pelo app
no mês**, cada uma com mensalidade e % de comissão (quanto mais reservas, menor a comissão), e
meses grátis para arena nova.

- **Não cobra ninguém.** É regra pura com simulação por arena; a cobrança automática é etapa futura.
- O exemplo da tela (nunca salvo) tem R$ 99 de mensalidade abaixo de 30 reservas pagas.
  **Isso conflita com o "sem mensalidade" de 24/11.** Antes de ativar, decidir se a primeira faixa
  fica com mensalidade 0.

---

## 10. Como voltar a cobrar por plano

Desligar as quatro chaves da seção 3.1 juntas (functions, rules, app e portal), publicar functions
e rules e subir o `minBuildNumber` do app (ver `docs/forced-app-update.md`). As travas por plano
(gates de UI, rules, limite de 2 quadras sem plano) voltam a valer; as taxas não mudam, porque já
seguem o plano pago.

---

## 11. Referências de código

| Área | Arquivo(s) |
|---|---|
| Chave de funções liberadas | `functions/src/arena-entitlement.ts` · `firestore.rules` · `storage.rules` · `nexago_app/.../arena/domain/arena_plan.dart` · `frontend/projects/arena/.../arena-plan.model.ts` |
| Taxas padrão e piso | `functions/src/platform-fees.ts` |
| Taxa da arena (cascata, backoffice) | `functions/src/arena-fees.ts` · `frontend/projects/backoffice/.../arenas/taxas/` |
| Taxa de torneio (cascata, backoffice) | `functions/src/tournament-fees.ts` · `frontend/projects/backoffice/.../torneios/taxas/` |
| Catálogo de planos pagos | `functions/src/arena-plans.ts` · `arena-subscription.ts` · `arena-plan-sweeper.ts` |
| Centros de treinamento | `functions/src/training-center-billing-model.ts` · `training-center-subscription-model.ts` · `training-center-backoffice.ts` |
| Professor independente | `functions/src/professor-wallet-model.ts` · `professor-wallet.ts` |
| Cartão | `functions/src/card-anticipation-fee.ts` |
| Carteira e saque de arena | `functions/src/arena-wallet.ts` · `asaas-payout.ts` |
| Carteira e saque de organizador | `functions/src/organizer-wallet.ts` · `organizer-withdrawal.ts` · backoffice `financeiro/data/withdrawals.repository.ts` |
| Modelo comercial 2027 | `functions/src/arena-billing-model.ts` · `backoffice-arena-billing.ts` · backoffice `arenas/modelo-comercial/` |
