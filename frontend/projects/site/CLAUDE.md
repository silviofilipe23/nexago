# nexaGO — Site (Web público)

> Este projeto é **Angular 20**, mesmo stack dos outros `projects/` do workspace (standalone
> components, signals, zoneless). Migrado do Next.js/React em 4 fases — o código anterior
> vive em `frontend/projects/site-legacy` (arquivado, não editar). Nada de JSX, `next/*` ou
> Server Components aqui.

## O que é
Site público do ecossistema nexaGO — app multiesporte (vôlei de praia e de quadra, futevôlei, beach tennis, tênis, padel e mais) para reservar quadra, jogar torneios e ligas e acompanhar ranking. O site cumpre **dois papéis**:

1. **Landing / marketing** — a home existe para levar o visitante a **baixar o app** (App Store / Google Play); ver "Home — Dia de jogo" abaixo.
2. **Hub público dinâmico** — conteúdo aberto vindo do Firestore: rankings, torneios/etapas, arenas, ligas, mini-sites de arena e páginas de link, e perfis públicos.

## Stack
- **Framework**: Angular 20, standalone components, **zoneless** (sem `zone.js`), signals para estado local, `computed()` para estado derivado
- **CSR puro, sem SSR/SSG** — cada visita busca dados do Firestore direto no navegador (`firebase/firestore/lite`). Decisão deliberada da migração: mesmo padrão dos outros apps do workspace, em troca de perder HTML pré-renderizado por rota (ver seção SEO abaixo pra como isso é compensado)
- **Estilo**: Tailwind CSS v4 (`@theme` em `src/styles/tokens.scss`, mesmos valores 1:1 do site antigo)
- **Animação**: **GSAP + ScrollTrigger** para cenas de scroll (home, heroes de torneio/liga/arena — `afterNextRender` + `gsap.context()` + cleanup via `DestroyRef`); `RevealDirective` (`[nxReveal]`) para reveal-on-scroll simples via `IntersectionObserver` puro — não há Framer Motion aqui (era React-only), tudo virou GSAP ou CSS transitions
- **Ícones**: sem pacote de ícones — SVGs desenhados à mão no estilo lucide (24×24, stroke), inline nos componentes. Docs tem um lookup central (`DocIcon`, nome kebab-case → SVG)
- **Roteamento**: `@angular/router` com `withComponentInputBinding()` — parâmetros de rota (`:id`, `:slug`) chegam direto como `input.required<string>()`, sem `ActivatedRoute` manual
- **Dados**: Firebase JS SDK **lite** (`firebase/firestore/lite`) — só leitura pública, sem listeners em tempo real. `liteDb` em `src/lib/firebase-lite.ts`. Config compartilhada via `@nexago/firebase-config` (mesmo path alias dos outros apps Angular do workspace)
- **Deploy**: export estático (`ng build site`) pra Hostinger via FTP manual — ver `public/.htaccess` e a seção Deploy abaixo

