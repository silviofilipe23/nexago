# Transmissão ao vivo no YouTube, dentro do app

O torneio é transmitido no YouTube (OBS + overlay do nexaGO, como hoje) e o vídeo aparece
**embutido** no app, no portal do atleta e na página pública `/t/:id`. Quem acompanha o
torneio recebe o push "Começou a transmissão".

Este é o **caminho A** (vídeo no YouTube). Vídeo próprio (Mux / Cloudflare Stream) ficou para
depois.

## Como funciona

```
Painel → Transmissão → "Live no app"
   │  cola o link da live, escolhe a quadra, "Pôr no ar"
   ▼
tournaments/{id}/broadcast/stream        (gestão + Mídia gravam; leitura pública)
   │  CF onTournamentLiveStreamWritten
   ├─► tournaments/{id}.liveStream       (espelho: app e /t/:id leem do doc do torneio)
   └─► push "Começou a transmissão"      (1× por torneio por dia)
```

- **Só o id do vídeo** vai para o banco (as rules recusam URL). App e portais montam o player
  (`youtube-nocookie.com/embed/<id>`), então nenhum endereço colado vira página dentro do app.
- **Quadra:** a live pode ficar presa a uma quadra (a da câmera) ou valer pro torneio inteiro.
  Na tela de uma partida, o vídeo só aparece se a partida estiver **ao vivo** e **na quadra da
  live** — partida encerrada ou de outra quadra tocaria outro jogo.
- **Push:** vai para inscritos confirmados (pagos, fora da lista de espera), quem segue alguma
  partida do torneio e quem segue o organizador. Uma vez por dia por torneio: "Encerrar" e "Pôr
  no ar" de novo, ou trocar o link no meio da tarde, não repete. Quem desligou o push ou o tema
  "Reservas e jogos" recebe só no histórico do app.
- **Atraso:** o vídeo chega alguns segundos depois do placar. Na tela da partida, o app tem
  "Esconder placar" para quem não quer saber o ponto antes.
- O player tem sempre **"Abrir no YouTube"**: se a incorporação falhar, o vídeo abre no app do
  YouTube.

## Conta do YouTube (fazer uma vez)

1. **Canal com live liberada.** Em [studio.youtube.com](https://studio.youtube.com) → Criar →
   Transmitir ao vivo. Na primeira vez o YouTube pede verificação por telefone e **leva até 24 h
   para liberar**. Não deixe para a véspera do torneio.
2. **Permitir incorporação.** Nas configurações da transmissão (ou nos padrões de upload do
   canal): *Permitir incorporação* ligado. Desligado, o player do app mostra erro e só o "Abrir
   no YouTube" funciona.
3. **Não marcar "conteúdo para crianças".** Vídeo "para crianças" tem recursos cortados e o
   player incorporado fica limitado. Marque *Não, não é conteúdo para crianças*.
4. **Visibilidade: Público ou Não listado.** Os dois funcionam embutidos. *Privado* não toca
   para ninguém.
5. **Latência ultrabaixa.** Em *Configurações da transmissão → Latência*: escolha *Latência
   ultrabaixa*. Reduz o atraso entre a quadra (e o placar) e o vídeo.
6. **Direitos autorais.** Música com direitos (inclusive os sons da torcida tocados no som da
   arena, se forem captados pelo microfone) pode silenciar trechos, bloquear a incorporação ou
   derrubar a live pelo Content ID. Use só áudio liberado.

## No dia do torneio

1. No YouTube Studio, crie/agende a transmissão e copie a **chave de transmissão** para o OBS
   (Configurações → Transmissão → Serviço: YouTube).
2. No OBS, a fonte de navegador do overlay continua a mesma (link da tela Transmissão).
3. Copie o **link da transmissão** (no YouTube: Compartilhar → Copiar link; algo como
   `youtube.com/live/…` ou `youtu.be/…`). **Não** use o link do canal (`youtube.com/@canal/live`):
   ele não pode ser incorporado.
4. No painel → Transmissão → **Live no app**: cole o link, escolha a quadra da câmera (ou
   "Torneio inteiro") e toque **Pôr no ar**. Pode fazer antes de começar a transmitir: o player
   mostra a contagem do YouTube até o início.
5. Se a live cair e o YouTube gerar um link novo, cole o novo e toque **Atualizar** (não manda
   push de novo).
6. No fim do dia, **Encerrar**. O player some do app e dos portais na hora.

## Deploy (ordem)

1. `firestore.rules` e `firestore.indexes.json` (índice de grupo `followedMatches.tournamentId`,
   usado pelo push). **Espere o índice terminar de construir** (console do Firestore → Índices)
   antes do passo 2: sem ele a consulta dos seguidores falha e o push daquele "Pôr no ar" não sai
   (o espelho no app funciona; o próximo "Pôr no ar" do dia tenta o push de novo).
2. Functions: `onTournamentLiveStreamWritten`.
3. Portais: organizador (painel + `/t/:id`) e atleta.
4. App: build novo na loja (o player é um plugin nativo novo, `youtube_player_iframe`). Builds
   antigos ignoram o campo `liveStream` e seguem funcionando; o push abre `/torneios/{id}`, rota
   que já existe neles.
