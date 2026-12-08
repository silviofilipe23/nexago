import { type Routes } from '@angular/router';
import { authGuard } from '../auth/auth.guard';
import { onboardingGuard } from '../auth/onboarding.guard';

/**
 * Sorteio nexaGO para atletas. A lista é do atleta logado; o sorteio (`/sorteios/:raffleId`) é o
 * link público que a equipe divulga e abre SEM login — o visitante vê prêmios, requisitos e
 * resultado, e o "Quero participar" leva ao cadastro com volta para cá.
 */
export const SORTEIOS_ROUTES: Routes = [
  {
    path: '',
    canActivate: [authGuard, onboardingGuard],
    loadComponent: () => import('./raffle-list.component').then((m) => m.RaffleListComponent),
  },
  {
    path: ':raffleId',
    loadComponent: () => import('./raffle-detail.component').then((m) => m.RaffleDetailComponent),
  },
];
