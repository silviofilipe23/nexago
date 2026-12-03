/**
 * Post do blog que lança a Retrospectiva 2026 ("Seu 2026 na areia") e ensina a compartilhar (03/12/2026).
 * Capa: capa.jpg (1600×900). Corpo: compartilhar.webp e telas.webp (render.sh). Telas reais do app com os
 * dados fictícios dos testes (render_slides_test.dart).
 *
 * O que o texto afirma foi conferido no código em 03/12/2026: year_recap_page.dart (toque 35%/65%, botão
 * "Compartilhar" / "Postar meu 2026", PNG 1080×1920 pela folha nativa), year_recap_slides.dart (telas e
 * estilos), year_recap_home_card.dart (card da Início), year-recap-callable.ts (cache de 12 h no ano
 * corrente, só o dono lê, aulas fora das horas). Mudou a regra, revise o post.
 *
 * `img(nome)` devolve a URL pública da imagem já enviada ao Storage.
 */
// Autor "nexaGO" (blogAuthors, ver ../autor/): o save copia nome, função e foto do cadastro.
const AUTHOR = {id: "3AApFYt4luE9r09mIVsN", name: "nexaGO", role: "Equipe nexaGO"};

const P = (text) => ({type: "paragraph", text});
const H = (text) => ({type: "heading", text});
const L = (...items) => ({type: "list", items});
const Q = (text) => ({type: "quote", text});
const IMG = (url, caption) => ({type: "image", url, caption});

module.exports = (img) => ({
  key: "retrospectiva-2026",
  cover: "capa.jpg",
  category: "guia",
  sport: "all",
  author: AUTHOR,
  channels: {app: true, site: true},
  featured: false,
  push: {enabled: true, city: null, sport: "all"},
  status: "draft",
  publishAt: null,
  // Título e subtítulo viram o título e o texto do push que avisa os atletas na publicação.
  title: "Seu 2026 na areia: a retrospectiva chegou, pronta para o story",
  subtitle: "Horas em quadra, arena do ano, torneios, parceria, rival e o seu estilo de jogo, em telas prontas para postar. Veja como abrir e compartilhar.",
  slug: "retrospectiva-2026-seu-ano-na-areia",
  seoDescription: "Veja como abrir a Retrospectiva 2026 do nexaGO e postar no story as suas horas em quadra, torneios, parceria, rival e estilo de jogo.",
  tags: ["retrospectiva", "compartilhar", "instagram"],
  // Ainda não há destino "retrospectiva" para a chamada: o texto leva ao card da Início.
  cta: null,
  body: [
    P("Dezembro chegou e, com ele, a vontade de olhar para trás. Quantas horas você passou com o pé na areia? Qual arena virou a sua segunda casa? Com quem você mais dividiu a quadra, e quem você mais encontrou do outro lado da rede?\n\nA Retrospectiva 2026 do nexaGO responde tudo isso com o que você jogou pelo app, em telas no formato do story, prontas para postar."),
    H("Onde encontrar"),
    P("Abra o app e procure, na Início, o card laranja \"Seu 2026 na areia\". Um toque e a retrospectiva começa a se montar com os seus números."),
    P("Para avançar, toque no lado direito da tela. Para voltar, no lado esquerdo. O \"×\" no alto fecha quando você quiser."),
    IMG(img("compartilhar"), "O card na Início, as telas da retrospectiva e o resumo do ano indo para o story."),
    H("O que entra no seu ano"),
    L(
      "Tempo em quadra: as horas de areia, os dias de jogo, as reservas, as peladas e o mês em que você mais jogou.",
      "Arena do ano: onde você mais jogou, com o seu dia da semana e o seu horário preferidos.",
      "Torneios: quantos você disputou, em quantas cidades, os títulos e os pódios.",
      "Partidas de torneio: vitórias, aproveitamento, a maior sequência e o set mais suado do ano.",
      "Parceria do ano: quem mais dividiu a quadra com você, com os jogos, as vitórias e os torneios juntos.",
      "Rival do ano: quem você mais enfrentou e como ficou o placar dos confrontos.",
      "Evolução: quanto o seu rating subiu, o seu nível, o seu Elo e os pontos no ranking do ano.",
      "Estilo de jogo: o perfil que mais combina com o seu ano. Pode dar Rato de quadra, Máquina de vitórias, Pé na estrada, Dupla fiel, Alma da resenha ou Pódio é rotina.",
      "Resumo: o seu ano inteiro numa tela só.",
    ),
    P("Cada tela só aparece se tiver história para contar: quem não jogou torneio, por exemplo, não vê a tela de torneios. Quem jogou pouco recebe uma versão mais curta. Por enquanto, as aulas não entram na conta das horas."),
    IMG(img("telas"), "Arena do ano, torneios, parceria, rival e evolução. Números de um ano de exemplo."),
    H("Como compartilhar"),
    P("Toda tela tem o botão \"Compartilhar\". Ele gera a imagem já no tamanho do story e abre as opções do seu celular: Instagram, WhatsApp, salvar na galeria, o que você preferir. Na última tela, a do resumo, o botão vira \"Postar meu 2026\"."),
    L(
      "Poste uma tela por story e conte o seu ano em sequência, ou vá direto no resumo.",
      "Na tela da parceria e na do rival, marque a sua dupla e o seu rival. A resenha agradece.",
      "Marque o @nexagobr e use a #VamosNexa: queremos ver o seu ano na areia.",
    ),
    H("Seus números, sua escolha"),
    P("A retrospectiva é só sua: ninguém mais vê os seus números no app. Para as redes vai apenas a tela que você decidir compartilhar."),
    P("E o ano ainda não acabou. Até 31 de dezembro, cada jogo novo entra na conta, e a retrospectiva se atualiza em até 12 horas. Ainda dá tempo de aumentar aquele número de horas em quadra."),
    Q("Seu ano na areia merece mais do que ficar na memória. Poste o seu 2026."),
  ],
});
