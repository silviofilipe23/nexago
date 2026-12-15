# Instagram: Comentário → DM

Quem comenta uma palavra-chave (ex.: "INSCREVER") num post da conta da nexaGO recebe uma DM
(*private reply*) com o link do torneio.

## Como funciona

```
Meta ──webhook──▶ instagramWebhook ──create──▶ instagramCommentReplies/{commentId}
                  (assinatura, gatilho)              │ onDocumentCreated
                                                      ▼
                               onInstagramCommentReplyCreated ──▶ POST /{ig-id}/messages
```

| Peça | Onde |
|---|---|
| Regras puras (assinatura, palavra-chave, prazo, erros) | `functions/src/instagram-comment-dm-model.ts` |
| Fila no Firestore (uma DM por comentário e por pessoa) | `functions/src/instagram-comment-dm-store.ts` |
| Graph API + token no Secret Manager | `functions/src/instagram-graph-client.ts` |
| Endpoints (webhook, envio, renovação do token) | `functions/src/instagram-comment-webhook.ts` |
| Cadastro de gatilhos | `functions/scripts/instagram-keyword-trigger.js` |

**Dados**
- `instagramKeywordTriggers/{id}`: `active`, `keywords[]`, `mediaIds[]` (vazio = todos os posts),
  `message` (texto final da DM, até 1000 bytes), `tournamentId`.
- `instagramKeywordTriggers/{id}/recipients/{igUserId}`: quem já recebeu a DM do gatilho.
- `instagramCommentReplies/{commentId}`: um doc por comentário que casou. `status`:
  `pending` → `sent` | `failed` | `expired`, ou `skipped` (a pessoa já recebeu a DM desse gatilho).
- As rules fecham as três para o cliente; só o Admin SDK acessa.

**Regras**
- Palavra inteira, sem diferenciar caixa e acento: "inscrever!" e "Inscrevêr" casam; "reinscrever" não.
- Gatilho do próprio post vence o gatilho geral. Comentário da própria conta e comentários de live
  são ignorados.
- Uma DM por comentário: o id do doc na fila é o id do comentário, e o `create` recusa o reenvio
  da Meta. Uma DM por pessoa em cada gatilho: um segundo comentário fica `skipped`.
- Se o envio falhar de vez ou passar do prazo, a pessoa sai de `recipients`: um comentário novo
  dela ainda pode dar certo.
- Erro passageiro (5xx, limite de uso, rede) lança e o gatilho do Firestore tenta de novo até o prazo.

## Números da Meta (conferidos em 15/12/2026)

Instagram API with Instagram Login, Graph API `v27.0`, host `graph.instagram.com`.

| Regra | Valor |
|---|---|
| Private replies por comentário | 1 |
| Prazo | 7 dias após o comentário (usamos 7 dias − 1h de folga) |
| Mensagem seguinte | só se a pessoa responder, em até 24h |
| Limite | 750 private replies por hora por conta (posts e reels) |
| Texto | até 1000 bytes em UTF-8 |
| Reenvio de webhook que falhou | por até 36h |
| Token de longa duração | 60 dias; renova se tiver ≥ 24h (rodamos todo dia 1º) |
| Receber comentários de terceiros | app Live, Advanced Access, verificação do negócio; conta pública |

Ainda a confirmar no primeiro teste real:
- se a private reply exige `instagram_business_manage_messages` além de
  `instagram_business_manage_comments` (pedimos as duas);
- o campo do id do comentário no evento (`comment_id` ou `id`; o código aceita os dois).

## Setup (uma vez)

O projeto é o `volley-track-dev-4596c`: é onde estão os torneios de verdade (o app da loja aponta
pro DEV).

1. **App na Meta** (developers.facebook.com): criar o app com o caso de uso de Instagram
   (*API setup with Instagram business login*) e adicionar a conta da nexaGO, que precisa ser
   profissional e pública. Permissões: `instagram_business_basic`,
   `instagram_business_manage_comments` e `instagram_business_manage_messages`.
2. **Token**: gerar o token da conta no painel do app. Se vier o de 1 hora, trocar pelo de 60 dias:
   `GET https://graph.instagram.com/access_token?grant_type=ig_exchange_token&client_secret=<APP_SECRET>&access_token=<TOKEN_CURTO>`.
