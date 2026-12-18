# NFS-e da arena (Fatia A)

Emissão de nota fiscal de serviço eletrônica (NFS-e) em nome da arena, via
Focus NFe, para reservas de quadra e sessões do clubinho.

## Secrets (Firebase Functions)

```bash
firebase functions:secrets:set FOCUS_ACCOUNT_TOKEN
firebase functions:secrets:set FISCAL_WEBHOOK_TOKEN
```

`FOCUS_ENV` (`sandbox` | `production`) **não** é secret — é um `defineString`,
porque só escolhe a URL da Focus. Defina como parâmetro de ambiente
(`.env`/`firebase functions:config`), não com `functions:secrets:set`.

`FOCUS_ACCOUNT_TOKEN` é o token da conta nexaGO na Focus, usado só para
cadastrar empresas (`registerIssuer`). A emissão em si usa o token de cada
arena, que fica no Secret Manager (`fiscal-issuer-token-{arenaId}`, gravado
por `saveSecretToSecretManager` e lido por `readIssuerTokenFromSecretManager`)
— nunca em Firestore.

## Reforma tributária: campos de IBS/CBS (2027)

A partir de 2027 a NFS-e precisa da classificação de IBS/CBS, e a nota de
serviço intermediado por plataforma leva o grupo do intermediário a partir de
01/03/2027 (Ato Conjunto RFB/CGIBS 4/2026). O que o módulo já manda:

- **Classificação por serviço** (`FiscalService.ibsCbs`): CST (3 dígitos),
  cClassTrib (6 dígitos, começando pelo CST) e, opcionais, código NBS e
  indicador de operação (cIndOp). Quem define os códigos é o contador da arena;
  `saveArenaFiscalConfig` só valida o formato. O pedido de nota copia a
  classificação do serviço (`FiscalInvoice.ibsCbs`), como já copiava o código
  municipal. Na Focus os campos vão dentro de `servico`:
  `ibs_cbs_situacao_tributaria`, `ibs_cbs_classificacao_tributaria`,
  `codigo_nbs`, `codigo_indicador_operacao`.
- **Intermediário**: notas de reserva e clubinho (pagas pelo app) levam a
  nexaGO no grupo `intermediario` (`cnpj`, `razao_social`). Nota manual e nota
  de teste não levam. Os dados vêm dos parâmetros `NEXAGO_FISCAL_CNPJ` e
  `NEXAGO_FISCAL_RAZAO_SOCIAL` (`defineString`, no `.env`); vazios ou com CNPJ
  inválido, a nota sai sem o grupo.

Serviço sem classificação emite exatamente como antes: os campos só entram
quando a arena cadastra os códigos.

**Onde o gestor cadastra:** no portal da arena, em Configuração fiscal → passo
2 (Catálogo de serviços), no bloco "Reforma tributária (IBS/CBS)" de cada
serviço. A tela valida o mesmo formato que o backend e trava o "Avançar" com
código pela metade. Serviço sem códigos é enviado e gravado sem a chave
`ibsCbs`, igual a antes da reforma. Pelo assistente, salvar reenvia o cadastro
inteiro (certificado incluído) e volta a config para `testing`, com a emissão
desligada até a nova nota de teste. Para mexer só nos serviços, arena já
cadastrada tem no mesmo passo o botão "Salvar serviços", que chama
`saveArenaFiscalServices` (abaixo) e não derruba a emissão. Com a emissão
ligada (`mode` diferente de `off`), o botão trava e mostra o erro enquanto não
houver serviço "Padrão reserva": sem ele, a nota de cada reserva paga deixaria
de sair. O callable aplica a mesma regra (ver abaixo).

Fora de propósito, por enquanto:

- **Alíquotas e valores de IBS/CBS** (`ibs_cbs_base_calculo`, `cbs_aliquota`,
  `cbs_valor` etc.). Dependem do regime da arena, da redução do cClassTrib e da
  base de cálculo da transição, e esperam a validação do contador. No leiaute
  nacional quem calcula os valores é o ambiente nacional, a partir do CST e do
  cClassTrib.
