import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { disableNetwork, enableNetwork } from 'firebase/firestore';
import { organizerFirestore } from '../data/firestore';
import { EscadaImportarApi } from './escada-importar.api';

/** SDK de verdade com a rede desligada: nenhuma consulta sai daqui. Sem internet o `getDocs` comum
 *  resolve vazio, do cache, e a tela diria que o atleta não tem conta. */
describe('EscadaImportarApi', () => {
  beforeEach(() => disableNetwork(organizerFirestore()));
  afterEach(() => enableNetwork(organizerFirestore()));

  it('sem internet a busca falha em vez de voltar vazia', async () => {
    TestBed.configureTestingModule({ providers: [provideZonelessChangeDetection()] });
    const api = TestBed.inject(EscadaImportarApi);

    await expectAsync(api.search('Beatriz', [])).toBeRejected();
  });
});