3. **Secrets** (na pasta `functions/`):
   ```bash
   firebase functions:secrets:set IG_APP_SECRET --project volley-track-dev-4596c
   firebase functions:secrets:set IG_WEBHOOK_VERIFY_TOKEN --project volley-track-dev-4596c
   printf %s "$IG_TOKEN" | gcloud secrets create IG_ACCESS_TOKEN --data-file=- --project volley-track-dev-4596c
   ```
   - `IG_APP_SECRET`: o *Instagram app secret* da tela de setup da Instagram Login. Se o log
     mostrar `instagramWebhook: assinatura inválida`, troque pelo *App Secret* de
     Configurações → Básico.
   - `IG_WEBHOOK_VERIFY_TOKEN`: um texto aleatório seu (ex.: `openssl rand -hex 24`), o mesmo
     do passo 6.
4. **Permissão no `IG_ACCESS_TOKEN`**: ele é lido e renovado pelo código, não pelo `defineSecret`,
   então o deploy não dá a permissão sozinho:
   ```bash
   SA="$(gcloud projects describe volley-track-dev-4596c --format='value(projectNumber)')-compute@developer.gserviceaccount.com"
   gcloud secrets add-iam-policy-binding IG_ACCESS_TOKEN --member="serviceAccount:$SA" --role=roles/secretmanager.secretAccessor --project volley-track-dev-4596c
   gcloud secrets add-iam-policy-binding IG_ACCESS_TOKEN --member="serviceAccount:$SA" --role=roles/secretmanager.secretVersionManager --project volley-track-dev-4596c
   ```
5. **Deploy** (de um worktree limpo, que o deploy empacota arquivo não rastreado):
   ```bash
   firebase deploy --only functions:instagramWebhook,functions:onInstagramCommentReplyCreated,functions:refreshInstagramAccessToken,firestore:rules --project volley-track-dev-4596c
   ```
6. **Webhook na Meta**: URL `https://southamerica-east1-volley-track-dev-4596c.cloudfunctions.net/instagramWebhook`,
   o verify token do passo 3, e assinar o campo `comments`.
7. **Ligar a conta no app**:
   ```bash
   curl -X POST "https://graph.instagram.com/v27.0/me/subscribed_apps?subscribed_fields=comments" -H "Authorization: Bearer $IG_TOKEN"
   ```
8. **Gatilho** (dry-run sem `--yes`):
   ```bash
   node scripts/instagram-keyword-trigger.js --project volley-track-dev-4596c --tournament <tournamentId> --keywords INSCREVER --yes
   ```
   Por padrão vale em todos os posts e o link é a página pública do torneio no site
   (`nexago.com.br/torneios/<slug>-<id>`), que abre sem login no navegador do Instagram. Para um
   post só, `--list-media` mostra os ids e `--media <id>` restringe.
9. **Teste**: com o app em modo desenvolvimento, só contas com papel no app (testadoras) disparam.
   Comentar "INSCREVER" com uma delas e conferir `instagramCommentReplies`.
10. **Produção**: App Review das permissões (Advanced Access), verificação do negócio e app Live.
    Sem isso, comentários do público não chegam.

## Operação

- **Desligar**: `node scripts/instagram-keyword-trigger.js --project <id> --id <triggerId> --deactivate --yes`
  (vale em até 1 minuto).
- **Ver gatilhos e quantas DMs saíram**: `--list`.
- **Falhas**: `instagramCommentReplies` com `status == "failed"` traz `lastError`. Código `190` é
  token inválido: gerar outro (passo 2) e gravar com
  `printf %s "$IG_TOKEN" | gcloud secrets versions add IG_ACCESS_TOKEN --data-file=-`.
- **Renovação do token**: `refreshInstagramAccessToken` roda todo dia 1º às 9h, grava a versão
  nova e desliga as antigas (ficam as 2 mais novas). Se falhar, o log de erro aparece e ainda
  sobra cerca de um mês de validade. Para rodar na hora, force a execução no Cloud Scheduler.
