# Brindes de aniversário (Modelo A · piloto automático)

Aprovado pelo dono em 10/12/2026 a partir do canvas
https://claude.ai/artifact/BSQpgAGgPEHjiw5md5xgMJ (artboards `Main` e `App-atleta`).

## Por quê

Fidelização: no dia do aniversário o atleta recebe um parabéns da nexaGO e, se estiver dentro
da regra, um presente. Uma regra só, configurada uma vez no backoffice, que roda sozinha todo dia.

## Objetivos

- O backoffice configura quem recebe, o que ganha, a mensagem, o teto de gasto e as travas.
- Todo dia às 09:00 (São Paulo) o servidor dá o presente aos aniversariantes do dia.
- O atleta vê o presente na Início e numa tela própria; usa o cupom na Loja.
- O backoffice acompanha: aniversariantes do mês, enviados, abertos, resgatados, custo e os
  próximos 7 dias.

## Fora desta versão (aparecem como "em breve" no backoffice)

- Brindes que não sejam cupom da Loja: crédito nexaGO (depende do cashback ligado), kit físico,
  voucher de parceiro do Clube, hora de quadra.
- Selo de aniversariante no perfil e card para Stories.
- Teaser 7 dias antes, e-mail e WhatsApp.
- Filtros por esporte e cidade.

## Anti-objetivos

- Presente em dobro (mesma pessoa, mesmo ano, ou duas contas da mesma pessoa).
- Cupom que outra pessoa consiga usar.
- Gasto que passe do teto sem ninguém ver.

## Dados

| Onde | O quê | Quem lê / escreve |
|---|---|---|
| `appAdminConfig/birthdayGifts` | a regra | admin lê; escrita só pela callable `saveBirthdayGiftConfig` |
| `birthdayGiftGrants/{ano}_{uid}` | o presente do ano (id garante 1 por ano) | o próprio atleta lê e grava só `openedAt` (uma vez); resto só servidor |
| `birthdayGiftBirthdays/{uid}` | último aniversário visto e quando mudou | só servidor |
| `storeCoupons` / `storeCouponCodes` | o cupom pessoal (`origin: "birthday"`, `ownerUid`) | como os outros cupons |

Presente (`birthdayGiftGrants`): `uid`, `year`, `month` (`AAAA-MM`), `birthday` (`AAAA-MM-DD`
do dia comemorado), `status` (`sent` com brinde, `greeting` só parabéns, `held` segurado),
`holdReason` (`birth_date_changed`, `budget`), `gift` (`{type: "store_coupon", percent,
minOrderCents, couponId, code, expiresOn}` ou `null`), `title`, `body`, `phoneKey`, `sentAt`,
`openedAt`, `reminderSentAt`, `releasedBy`.

## Regra (o que o backoffice configura)

- **Quem recebe:** cadastro completo (sempre), visto nos últimos N dias (padrão 90), conta com
  N dias ou mais (padrão 30), só com o app instalado (padrão não). Fora da regra não recebe
  nada; o parabéns sem brinde é para quem passa quando o teto acabou ou o tipo de brinde é
  "só parabéns".
- **O que ganha:** cupom da Loja de X% (5–50), loja inteira, pedido mínimo opcional, validade de
  7, 15 ou 30 dias, um uso, só o dono do cupom usa. Ou "só parabéns".
- **Mensagem:** título e texto com `[primeiro nome]`, `[brinde]` e `[validade]`; texto à parte
  para quando não há brinde.
- **Lembrete:** 3 dias antes de vencer, se o cupom não foi usado (liga/desliga).
- **Teto mensal:** soma dos descontos de pedidos pagos com cupons de aniversário no mês. Ao
  bater: dar só o parabéns, ou segurar para liberar à mão.
- **Travas fixas:** um presente por ano; quem mudou a data de nascimento há menos de 30 dias
  fica segurado; contas gêmeas (mesmo WhatsApp e mesmo aniversário) recebem um só (a vista por
  último); 29/02 comemora em 28/02 nos anos comuns.
- **Ligado/desligado:** desligado por padrão. Ligar só depois que o build com a tela do
  presente estiver nas lojas e o gate de versão subir (o push abre uma rota nova).

## Envio diário

`sendBirthdayGiftsDaily` (agendada, 09:00 São Paulo): lê a base (Auth + `users`), atualiza
`birthdayGiftBirthdays`, escolhe os aniversariantes do dia (função pura `planBirthdayGifts`) e,
para cada um, numa transação cria o presente (e o cupom) se ainda não existir; depois manda push
e grava no sino. Também manda o lembrete dos cupons que vencem em 3 dias e não foram usados.

## Backoffice

`/painel/aniversarios` (menu "Aniversários"): KPIs do mês, os 4 blocos da regra, prévia da
mensagem, custo do mês com previsão, próximos 7 dias (com "Liberar" para os segurados), atletas
sem data de nascimento com "Avisar". Leitura pela callable `getBirthdayGiftsOverview`; ações por
`saveBirthdayGiftConfig`, `releaseBirthdayGift`, `sendBirthdayGiftTest`,
`notifyMissingBirthDate`.

## App

- Card "Feliz aniversário" na Início enquanto o presente vale (só parabéns: 3 dias).
- Tela `/athlete/aniversario/:ano`: o desconto, o código com "Copiar", validade, "Usar na Loja". Abrir
  grava `openedAt`.
- Push `birthday_gift` com `url: /athlete/aniversario/{ano}` (só app: sem web push).

## Abordagens consideradas

- **Regra única automática (escolhida):** o Modelo A aprovado.
- Fila diária com escolha manual (Modelo B) e faixas por engajamento (Modelo C): ficaram para
  depois; o modelo de dados (`birthdayGiftGrants` por ano) não impede nenhum dos dois.
- Cupom genérico de aniversário em vez de pessoal: descartado, qualquer um usaria o código.
