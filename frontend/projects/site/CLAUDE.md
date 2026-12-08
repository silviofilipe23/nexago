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

## Open 2027 — página de pré-lançamento (`/open-2027`)
Landing imersiva do nexaGO Beach Volley Open 2027 (sábado, 13/03/2027, num dia só: 4 quadras de jogo mais 1 de aquecimento, categorias em dupla eliminatória, primeiro saque às 08h00 e finais às 18h00; decisão do dono em 03/12/2026), em `pages/open-2027/`. Sai sem o cabeçalho e o rodapé do site (`BARE_PREFIXES` em `app.ts`) e é sempre noturna (`nx-night`).

- **Conteúdo**: tudo em `open-data.ts` (com spec), tirado do plano do torneio. O que o plano marca "a definir" fica de fora (prêmio dos Iniciantes, formato do qualify, parceiro de mídia). `SCHEDULE` tem só os horários que o dono deu (07h30 congresso técnico, 08h00 primeiro saque, 17h30 semifinais da chave dos vencedores, 18h00 finais, 19h00 premiação e show ao vivo, 19h01 resenha liberada); não inventar horário de outra fase. `note` é opcional: sem frase de apoio confirmada, o momento mostra só hora e título. A fase das inscrições (`signupPhase`) troca a contagem e os títulos sozinha em 11/01, 08/02 e 01/03.
- **CTA**: todo botão é `OpenCta` e leva a `APP_TOURNAMENTS_URL` (lista de torneios do app/portal do atleta). Quando o torneio for criado, trocar essa constante pelo link dele.
- **Seções, na ordem**: `OpenGate` (contador + entrar com ou sem som), `OpenHero`, `OpenManifesto` (faixa, frase que acende, números), `OpenAttractions` (rolagem horizontal, artes em `OpenAttractionArt`), `OpenCategories`, `OpenDraw` (chave principal: 16 duplas por categoria; no Open, passando de 16, qualify automático na sexta, 12/03, valendo 4 vagas, e preferência das outras 12 para as duplas de nível Open; nos Iniciantes, lista de espera. Cartões em `DRAW_RULES`), `OpenSunday` (o sábado hora a hora, do congresso técnico à resenha liberada, com o céu mudando), `OpenJersey` (nome e número na regata), `OpenKit` (kit do atleta e retirada), `OpenPodiumGifts` (brindes dos parceiros para o pódio), `OpenExtras` (sorteios e atrações fora da quadra), `OpenSponsors` (patrocinadores por cota), `OpenSignup` (lotes e chamada final).
- **Kit do atleta**: `KIT_ITEMS` (uniforme, toalha personalizada, Carbogel e brindes dos patrocinadores, decisão do dono em 01/12/2026; o cartão da pulseira saiu em 03/12/2026, a pedido do dono) e `KIT_PICKUP` (retirada, do plano). Em 02/12/2026 entrou o tubo de açaí da Fast Açaí (`icon: 'acai'`), o único item com marca e com `photo` (a foto do produto, em `public/img/patrocinadores/`); item com `photo` mostra a foto no lugar do desenho. São cinco cartões, em 3 colunas no desktop. Nos demais, sem quantidade, tamanho, valor nem marca de patrocinador; os desenhos são traço genérico. `COURT_PERKS` é o que o atleta encontra na quadra fora do kit (água em todas as quadras, decisão do dono em 02/12/2026) e vira a linha "Na quadra" abaixo da retirada.
- **Brindes do pódio e extras** (decisão do dono em 02/12/2026): `PODIUM_GIFTS` é uma linha por brinde, com o lugar do pódio (`place`); a seção empilha os vales de cada degrau. `EXTRAS` é uma linha por sorteio, atração ou brinde; o `kind` (`draw`, `show`, `gift`) escolhe o rótulo e o desenho do cartão, e um tipo novo pede um `@case` em `OpenExtras`. `partner.instagram` vai sem arroba e vira link. O prêmio em dinheiro do Open (`OPEN_CASH_PRIZES`: R$ 2.000, R$ 1.200 e R$ 800, valores do dono em 02/12/2026) é o primeiro vale de cada degrau e a mesma constante alimenta a atração de prêmio e o cartão das categorias; vale sem `partner` é prêmio do torneio e mostra o `scope`. `PODIUM_BONUSES` é o que vale para o pódio inteiro de uma categoria (inscrição isenta na próxima etapa para o Iniciante) e vira faixa abaixo dos degraus. O `kind` `ranking` em `EXTRAS` é o uniforme diferenciado do top 3 do ranking de equipes. Sem dia, horário, quem concorre ao sorteio nem em quais categorias o brinde vale: nada disso foi definido. Também não foi definido se prêmio e brinde são por atleta ou por dupla, qual ranking de equipes conta nem como é o uniforme diferenciado. Seção nova depois do domingo desloca o pico da trilha (`MUSIC_PEAK_AT` em `open.page.ts`, o ponto da página em que as finais terminam).
- **Patrocinadores**: as cotas (`SPONSOR_TIERS`: 1 Master, 2 Ouro, 4 Prata, 4 de apoio) vêm do plano. `SPONSORS` tem a Fast Açaí e a Gelo Mineral na Prata (dono, 02/12/2026); espaço sem marca sai como "Espaço reservado" (tracejado). Para anunciar uma marca, incluir `{ tier, name, logo }` em `SPONSORS` com o logo em `public/img/patrocinadores/`; o espaço da cota passa a mostrar o logo sozinho. Todo espaço mostra só o logo, sem frase (decisão do dono em 02/12/2026): o que a marca dá aos campeões vai para `PODIUM_GIFTS` (o mês de personal do CT Goiânia Sports, apoiador; a Fast Salgados e a Maximize Fisioterapia, também apoiadoras, entram só com o logo) e a água da Gelo Mineral segue na linha "Na quadra" do kit. Logo com traço preto vai com fundo branco de cantos arredondados no próprio arquivo, senão some no fundo escuro. Nunca pôr nome ou logo de exemplo.
- **Cenas presas**: usam `position: sticky` + ScrollTrigger só para ler o progresso (sem `pin`), então não dependem da ordem de criação como as cenas da home.
- **Trilha**: `open-audio.ts` sintetiza a música com Web Audio (não há arquivo). A rolagem define a intensidade; as finais disparam os estalos de faísca. Para trocar por uma faixa gravada, basta manter a mesma interface (`start`, `setMuted`, `setIntensity`, `spark`, `dispose`).
- **Estilo**: as classes `op-*` compartilhadas ficam no `styles.scss` global (orçamento de 8 kB por folha). Não usar `ring` como nome de classe: é utilitário do Tailwind. Comentário dentro de `styles:`/`template:` não pode ter crase.
- Fotos reaproveitadas da home (`final`, `match`, `atleta`); o espumante entra no pódio (atração 05, grade das 18h40 e faixa), por decisão do dono em 01/12/2026, sem marca, quantidade nem quem estoura, que o plano ainda não define; as artes das atrações e a regata são desenhadas (CSS/SVG/canvas), a regata com aviso de "arte ilustrativa".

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
