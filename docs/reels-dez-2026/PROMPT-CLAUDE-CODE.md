# Tarefa para o Claude Code (no Mac): gravar as telas dos Reels de dezembro

Cole isto no Claude Code, na raiz do repositório, depois de `git fetch && git checkout marketing/reels-dezembro`.

---

Preciso gravar 68 clipes brutos de tela do app nexaGO no iOS Simulator, um por Reel, para virar vídeo no Instagram. O roteiro de cada clipe está em `docs/reels-dez-2026/cenas.md` (lista resumida) e em `roteiros.json` (campo `cenas`). Grave **só a tela do app**: sem narração, sem edição. A edição, a narração e as legendas são feitas depois, em outra sessão.

## Preparação (uma vez)

1. **Dados demo, nunca dados reais.** O app da loja aponta para `volley-track-dev-4596c`, que tem usuários reais. Use somente contas e dados de teste: veja `docs/scripts-dados-teste.md` (logins `seed-…@nexago.test`). Antes de rodar o seed, me mostre o que ele vai criar e avise se o torneio de teste ficaria visível para usuários reais. **Não rode nada no projeto sem o meu OK.**
2. **Uma conta demo com os papéis necessários:** atleta, arena (gestor), organizador, professor e centro. Se a conta seed não tiver algum papel, me diga qual falta e como dar o papel (ver `functions/src/*-role.ts`, `arena-signup.ts`). Cada perfil precisa ter dados que deixem a tela bonita: arena com quadras, reservas e comandas; organizador com torneio, chave e partidas; centro com turmas, alunos e aulas; atleta com reservas, torneio e ranking.
3. **Simulador:** iPhone 16 Pro (ou o mais novo disponível), modo escuro do app como está. Barra de status limpa:
   `xcrun simctl status_override booted --time 9:41 --batteryLevel 100 --batteryState charged --cellularBars 4 --wifiBars 3`
4. Rode o app em **profile ou release** (sem banner de debug): `flutter run --profile --dart-define-from-file=dart_defines.json`. Com o token do Mapbox, para o mapa aparecer.

## Gravação

- **Automatize a navegação com o Maestro** (`curl -Ls "https://get.maestro.mobile.dev" | bash`): um flow por clipe em `docs/reels-dez-2026/maestro/`, usando os textos da UI citados em `cenas`. Use `startRecording`/`stopRecording`, ou grave em paralelo com `xcrun simctl io booted recordVideo --codec=h264 --force <arquivo>.mov`.
- Se o Maestro não conseguir tocar em algum elemento, pare e me peça para navegar à mão enquanto você grava.
- **Ritmo:** toques calmos, ~1,5 s parado em cada tela importante, 2 s parado no fim. Cada clipe com 15 a 40 s.
- **Saída:** `~/nexago-reels/raw/<data>_<perfil>.mov` (ex.: `2026-12-15_atleta.mov`, perfis: atleta, ct, arena, organizador).
- **Não mostre:** telas "em breve", funções com flag remota desligada, dados de pessoas reais, telas de erro. Se uma cena depender de algo que não existe na conta demo, pule, anote e siga.
- **Prioridade:** grave primeiro os clipes de 15 a 18/12 (os mais urgentes) e me avise; depois o resto.

## Ao terminar

1. Gere `~/nexago-reels/raw/RELATORIO.md`: um item por clipe, com gravado / pulado (e por quê) e a duração.
2. **Não suba os vídeos para o Git** (o repo é público).
3. Me avise para eu abrir o chat do Claude no app desktop e adicionar a pasta `~/nexago-reels` (menu + → Adicionar pasta), para a edição continuar lá.
