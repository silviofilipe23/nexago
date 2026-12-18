import { type Routes } from '@angular/router';
import { authGuard } from '../auth/auth.guard';
import { onboardingGuard } from '../auth/onboarding.guard';
import { signupFirstGuard } from '../auth/signup-first.guard';

/**
 * Ranking Escada no portal do atleta (spec `2026-12-17-ranking-escada-design.md`, passo 5).
 * A lista dos rankings do atleta e as telas do grupo ficam no app; aqui moram a página pública
 * e o convite.
 */
export const ESCADA_ROUTES: Routes = [
  { path: '', pathMatch: 'full', redirectTo: '/competir' },
  {
    path: ':ladderId',
    loadComponent: () => import('./escada-page.component').then((m) => m.EscadaPageComponent),
  },
  {
    // O convite é para quem ainda não tem conta: sem sessão, a porta é o cadastro (com "Já tenho
    // conta" levando o mesmo `?redirect=`). `join` exige o cadastro básico, daí o onboarding.
    path: ':ladderId/convite/:token',
    canActivate: [signupFirstGuard, authGuard, onboardingGuard],
    loadComponent: () => import('./escada-invite.component').then((m) => m.EscadaInviteComponent),
  },
];
