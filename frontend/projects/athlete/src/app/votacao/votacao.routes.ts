import { type Routes } from '@angular/router';

/**
 * Votação do destaque (link do QR do telão). As duas telas abrem SEM login: o visitante vê o prêmio
 * e a parcial, e "Entrar para votar" leva ao login com volta para a mesma categoria.
 */
export const VOTACAO_ROUTES: Routes = [
  {
    path: ':tournamentId',
    loadComponent: () => import('./votacao-torneio.component').then((m) => m.VotacaoTorneioComponent),
  },
  {
    path: ':tournamentId/:categoryId',
    loadComponent: () => import('./votacao-categoria.component').then((m) => m.VotacaoCategoriaComponent),
  },
];
