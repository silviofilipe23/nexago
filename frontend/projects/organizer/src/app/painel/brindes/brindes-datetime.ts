/** Conversão entre milissegundos e o valor de `<input type="datetime-local">` (hora local). */

function pad(n: number): string {
  return String(n).padStart(2, '0');
}

export function toDateTimeLocal(millis: number | null): string {
  if (millis == null) return '';
  const d = new Date(millis);
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

/** `''` ou valor inválido → `null`. */
export function fromDateTimeLocal(value: string): number | null {
  if (!value) return null;
  const millis = new Date(value).getTime();
  return Number.isFinite(millis) ? millis : null;
}
