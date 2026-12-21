import { computed, signal } from '@angular/core';

/** Falha de carregamento por fonte (watcher): um snapshot bom da mesma fonte limpa a falha. */
export class DestaqueLoadState {
  private readonly failed = signal<ReadonlySet<string>>(new Set());
  readonly anyFailed = computed(() => this.failed().size > 0);

  ok(source: string): void {
    if (!this.failed().has(source)) return;
    this.failed.update((set) => new Set([...set].filter((s) => s !== source)));
  }

  fail(source: string): void {
    this.failed.update((set) => new Set([...set, source]));
  }

  /** Envolve o callback de dados: registra o sucesso e repassa o valor. */
  onData<T>(source: string, apply: (value: T) => void): (value: T) => void {
    return (value) => {
      this.ok(source);
      apply(value);
    };
  }

  onError(source: string): () => void {
    return () => this.fail(source);
  }
}
