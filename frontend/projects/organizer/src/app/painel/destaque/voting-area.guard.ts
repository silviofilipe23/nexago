import { inject } from '@angular/core';
import { Router, type CanActivateFn } from '@angular/router';
import { canUseVotingArea } from '../data/media-access';
import { StaffRoleLookup } from '../shell/staff-role-lookup';
import { VotingMenuService } from '../shell/voting-menu.service';

/** `eventos/:id/destaque/**`: só com `appConfig/tournamentVoting.enabled` ligada e papel de dono
 *  ou gestor no torneio. Qualquer outro caso volta pra visão geral do torneio. */
export const votingAreaGuard: CanActivateFn = async (route) => {
  const router = inject(Router);
  const tournamentId = route.pathFromRoot.map((r) => r.paramMap.get('id')).find((id) => !!id) ?? '';
  const [enabled, role] = await Promise.all([inject(VotingMenuService).isEnabled(), inject(StaffRoleLookup).effectiveRoleIn(tournamentId)]);
  return enabled && canUseVotingArea(role) ? true : router.parseUrl(`/painel/eventos/${tournamentId}`);
};
