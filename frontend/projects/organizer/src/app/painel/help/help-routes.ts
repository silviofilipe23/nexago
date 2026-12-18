/** Bases dos níveis do menu, com os parâmetros que as rotas usam (`/painel/eventos/:id`). */
export const TOURNAMENT_BASE = '/painel/eventos/:id';
export const CATEGORY_BASE = `${TOURNAMENT_BASE}/categorias/:catId`;
export const LEAGUE_BASE = '/painel/ligas/:leagueId';