## Estrutura
```
src/
  app/
    app.ts/.html          # shell — esconde header/footer em /s, /a, /o (mini-sites e link pages)
    app.routes.ts          # todas as rotas, lazy-loaded via loadComponent
    pages/                 # uma pasta por rota — página + seus componentes de apoio
      home/sections/       # seções da home (ver "Home — Dia de jogo") + as reaproveitadas por /arenas e /ligas
      baixar/              # /baixar: manda cada aparelho à loja certa; no desktop mostra lojas + QR
      torneios/ ligas/ arenas/ arena/  # hub público (listagem + detalhe), dados reais do Firestore
      s/                    # mini-site de arena (/s/{slug}) — tema dinâmico por arena
      a/ o/ link-bio/       # link-in-bio de arena/organizador — componente único compartilhado
      docs/                 # documentação (54 recursos, 3 audiências) — busca + sidebar scrollspy
      blog/                 # /blog e /blog/:slug: posts do backoffice (Firestore `blogPosts`) + estáticos antigos de lib/blog/posts.ts
    shared/
      hub/                  # StatusBadge, ArenaCard, filter-controls — compartilhados entre páginas do hub
      ui/                   # ButtonDirective, DownloadCta, DownloadQr, PhoneFrame, PhoneAppShell, StoreButtons (blog), ToastService, ThemeToggle
      layout/               # SiteHeader, SiteFooter
      reveal.directive.ts
      replay-animation.directive.ts  # [nxReplay]: toca de novo a animação CSS quando o valor muda
  lib/
    firestore/              # repositórios de leitura (tournaments, arenas, leagues, arena-sites, link-pages, blog, store-showcase, rankings)
    blog/                   # posts estáticos antigos, categorias (6 de origem ⊕ `blogCategories`, categories.ts) e a junção com os do Firestore (feed.ts)
    docs/                   # tipos + conteúdo da documentação (types.ts é o contrato entre shell e conteúdo)
    slug.ts                 # toSlugId/extractId — URLs "nome-decorativo-id"
    format.ts               # sportLabel, formatDate, STATUS_META
  styles/tokens.scss        # fonte da verdade dos design tokens (@theme do Tailwind)
public/
  brand/                    # logo oficial
  app/                      # screenshots reais do app (docs)
  img/home/                 # fotos da home: {nome}-{largura}.webp (o hero é ecossistema-*.webp), og.jpg
  .htaccess                 # SPA rewrite + regra de bot pra prévia de OG (ver Deploy)
```

## Marca & Design Tokens
**Fonte da verdade:** `src/styles/tokens.scss` (portado 1:1 de `brand_assets/NexaGO Design Doc _standalone_.html`, preservado em `site-legacy/`). Dark-first, laranja `#FF6A1A` como accent. Tema claro existe (`[data-theme='light']`) mas é secundário — a marca é dark-first.

Regras de cor: tokens semânticos sempre (`bg-brand`, `text-fg`, nunca hex cru); `live`/`pending`/`win` sempre acompanhados de ícone/label, nunca só cor.

Exceção: cor de categoria do blog criada no backoffice (`blogCategories/{id}.color`/`colorLight`) é dado dinâmico em hex — entra só como custom property no elemento (`BlogCategoryChip`: `--cat-dark`/`--cat-light`, o tema escolhe; `BlogCover`: tom escuro na arte). As 6 de origem usam os tokens `--color-cat-*` (fora do `@theme`, em `:root`, para sempre saírem no CSS).

## Home — Dia de jogo
A home é um dia de jogo contado de cima para baixo, e tudo termina no download:

