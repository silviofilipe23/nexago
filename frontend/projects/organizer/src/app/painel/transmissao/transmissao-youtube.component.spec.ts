import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { FakeTransmissaoData } from './transmissao-data.fake';
import { TransmissaoDataService } from './transmissao-data.service';
import { TransmissaoYoutubeComponent } from './transmissao-youtube.component';

const ID = 'dQw4w9WgXcQ';

async function mount(fake = new FakeTransmissaoData()) {
  TestBed.configureTestingModule({
    imports: [TransmissaoYoutubeComponent],
    providers: [provideZonelessChangeDetection(), { provide: TransmissaoDataService, useValue: fake }],
  });
  const fixture = TestBed.createComponent(TransmissaoYoutubeComponent);
  await fixture.whenStable();
  const el = fixture.nativeElement as HTMLElement;
  const input = () => el.querySelector<HTMLInputElement>('#og-yt-link')!;
  const court = () => el.querySelector<HTMLSelectElement>('#og-yt-court')!;
  const button = (label: string) =>
    [...el.querySelectorAll<HTMLButtonElement>('button')].find((b) => b.textContent?.trim() === label) ?? null;
  const type = async (value: string) => {
    input().value = value;
    input().dispatchEvent(new Event('input'));
    await fixture.whenStable();
  };
  const click = async (label: string) => {
    button(label)!.click();
    await fixture.whenStable();
    await fixture.whenStable();
  };
  return { fixture, fake, el, input, court, button, type, click };
}

describe('TransmissaoYoutubeComponent (Live no app)', () => {
  it('sem live: fora do ar, campo vazio e quadra do overlay pré-escolhida', async () => {
    const { el, input, court, button } = await mount();
    expect(el.querySelector('.og-yt-state')?.textContent?.trim()).toBe('Fora do ar');
    expect(input().value).toBe('');
    expect(court().value).toBe('q1');
    expect(button('Pôr no ar')).not.toBeNull();
    expect(button('Encerrar')).toBeNull();
  });

  it('link inválido não grava e explica o que colar', async () => {
    const { fake, el, type, click } = await mount();
    await type('https://www.youtube.com/@nexago/live');
    expect(el.querySelector('[role="alert"]')).toBeNull(); // sem erro antes de tentar
    await click('Pôr no ar');
    expect(fake.savedLiveStreams).toEqual([]);
    expect(el.querySelector('[role="alert"]')?.textContent).toContain('link da transmissão');
  });

  it('põe no ar só com o id do vídeo e a quadra escolhida', async () => {
    const { fake, el, court, type, click, fixture } = await mount();
    await type(`https://www.youtube.com/live/${ID}?si=abc`);
    court().value = 'q2';
    court().dispatchEvent(new Event('change'));
    await fixture.whenStable();
    await click('Pôr no ar');
    expect(fake.savedLiveStreams).toEqual([{ videoId: ID, status: 'live', courtId: 'q2' }]);
    expect(el.querySelector('.og-yt-state')?.textContent?.trim()).toBe('NO AR');
    expect(el.querySelector('.og-yt-dica')?.textContent).toContain('Quadra 2');
  });

  it('"Torneio inteiro" grava courtId null', async () => {
    const { fake, court, type, click, fixture } = await mount();
    await type(ID);
    court().value = '';
    court().dispatchEvent(new Event('change'));
    await fixture.whenStable();
    await click('Pôr no ar');
    expect(fake.savedLiveStreams[0].courtId).toBeNull();
  });

  it('no ar: mostra o link salvo, Atualizar só com mudança, Encerrar tira do ar', async () => {
    const fake = new FakeTransmissaoData();
    fake.liveStream.set({ videoId: ID, status: 'live', courtId: 'q1', startedAtMs: Date.UTC(2026, 11, 3, 17, 5) });
    const { el, input, button, type, click } = await mount(fake);

    expect(input().value).toBe(`https://youtu.be/${ID}`);
    expect(button('Atualizar')!.disabled).toBeTrue();
    expect(el.querySelector<HTMLAnchorElement>('.og-yt-dica a')!.href).toBe(`https://www.youtube.com/watch?v=${ID}`);

    await type('https://youtu.be/aBcDeFgHiJ0');
    expect(button('Atualizar')!.disabled).toBeFalse();
    await click('Atualizar');
    expect(fake.savedLiveStreams.at(-1)).toEqual({ videoId: 'aBcDeFgHiJ0', status: 'live', courtId: 'q1' });

    await click('Encerrar');
    expect(fake.savedLiveStreams.at(-1)).toEqual({ videoId: 'aBcDeFgHiJ0', status: 'ended', courtId: 'q1' });
    expect(el.querySelector('.og-yt-state')?.textContent?.trim()).toBe('Fora do ar');
    expect(button('Pôr no ar')).not.toBeNull();
  });

  it('escrita recusada avisa na faixa', async () => {
    const fake = new FakeTransmissaoData();
    fake.failLiveStreamWrites = true;
    const { el, type, click } = await mount(fake);
    await type(ID);
    await click('Pôr no ar');
    expect(el.querySelector('[role="alert"]')?.textContent).toContain('Não deu pra salvar a live');
    expect(el.querySelector('.og-yt-state')?.textContent?.trim()).toBe('Fora do ar');
  });
});
