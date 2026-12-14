import { inject } from '@angular/core';
import { toObservable } from '@angular/core/rxjs-interop';
import { CanActivateFn, Router } from '@angular/router';
import { filter, map, take } from 'rxjs/operators';
import { AuthService } from './auth.service';
import { postLoginTarget } from './post-login-target';

/**
 * Tela de login para quem já tem sessão: a sessão do Firebase sobrevive ao fechar a
 * aba (persistência local), mas a raiz do portal redireciona pra `/entrar` — sem este
 * guard o organizador reabria o site, caía no formulário e achava que tinha sido
 * deslogado. Quem já pode abrir o painel vai direto pra ele (ou pro `?redirect=`).
 *
 * Conta logada SEM acesso ao painel continua vendo o formulário: mandá-la pro
 * `/painel` faria o `organizerGuard` devolvê-la pra cá, em loop.
 */
export const guestGuard: CanActivateFn = (route) => {
  const auth = inject(AuthService);
  const router = inject(Router);
  return toObservable(auth.authReady).pipe(
    filter((ready) => ready),
    take(1),
    map(() => {
      if (!auth.canAccessPanel()) {
        return true;
      }
      return router.parseUrl(postLoginTarget(route.queryParamMap.get('redirect')));
    }),
  );
};
