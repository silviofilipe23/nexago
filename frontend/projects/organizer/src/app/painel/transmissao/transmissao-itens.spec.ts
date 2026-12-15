import { DEFAULT_BROADCAST_CONTROL, type BroadcastControl } from '../data/broadcast-control';
import { txChavePatch, txJuntaPatches, txTelasNoAr, txTrocaDeTelaPatch, type TxItem, type TxItemKey } from './transmissao-itens';

function item(key: TxItemKey, over: Partial<TxItem> = {}): TxItem {
  return { key, nome: key, resumo: '', on: false, ...over } as TxItem;
}

const C: BroadcastControl = DEFAULT_BROADCAST_CONTROL;

describe('chaves e troca de tela da Transmissão', () => {
  describe('txChavePatch', () => {
    it('gráfico de chave simples grava só a chave dele', () => {
      expect(txChavePatch(C, 'donation', false)).toEqual({ graphics: { donation: false } });
      expect(txChavePatch(C, 'scoreboard', true)).toEqual({ graphics: { scoreboard: true } });
    });

    it('tela com objeto próprio preserva o resto do estado', () => {
      const c: BroadcastControl = { ...C, grade: { on: false, categoryId: 'cat1' } };
      expect(txChavePatch(c, 'grade', true)).toEqual({ grade: { on: true, categoryId: 'cat1' } });
      expect(txChavePatch(c, 'multi', true)).toEqual({ multi: { ...C.multi, on: true } });
    });

    it('resumo da partida grava summaryOn', () => {
      expect(txChavePatch(C, 'summary', true)).toEqual({ summaryOn: true });
    });

    it('disparos e a tarja de entrevista não têm chave', () => {
      for (const key of ['lances', 'atleta', 'comentaristas', 'interview'] as const) {
        expect(txChavePatch(C, key, true)).toEqual({});
      }
    });
  });

  describe('txJuntaPatches', () => {
    it('soma as chaves de graphics em vez de ficar com as do último', () => {
      expect(txJuntaPatches([{ graphics: { donation: false } }, { graphics: { sponsors: false } }, { summaryOn: false }])).toEqual({
        graphics: { donation: false, sponsors: false },
        summaryOn: false,
      });
    });

    it('sem graphics em nenhum patch, não inventa a chave', () => {
      expect(txJuntaPatches([{ summaryOn: true }, {}])).toEqual({ summaryOn: true });
      expect(txJuntaPatches([])).toEqual({});
    });
  });

  describe('txTelasNoAr', () => {
    it('só as telas cheias que estão no ar', () => {
      const items = [item('grade', { tela: true, on: true }), item('intervalo', { tela: true }), item('bolao', { on: true })];
      expect(txTelasNoAr(items).map((i) => i.key)).toEqual(['grade']);
    });
  });

  describe('txTrocaDeTelaPatch', () => {
    const c: BroadcastControl = { ...C, intervalo: { ...C.intervalo, on: true }, summaryOn: true };
    const items = [
      item('grade', { tela: true }),
      item('intervalo', { tela: true, on: true }),
      item('summary', { tela: true, on: true }),
      item('bolao', { on: true }),
    ];

    it('ao ligar uma tela cheia, desliga as outras telas cheias no ar', () => {
      expect(txTrocaDeTelaPatch(c, items, 'grade')).toEqual({ intervalo: { ...C.intervalo, on: false }, summaryOn: false });
    });

    it('não desliga a própria tela nem o que não é tela cheia', () => {
      const patch = txTrocaDeTelaPatch(c, items, 'intervalo');
      expect(patch).toEqual({ summaryOn: false });
      expect(patch.bolao).toBeUndefined();
    });

    it('ligar uma faixa ou um canto não troca tela nenhuma', () => {
      expect(txTrocaDeTelaPatch(c, items, 'bolao')).toEqual({});
    });
  });
});