- **Endpoint nacional** (`/v2/nfsen`): arena do Simples emite pelo Emissor
  Nacional desde 01/11/2026, e o módulo ainda usa o `/v2/nfse` municipal.
- **Nota sem tomador** para pessoa física: o módulo ainda exige CPF válido.

## Webhook

URL: `https://southamerica-east1-<PROJECT_ID>.cloudfunctions.net/fiscalIssuerWebhook`

> A função roda só em `southamerica-east1` (ver `src/function-regions.ts`).
> A antiga URL em `us-central1` não existe mais.


No painel da Focus, cadastre essa URL para o callback assíncrono de NFS-e e
configure o mesmo valor de `FISCAL_WEBHOOK_TOKEN` no header `x-fiscal-token`.

Eventos tratados: `autorizado`, `erro_autorizacao`, `cancelado`. Uma vez que a
nota chega a `authorized` ou `cancelled`, o webhook ignora notificações
subsequentes para a mesma nota (`FINAL_STATUSES`).

## Fluxo

1. Um documento nasce em `fiscalInvoices/{invoiceId}` com `status: "requested"`
   (reserva paga, sessão do clubinho paga, ou a nota de ativação/teste da
   arena — nota avulsa continua sendo Fatia B, não existe aqui).
2. O trigger `onFiscalInvoiceRequested` dispara, revalida a origem e a
   configuração da arena (`shouldProcess`) e chama a Focus NFe.
3. Se a Focus responde na hora, o resultado já vai para o documento
   (`authorized`/`rejected`/`processing`). Se fica `processing`, a confirmação
   final chega depois pelo `fiscalIssuerWebhook`.
4. Erro de rede/5xx na chamada à Focus propaga a exceção — o trigger tem
   `retry: true`, então o Cloud Functions tenta de novo automaticamente
   (o documento fica em `requested` até então).

## Functions do módulo

- `saveArenaFiscalConfig` — gestor cadastra CNPJ, endereço fiscal, serviços e
  certificado; registra a empresa na Focus e grava o token no Secret Manager.
- `saveArenaFiscalServices` — grava só o catálogo de serviços (código
  municipal, ISS, classificação de IBS/CBS) e os serviços padrão de reserva e
  clubinho. Não chama o emissor, não pede certificado e não mexe em `status`,
  `mode`, `issuerId`, credencial nem aceite do termo: arena ativa continua
  emitindo. Exige config já cadastrada (`NOT_CONFIGURED`). Padrão ausente no
  pedido mantém o atual, `null` tira; padrão fora do catálogo é recusado
  (`INVALID_DEFAULT_SERVICE`). Com a emissão ligada (`mode` `always` ou
  `on_demand`), recusa salvar sem padrão de reserva, contando o que fica
  gravado depois do pedido (`failed-precondition`,
  `BOOKING_DEFAULT_REQUIRED`). Emissão desligada, ou config sem `mode`, salva
  sem padrão como antes. Valida IBS/CBS como o assistente e grava só os
  campos que o módulo lê. Pedidos de nota já criados guardam a cópia antiga do
  serviço; a troca vale para os próximos.
- `setArenaFiscalMode` — liga/desliga a emissão (`always`/`on_demand`/`off`);
  exige `status: "active"` antes de ligar.
- `getArenaFiscalRequirements` — devolve os campos exigidos pelo município
  (wizard de cadastro).
- `onFiscalInvoiceRequested` — trigger `onDocumentCreated` em
  `fiscalInvoices/{invoiceId}` que efetivamente emite a nota.
- `fiscalIssuerWebhook` — recebe a confirmação assíncrona da Focus.
- `emitActivationTestInvoice` — emite (ou reemite, se a nota anterior foi
  rejeitada) a nota de teste que promove `status` de `"testing"` para
  `"active"`.
- `onActivationTestInvoiceResolved` — trigger `onDocumentUpdated` em
  `fiscalInvoices/{invoiceId}` que promove a config quando a nota de
  ativação é autorizada ou rejeitada.
- `retryFiscalInvoice` — reemite uma nota real (reserva/clubinho) rejeitada,
  usando o mesmo mecanismo direto de `emitActivationTestInvoice`.

## Deploy

