import { readSidebarCollapsed, SIDEBAR_COLLAPSED_KEY, storeSidebarCollapsed } from './sidebar-collapse';

function memoryStorage(): Storage {
  const data = new Map<string, string>();
  return {
    get length() {
      return data.size;
    },
    clear: () => data.clear(),
    getItem: (k) => data.get(k) ?? null,
    key: (i) => [...data.keys()][i] ?? null,
    removeItem: (k) => void data.delete(k),
    setItem: (k, v) => void data.set(k, v),
  };
}

describe('sidebar-collapse', () => {
  it('abre expandido quando não há preferência salva', () => {
    expect(readSidebarCollapsed(memoryStorage())).toBeFalse();
  });

  it('lembra o sidenav recolhido e volta a expandir', () => {
    const storage = memoryStorage();

    storeSidebarCollapsed(true, storage);
    expect(storage.getItem(SIDEBAR_COLLAPSED_KEY)).toBe('1');
    expect(readSidebarCollapsed(storage)).toBeTrue();

    storeSidebarCollapsed(false, storage);
    expect(storage.getItem(SIDEBAR_COLLAPSED_KEY)).toBeNull();
    expect(readSidebarCollapsed(storage)).toBeFalse();
  });

  it('não quebra quando o storage lança (aba anônima, dados bloqueados)', () => {
    const throwing = {
      getItem: () => {
        throw new Error('blocked');
      },
      setItem: () => {
        throw new Error('blocked');
      },
      removeItem: () => {
        throw new Error('blocked');
      },
    };

    expect(readSidebarCollapsed(throwing)).toBeFalse();
    expect(() => storeSidebarCollapsed(true, throwing)).not.toThrow();
  });

  it('sem storage disponível, abre expandido e ignora a gravação', () => {
    expect(readSidebarCollapsed(null)).toBeFalse();
    expect(() => storeSidebarCollapsed(true, null)).not.toThrow();
  });
});