1. `Opening` — uma foto só, sem vídeo (decisão do dono em 16/11/2026): a vista aérea de um complexo esportivo ao anoitecer com tudo acontecendo ao mesmo tempo (final de torneio com arquibancada, futevôlei e beach tennis, padel, tênis, society, aula, corrida, o bar e quem está chegando), o ecossistema numa imagem. O celular tem recorte vertical próprio (`ecossistema-m-720.webp`). Título "O ecossistema do esporte." (em duas linhas, desde 08/12/2026; antes era "Hoje tem jogo.") com a data de quem lê, `DownloadCta` e QR. `SportsTicker` fecha a primeira tela.
2. `MatchPoint` — a cena-assinatura: os últimos pontos de uma semifinal jogados pela rolagem (ScrollTrigger com pin). Sequência e regras em `match-point-beats.ts` (com spec). Confete (`canvas-confetti`, import dinâmico) só ao chegar na vitória.
3. `BookingScene` — mesma mecânica, lados trocados no desktop: a reserva de uma quadra em cinco etapas (buscar, esporte, horário, pagar, reservado). O quadro de horários e as telas do app (`BookingPhone`, com os rótulos reais do app) saem da mesma agenda em `booking-beats.ts` (com spec). O desfecho é a casa carimbada "Você", sem confete.
4. `GameDay` — três horários (07:40 agenda do dia, 12:30 galera, 16:50 torneio), cada um com foto e um recorte de tela do app desenhado em HTML. Reserva e ranking não se repetem aqui: têm cena própria.
5. `AthleteScene` — terceira cena, fechando o dia: o que fica com o atleta depois do jogo, em seis passos (Modo Focus, histórico, nível, ranking, XP/missões/conquistas, card no story). O quadro é a ficha do atleta, com quatro casas que acendem uma a uma; as telas (`AthletePhone`) e a ficha saem de `athlete-beats.ts` (com spec). Mesmos lados do placar, sem confete. Fica de fora de propósito: elos (trilha ainda não confirmada para todos), nexaGO+, cashback, loja, aulas e Squad.
6. `OrganizerScene` — quarta cena: o mesmo torneio visto por quem organiza, em cinco passos (inscrições, sorteio da chave, agenda por quadra, mesa ao vivo, campeões e caixa). O quadro é a chave da categoria: nasce como lista de inscritos, vira chave, ganha hora e quadra, recebe os placares e fecha com os campeões. Chave, grade e telas do painel (`OrganizerPhone`) saem de `organizer-beats.ts` (com spec). Lados da reserva (celular à esquerda), sem confete. O link do desfecho leva a `/docs/organizadores`, não ao download.
7. `ArenaScene` — quinta cena: a mesma quinta-feira da reserva, vista do balcão da arena, em cinco passos (reserva paga, horário fixo, clubinho e aula, comanda, caixa fechado). O quadro é a agenda do dia: o mesmo quadro de horários da `BookingScene` (`COURTS`/`TIMES` vêm de `booking-beats.ts`), agora com dono em cada casa, e a reserva de "Você" é a que o visitante fez lá em cima. Embaixo da grade, o placar do dia (faturamento, ocupação, comandas) sobe a cada passo. Agenda, números e telas do painel do gestor (`ArenaPhone`) saem de `arena-beats.ts` (com spec, que também confere a coerência com a cena da reserva). Lados do placar (quadro à esquerda), sem confete. O link do desfecho leva a `/arenas` (quanto custa e contato), não ao download.
8. `NumbersSection` — três indicadores no numeral de placar (1.000+ atletas, 20+ torneios, 5+ arenas), como ponte entre as cenas e o que é real. Os valores foram informados pelo dono em 16/11/2026 e são pisos fixos no componente, não contagem do Firestore: atualizar ali quando mudarem de faixa.
9. Dados reais do Firestore (`TorneiosDestaqueSection`, `ArenasCarouselSection`), `AudienceDoors` (organizadores/arenas), FAQ e `FinalCall`. `StickyDownload` é a barra de download do celular.

Cenas jogadas pela rolagem (`beat-scene.ts` + `beat-scene.scss`): `pinBeatScene` prende um palco de uma tela e a rolagem só escolhe o `beat`; o que aparece em cada um é template guiado por signal. Uma cena nova segue o molde: dados e funções puras num `*-beats.ts` com spec, componente com `styleUrls: ['./beat-scene.scss', './minha-cena.scss']`, tela do app dentro de `PhoneFrame` + `PhoneAppShell` (`[active]="null"` para tela imersiva, sem as abas: Modo Focus, editor de story). O número de passos é livre: ajuste `PIN_VIEWPORTS` para manter cerca de 0,6 tela por passo. A chamada (`call`) tem de caber em uma linha no desktop (até uns 13 caracteres) e a nota em três: passou disso, o palco, que é centrado na vertical, pula de um passo para o outro. Os `@keyframes` são isolados por folha: uma folha não enxerga os da outra.

