import { ChangeDetectionStrategy, Component, input, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter, withComponentInputBinding, type Route, type Routes } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { routes } from '../../app.routes';
import { PanelContextService } from '../shell/panel-context.service';
import { KobTelaOcultaComponent } from './kob-tela-oculta.component';

@Component({
  selector: 'og-tela-duble',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `tela {{ id() }}|{{ catId() }}`,
})
class TelaDubleComponent {
  readonly id = input<string>('');
  readonly catId = input<string>('');
}

/** As rotas REAIS da categoria, com um dublê no lugar das telas que fazem I/O. */
function findRoute(list: Routes, path: string): Route | null {
  for (const route of list) {
    if (route.path === path) return route;
    const nested = findRoute(route.children ?? [], path);
    if (nested) return nested;
  }
  return null;
}

function withDoubles(route: Route): Route {
  const { loadComponent, children, ...rest } = route;
  if (children) {
    return { ...rest, ...(loadComponent ? { component: KobTelaOcultaComponent } : {}), children: children.map(withDoubles) };
  }
  return { ...rest, component: TelaDubleComponent };
}

const categoryChildren = findRoute(routes, 'categorias/:catId')!.children!;
const hidden = categoryChildren.filter((r) => r.path === 'grupos' || r.path === 'sorteio').map(withDoubles);

describe('KobTelaOcultaComponent nas rotas da categoria', () => {
  const category = signal<{ bracketFormat: string | null } | null>(null);

  async function open(path: string, bracketFormat: string | null): Promise<HTMLElement> {
    category.set({ bracketFormat });
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter(
          [{ path: 'painel/eventos/:id', children: [{ path: 'categorias/:catId', children: hidden }] }],
          withComponentInputBinding(),
        ),
        { provide: PanelContextService, useValue: { category, crumbs: () => [], categoryBase: () => '/painel/eventos/t1/categorias/c1' } },
      ],
    });
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl(`/painel/eventos/t1/categorias/c1/${path}`);
    await harness.fixture.whenStable();
    return harness.fixture.nativeElement as HTMLElement;
  }

  for (const path of ['grupos', 'sorteio', 'sorteio/console']) {
    it(`${path}: em outro formato a tela abre e recebe id e catId`, async () => {
      const host = await open(path, 'groups_knockout');
      expect(host.textContent).toContain('tela t1|c1');
    });

    it(`${path}: no Rei/Rainha da Praia mostra o caminho do Chaveamento`, async () => {
      const host = await open(path, 'king_of_beach');
      expect(host.textContent).not.toContain('tela t1');
      expect(host.querySelector('a.og-kth-link')!.getAttribute('href')).toBe('/painel/eventos/t1/categorias/c1/chave');
      expect(host.textContent).toContain(path === 'grupos' ? 'Os grupos ficam no Chaveamento' : 'não usa sorteio ao vivo');
    });
  }
});
