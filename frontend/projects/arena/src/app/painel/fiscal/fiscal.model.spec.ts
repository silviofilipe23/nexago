import {
  mapFiscalConfig,
  fiscalConfigStatusLabel,
  FISCAL_MODE_LABEL,
  hasIbsCbsErrors,
  ibsCbsErrors,
  isIbsCbsEmpty,
  patchIbsCbs,
  toServicePayload,
  type FiscalServiceView,
} from './fiscal.model';

describe('mapFiscalConfig', () => {
  it('devolve null quando a arena não tem config', () => {
    expect(mapFiscalConfig(undefined)).toBeNull();
  });

  it('mapeia os campos e o catálogo de serviços', () => {
    const config = mapFiscalConfig({
      cnpj: '12345678000199',
      razaoSocial: 'Arena X Ltda',
      inscricaoMunicipal: '123456',
      services: [{ id: 's1', codigoMunicipal: '3.03', descricao: 'Quadra', aliquotaIss: 2 }],
      mode: 'always',
      status: 'active',
    });
    expect(config?.cnpj).toBe('12345678000199');
    expect(config?.services.length).toBe(1);
    expect(config?.mode).toBe('always');
  });

  it('assume rascunho e desligado quando os campos faltam', () => {
    const config = mapFiscalConfig({ cnpj: '12345678000199' });
    expect(config?.status).toBe('draft');
    expect(config?.mode).toBe('off');
    expect(config?.services).toEqual([]);
  });
});

describe('fiscalConfigStatusLabel', () => {
  it('traduz cada status para português', () => {
    expect(fiscalConfigStatusLabel('draft')).toBe('Rascunho');
    expect(fiscalConfigStatusLabel('testing')).toBe('Em teste');
    expect(fiscalConfigStatusLabel('active')).toBe('Ativa');
    expect(fiscalConfigStatusLabel('error')).toBe('Com erro');
  });

  it('rotula os modos', () => {
    expect(FISCAL_MODE_LABEL.always).toBe('Emitir sempre');
    expect(FISCAL_MODE_LABEL.on_demand).toBe('Só quando o cliente pedir');
    expect(FISCAL_MODE_LABEL.off).toBe('Desligado');
  });
});

describe('isIbsCbsEmpty', () => {
  it('considera vazio o serviço sem classificação, nulo ou só com espaços', () => {
    expect(isIbsCbsEmpty(undefined)).toBeTrue();
    expect(isIbsCbsEmpty(null)).toBeTrue();
    expect(isIbsCbsEmpty({ situacaoTributaria: ' ', classificacaoTributaria: '' })).toBeTrue();
  });

  it('não é vazio quando qualquer campo foi preenchido', () => {
    expect(isIbsCbsEmpty({ situacaoTributaria: '', classificacaoTributaria: '', codigoNbs: '1' })).toBeFalse();
  });
});

describe('ibsCbsErrors', () => {
  it('não acusa nada no serviço sem códigos', () => {
    expect(ibsCbsErrors(null)).toEqual({});
  });

  it('aceita a quadra como locação (200 / 200027)', () => {
    expect(ibsCbsErrors({ situacaoTributaria: '200', classificacaoTributaria: '200027' })).toEqual({});
  });

  it('aceita a aula com NBS e indicador de operação', () => {
    expect(
      ibsCbsErrors({
        situacaoTributaria: '200',
        classificacaoTributaria: '200041',
        codigoNbs: '1.2205.12.00',
        codigoIndicadorOperacao: '020101',
      }),
    ).toEqual({});
  });

  it('exige CST e cClassTrib quando só um campo opcional foi preenchido', () => {
    const errors = ibsCbsErrors({ situacaoTributaria: '', classificacaoTributaria: '', codigoNbs: '1.2205.12.00' });
    expect(errors.situacaoTributaria).toBe('O CST deve ter 3 dígitos.');
    expect(errors.classificacaoTributaria).toBe('O cClassTrib deve ter 6 dígitos.');
  });

  it('recusa cClassTrib que não começa pelo CST', () => {
    const errors = ibsCbsErrors({ situacaoTributaria: '000', classificacaoTributaria: '200027' });
    expect(errors.classificacaoTributaria).toBe('O cClassTrib deve começar pelos 3 dígitos do CST.');
  });

  it('recusa NBS e indicador fora do formato', () => {
    const errors = ibsCbsErrors({
      situacaoTributaria: '200',
      classificacaoTributaria: '200041',
      codigoNbs: '122051200',
      codigoIndicadorOperacao: '0201',
    });
    expect(errors.codigoNbs).toBe('O NBS deve estar no formato 0.0000.00.00.');
    expect(errors.codigoIndicadorOperacao).toBe('O indicador de operação deve ter 6 dígitos.');
  });

  it('ignora espaços nas pontas, como o backend', () => {
    expect(hasIbsCbsErrors({ situacaoTributaria: ' 200 ', classificacaoTributaria: '200027 ' })).toBeFalse();
  });
});

describe('toServicePayload', () => {
  const base: FiscalServiceView = { id: 's1', codigoMunicipal: '3.03', descricao: 'Quadra', aliquotaIss: 2 };

  it('serviço sem códigos sai idêntico ao de antes, sem a chave ibsCbs', () => {
    expect(toServicePayload(base)).toEqual(base);
    expect('ibsCbs' in toServicePayload({ ...base, ibsCbs: null })).toBeFalse();
    expect('ibsCbs' in toServicePayload({ ...base, ibsCbs: { situacaoTributaria: '', classificacaoTributaria: '' } })).toBeFalse();
  });

  it('leva os códigos sem espaços e sem os opcionais vazios', () => {
    const payload = toServicePayload({
      ...base,
      ibsCbs: { situacaoTributaria: ' 200', classificacaoTributaria: '200027 ', codigoNbs: '', codigoIndicadorOperacao: ' ' },
    });
    expect(payload.ibsCbs).toEqual({ situacaoTributaria: '200', classificacaoTributaria: '200027' });
  });
});

describe('patchIbsCbs', () => {
  it('cria os códigos a partir do serviço sem classificação', () => {
    expect(patchIbsCbs(undefined, 'situacaoTributaria', '200')).toEqual({
      situacaoTributaria: '200',
      classificacaoTributaria: '',
    });
  });

  it('troca só o campo digitado', () => {
    const current = { situacaoTributaria: '200', classificacaoTributaria: '200027' };
    expect(patchIbsCbs(current, 'codigoNbs', '1.2205.12.00')).toEqual({ ...current, codigoNbs: '1.2205.12.00' });
  });

  it('apagar o último campo devolve null: o serviço volta a não ter classificação', () => {
    expect(patchIbsCbs({ situacaoTributaria: '2', classificacaoTributaria: '' }, 'situacaoTributaria', '')).toBeNull();
  });
});