Regras que valem só aqui:
- **Download**: todo "Baixar o app" do site vai para `/baixar` (`DOWNLOAD_PATH`), que detecta o aparelho (`lib/platform.ts`) e redireciona; `DownloadCta` mostra só a loja do aparelho no celular e as duas no desktop. O QR (`lib/download-qr.ts`) é um caminho SVG fixo de `https://nexago.com.br/baixar` — mudou o endereço, gere de novo.
- **Tipografia**: `--font-athletic` (Archivo, variável em largura) em três vozes — `.nx-shout` (chamada em caixa alta, itálica, estreita), `.nx-title` (título calmo) e `.nx-score` (numeral de placar). Dentro de `.nx-home`, `font-display` também vira Archivo; o resto do site segue em Sora.
- **`.nx-night`**: trecho sobre foto (e a UI do app no celular) é sempre escuro, em qualquer tema — a classe redeclara os tokens escuros no elemento. Fora dela a home segue o tema.
- **Cor**: `sand` (areia) é a segunda cor, para horários e contornos; ação continua sendo só o laranja.
- **Imagens**: `NgOptimizedImage` com o loader `HOME_IMAGE_LOADER` (`lib/home-images.ts`) no `providers` da página — `ngSrc="ecossistema"` + `ngSrcset="960w, 1920w"` vira `img/home/ecossistema-960.webp`. As fotos foram geradas por IA; conferir logos/textos inventados antes de trocar alguma.
- **Movimento**: só a entrada do título (CSS) toca sozinha; o resto responde à rolagem. `prefers-reduced-motion` tira o pin e as paralaxes. Seções com ScrollTrigger ficam **antes** das que carregam dados, para a altura que chega depois não deslocar gatilho.
- Nomes de atletas, arena e torneio nas telas desenhadas são fictícios; números (ex.: +50 XP por vitória em torneio) são os reais do app.

## Open 2027 — página do torneio em 3D (`/open-2027`)
Página do nexaGO Beach Volley Open 2027 (sábado, 13/03/2027, num dia só: 4 quadras de jogo mais 1 de aquecimento, dupla eliminatória, primeiro saque às 08h00 e finais às 18h00), em `pages/open-2027/`. Sai sem o cabeçalho e o rodapé do site (`BARE_PREFIXES` em `app.ts`). Desde 08/12/2026 o layout é editorial, em 3D e com filme guiado pela rolagem, no padrão escuro da nexaGO (pedido do dono): o conteúdo é o mesmo de antes, mudou só a forma.

