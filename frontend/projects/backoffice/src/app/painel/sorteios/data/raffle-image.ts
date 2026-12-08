/**
 * Capa e fotos dos prêmios. Tipo e bytes espelham a rule do Storage (`raffles/{raffleId}/`:
 * JPG/PNG/WebP < 5 MB) — mudar os dois juntos. As telas do atleta cortam pelo centro, em quadrado
 * na galeria de prêmios.
 */
const IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp'];
const IMAGE_MAX_BYTES = 5 * 1024 * 1024;

export const RAFFLE_IMAGE_SPEC = 'JPG, PNG ou WebP até 5 MB · quadrada, com o item no centro';

/** O que o arquivo tem de errado para subir, ou `null`. */
export function raffleImageError(file: Pick<File, 'type' | 'size'>): string | null {
  if (!IMAGE_TYPES.includes(file.type)) return 'Use JPG, PNG ou WebP.';
  return file.size >= IMAGE_MAX_BYTES ? 'A foto passa de 5 MB.' : null;
}

/** Extensão do arquivo no Storage pelo tipo (o nome é único por envio). */
export function raffleImageExtension(type: string): string {
  if (type === 'image/png') return 'png';
  if (type === 'image/webp') return 'webp';
  return 'jpg';
}