```bash
firebase deploy --only functions:saveArenaFiscalConfig,functions:setArenaFiscalMode,functions:getArenaFiscalRequirements,functions:onFiscalInvoiceRequested,functions:fiscalIssuerWebhook,functions:emitActivationTestInvoice,functions:onActivationTestInvoiceResolved,functions:retryFiscalInvoice
```

⚠️ Publicar os callables **sem** `onActivationTestInvoiceResolved` quebra a
ativação em silêncio: a Focus autoriza a nota de teste, mas nenhuma arena
chega a `active` — sem erro em lugar nenhum, só um botão que não adianta
nada. Os três novos vão juntos.

Publicar também `firestore:rules` (leitura de `arenas/{arenaId}/fiscal` e
`fiscalInvoices`) e `firestore:indexes` (listagem de `fiscalInvoices` por
`arenaId` + `createdAt`).

### Teste local

```bash
cd functions && npm test
```

Roda a suíte inteira (build + todos os `lib/**/*.test.js` + os testes `.mjs`).
O padrão do `node --test` vai entre aspas simples no script: sob `/bin/sh`, que
é o shell do `npm run`, `**` não expande recursivamente e o glob desabaria em
`lib/*.test.js` — quem expande é o próprio Node.

## Ativação (testing → active)

A arena emite uma nota real em homologação pelo passo 5 do wizard (botão
"Emitir nota de teste"). Autorizada, `status` vira `active` sozinho — quem
faz isso é o trigger `onActivationTestInvoiceResolved`, não o wizard. Rejeitada,
`status` vira `error` com o motivo real do emissor, e o mesmo botão (agora
"Tentar novamente") reemite a mesma nota.

A nota de teste usa um tomador sintético fixo (CPF formato-válido, não real,
"Cliente de Teste NexaGO") e o serviço padrão de reserva real da arena, valor
R$1,00. Aparece na lista de notas fiscais com a etiqueta "Teste" — nunca some,
nunca é confundida com venda real.

Reemitir uma nota real rejeitada (`retryFiscalInvoice`) usa o mesmo mecanismo.

## IAM da service account das Functions

Os papéis abaixo precisam estar concedidos à service account de runtime das
Cloud Functions **antes da primeira chamada real de `saveArenaFiscalConfig`**:

| Papel | Para quê |
| --- | --- |
| `roles/secretmanager.admin` | `saveArenaFiscalConfig` cria a secret `fiscal-issuer-token-{arenaId}` e adiciona versões. Least-privilege equivalente: `secretmanager.secretCreator` + `secretmanager.secretVersionAdder`. |
| `roles/secretmanager.secretAccessor` | `onFiscalInvoiceRequested`, `emitActivationTestInvoice` e `retryFiscalInvoice` leem a versão mais recente do token da arena (`readIssuerTokenFromSecretManager`) na hora de emitir — os dois últimos chamam a Focus direto, sem passar pelo trigger. |

```bash
PROJECT_ID=<seu-projeto>
SA="$(gcloud iam service-accounts list --project "$PROJECT_ID" \
  --filter='email~compute@' --format='value(email)')"
gcloud projects add-iam-policy-binding "$PROJECT_ID" \
  --member="serviceAccount:$SA" --role="roles/secretmanager.admin"
gcloud projects add-iam-policy-binding "$PROJECT_ID" \
  --member="serviceAccount:$SA" --role="roles/secretmanager.secretAccessor"
```

Sem esses papéis, `saveArenaFiscalConfig` falha **depois** de já ter registrado
o CNPJ da arena na Focus — o cadastro fica órfão, ocupando uma vaga do plano
pago. Desde a correção em `saveSecretToSecretManager` (que só engole
`ALREADY_EXISTS`), a falha é barulhenta em vez de silenciosa, mas o registro no
emissor já terá acontecido: ao ver esse erro, cheque também se há empresa
duplicada/órfã no painel da Focus.

## Não verificado contra a API real

O contrato com a Focus NFe (nomes de campos em `registerIssuer`/
`issueServiceInvoice`, formato do payload do webhook, unidade de `aliquota`)
foi escrito a partir da documentação e **nunca foi validado com uma conta
real**. Confirme cada um em homologação antes de emitir de verdade.