- **Conteúdo**: tudo em `open-data.ts` (com spec), tirado do plano do torneio. O que o plano marca "a definir" fica de fora (prêmio dos Iniciantes, formato do qualify, parceiro de mídia). `SCHEDULE` tem só os horários que o dono deu; não inventar horário de outra fase. A fase das inscrições (`signupPhase`) troca a contagem e os títulos sozinha em 11/01, 08/02 e 01/03. Nada de dado de enfeite: o HUD do hero mostra hora, contagem, vagas, quadras e horários reais (vento e temperatura da areia ficaram de fora por não existir fonte), a chave mostra vagas numeradas e não há lista de duplas até as inscrições abrirem.
- **CTA**: "Inscrever" e "Inscrever dupla" levam a `APP_TOURNAMENTS_URL`. Quando o torneio for criado, trocar essa constante pelo link dele.
- **Paleta e tipos**: classes `o3-*` no `styles.scss` global (orçamento de 8 kB por folha), com variáveis que seguem os tokens do site: sempre escura, laranja da marca como único acento (detalhe e fundo de botão), areia como segunda cor, Archivo estreita em caixa alta nos títulos, Inter no texto e JetBrains Mono nos rótulos.
- **Palco (`OpenStage`)**: hero e roteiro da bola numa seção alta com o palco preso (`position: sticky`); ScrollTrigger só lê o progresso. O roteiro (`open-journey.ts`, com spec) é uma lista de paradas com texto, posição da bola, da câmera e das legendas técnicas: saque, quadra, anatomia, atletas, árbitro, cadeiras e cooler (Gelo Mineral), mesa de frutas, máquina de açaí (Fast Açaí), premiação (anéis e medalhas), show e brindes. Parada nova é mais um item em `JOURNEY` e o lugar dela em `scene/places.ts`.
- **Filme da arena**: da parada dos atletas em diante, um vídeo de 15 s cobre a cena 3D e a rolagem escolhe o quadro (`filmFrame` em `open-journey.ts`; `film` é o segundo do vídeo de cada parada e `filmFocus` o ponto que fica no centro na tela em pé). Arquivos em `public/video/open-2027/` (`arena.mp4`, 1600 px, e `arena-m.mp4`, 960 px), gerados no Higgsfield (MAGI-2) em 08/12/2026 a partir da foto da bola e codificados com um quadro-chave a cada 6 para a busca ser rápida (`ffmpeg -g 6 -keyint_min 6 -sc_threshold 0`). Só baixam quando o visitante sai do hero; sem o vídeo, a cena 3D segue até o fim. O filme não mostra marca de patrocinador (o cooler e a máquina de açaí saem sem logo; as marcas estão na legenda) e a banda tem mais de dois músicos: se trocar o vídeo, rever os tempos em `JOURNEY`.
- **Cena 3D (`scene/`)**: Three.js, num pacote à parte que só baixa depois da primeira pintura (`import()` em `OpenStage`); enquanto isso, e sem WebGL, fica uma bola desenhada em CSS. A bola oficial (Mikasa Beach Pro) é pintada em canvas (`ball.ts`), sem arquivo de imagem; a arena é maquete escura com arestas riscadas em claro (`kit.ts`). Os logos da Gelo Mineral e da Fast Açaí e a foto do tubo vêm de `public/img/patrocinadores/`. Celular: menos pixels, textura menor, câmera mais recuada. `prefers-reduced-motion`: sem giro, sem faíscas, a câmera salta de parada em parada.
- **Controles do hero**: vista aérea (planta da quadra com as cotas oficiais), som (a trilha sintetizada de `open-audio.ts`, que só começa no clique) e "segure para sacar" (ao soltar, a bola dispara e a página rola até a quadra; no teclado, Enter saca direto).
- **Seções, na ordem**: `OpenStage`, `OpenTorneio` (manifesto, números, ficha técnica, atrações), `OpenBracket` (chave dos vencedores com o caminho que acende; geometria em `open-bracket-paths.ts`, com spec; regras de `DRAW_RULES`), `OpenAthletes` (categorias, kit, retirada), `OpenArena` (planta ilustrativa: não é a planta real do Vegeton), `OpenInfo` (programação, pódio, sorteio e show), `OpenSponsors` (logos em monocromático; espaço sem marca sai como reservado, nunca nome de exemplo), `OpenSignup` (lotes, contagem, botão).
- **Conferir a cena**: o Browser pane do app não tem WebGL (mostra só a bola de CSS). Para ver o 3D, Chrome de verdade ou headless por CDP.

## Dados (Firestore)
- Config em `@nexago/firebase-config` (projeto `volley-track-dev-4596c` — mesmo projeto dev usado pelos outros apps Angular do workspace). Chaves de cliente não são secretas; a segurança vive nas `firestore.rules`.
- Apenas **leitura pública** (+ escrita pública nos formulários: contato, waitlist/lead, tracking de clique em link page). Repositórios em `src/lib/firestore/*.ts` — componentes não falam direto com o SDK.
- **Coleções lidas**: `tournaments`, `leagues`, `arenas` (+ subcoleção `courts`), `arenaSitesPublic` (mini-sites), `linkPageSlugs`/`linkPages` (+ subcoleção `links`), `blogPosts` (sempre com `status == 'published'` + `channels.site == true`; `author.photoUrl` quando o post tem autor cadastrado; corpo é texto puro, renderizado por binding escapado, nunca `[innerHTML]`; os blocos Torneio/Produto/Vídeo/Arena/Ranking leem o torneio, `storeShowcase/{id}` e `arenas/{id}` ao vivo e somem se o doc não existir ou não for público — componentes em `pages/blog/blocks/`), `blogCategories` (rótulo/cor/ordem/ativa, mesclado com as 6 de origem — `lib/firestore/blog-categories.ts`; falha = só as de origem), `public_profiles` e `artifacts/{projectId}/public/data/{athleteRankingsBySport,teamRankingsBySport,teams}` (bloco Ranking — espelho do ranking do app em `lib/firestore/rankings.ts`, com o custo do filtro de gênero documentado lá). Ver cada arquivo em `lib/firestore/` pro mapeamento exato de campos — a lógica de status de torneio (`tournament-status.ts`) é particularmente não-trivial, não reescrever sem entender o porquê de cada decisão (comentado no arquivo).
- Padrão de fetch: `signal` + `loading` + `.then()` no `constructor()`, ou `effect()` quando o dado depende de um `input()` de rota (o Router reaproveita a mesma instância entre navegações do mesmo padrão de rota — precisa de guarda de obsolescência, ver `liga-detail.page.ts` como referência).

