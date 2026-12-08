import { callableErrorMessage } from '../../data/callable-error';

/** Códigos em que a mensagem da callable de sorteio já vem em português e diz o que fazer. */
const SERVER_MESSAGE_CODES = ['functions/not-found', 'functions/failed-precondition', 'functions/invalid-argument', 'functions/aborted'];

/**
 * Mensagem para a tela. As callables de `raffles.ts` respondem em português ("Sorteio não
 * encontrado.", "Encerre antes de sortear."); o helper geral traduz `not-found` como usuário, então
 * aqui a mensagem do servidor vem primeiro nesses códigos.
 */
export function raffleErrorMessage(error: unknown): string {
  const code = typeof (error as { code?: unknown })?.code === 'string' ? (error as { code: string }).code : '';
  const message =
    typeof (error as { message?: unknown })?.message === 'string' ? (error as { message: string }).message : '';
  if (message && SERVER_MESSAGE_CODES.includes(code)) return message;
  return callableErrorMessage(error);
}