## SEO — sem SSR, compensado por uma Cloud Function
CSR puro significa que bots que não executam JS (WhatsApp, Twitter, Facebook, LinkedIn, Slack, Telegram, Discord) nunca veem os `<meta>` que a página gera depois de montar. Solução: `functions/src/site-og-preview.ts` — uma Cloud Function que lê o Firestore direto (Admin SDK) e devolve HTML só com as meta tags certas (título, descrição, `og:image` usando a foto/logo real já salva no doc). O `.htaccess` redireciona **só User-Agents de bot conhecido** pra essa função nas rotas dinâmicas (`/torneios/:id`, `/ligas/:slug`, `/arena/:id`, `/s/:slug`, `/a/:slug`, `/o/:slug`, `/blog/:slug`); visitante humano nunca bate nessa regra.

Páginas estáticas (landing, `/torneios`, `/ligas`, `/arenas`, `/rankings`, `/docs`, `/blog`) não precisam disso — o `<title>`/`<meta>` genérico do `index.html` já é suficiente pra elas. `/blog/:slug` também passa pela `siteOgPreview` (fase 2 do blog: título · Blog nexaGO, `seoDescription`/subtítulo, capa); no navegador a página troca `<title>`/meta description/JSON-LD por conta própria.

Endereço: o `.htaccess` aponta para a function do **DEV em São Paulo** (`https://southamerica-east1-volley-track-dev-4596c.cloudfunctions.net/siteOgPreview`) — o endereço antigo (us-central1 do prod) respondia 404 em todas as rotas.

## Deploy
1. `npm run build:site` (a partir de `frontend/`) → gera `dist/site/browser/`.
2. Sobe o conteúdo de `dist/site/browser/` pro Hostinger via FTP/hPanel (mesmo processo manual do site antigo — mas agora é **muito mais simples**: um `index.html` + assets com hash, sem pastas por rota, porque é SPA pura — o roteamento client-side elimina o problema antigo de "torneio criado depois do build dá 404").
3. Cloud Function `siteOgPreview` precisa estar deployada (`cd functions && npm run deploy` ou `firebase deploy --only functions:siteOgPreview`) **antes** de publicar um `.htaccess` que referencie sua URL — confirme a URL real impressa pelo Firebase CLI e atualize o placeholder no `.htaccess` se divergir do alias padrão.
4. `firebase.json` já tem o hosting target `site` preparado (`dist/site/browser` + rewrite-all-to-index.html) caso o Firebase Hosting volte a ser usado no lugar do Hostinger.

## Skills & Plugins
Os skills de design do site antigo (`ui-ux-pro-max`, `brand`, `banner-design` etc.) ficaram em `site-legacy/.claude/skills/` — eram scoped ao workflow React/Next daquele projeto. Este app segue o mesmo fluxo de UI dos outros apps Angular do workspace, sem skill dedicado.

## Princípios (do projeto)
Simplicidade, legibilidade, escalabilidade, baixo acoplamento, alta coesão. Preservar retrocompatibilidade e nunca quebrar regras de negócio.
