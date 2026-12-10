import { Injectable } from '@angular/core';
import { httpsCallable } from 'firebase/functions';
import { backofficeFunctions } from '../../data/firebase';
import type { BirthdayGiftConfig, BirthdayOverview } from './birthday-gifts';

/** Callables de `functions/src/birthday-gifts.ts`. */
@Injectable({ providedIn: 'root' })
export class BirthdayGiftsRepository {
  async overview(): Promise<BirthdayOverview> {
    const r = await httpsCallable<void, BirthdayOverview>(backofficeFunctions(), 'getBirthdayGiftsOverview')();
    return r.data;
  }

  async save(config: BirthdayGiftConfig, expectedVersion: number): Promise<number> {
    const r = await httpsCallable<{ config: BirthdayGiftConfig; expectedVersion: number }, { version: number }>(
      backofficeFunctions(),
      'saveBirthdayGiftConfig',
    )({ config, expectedVersion });
    return r.data.version;
  }

  async release(grantId: string): Promise<void> {
    await httpsCallable<{ grantId: string }, unknown>(backofficeFunctions(), 'releaseBirthdayGift')({ grantId });
  }

  /** Manda a mensagem da regra em edição só para quem está logado. */
  async sendTest(config: BirthdayGiftConfig): Promise<number> {
    const r = await httpsCallable<{ config: BirthdayGiftConfig }, { sent: number }>(
      backofficeFunctions(),
      'sendBirthdayGiftTest',
    )({ config });
    return r.data.sent;
  }

  async notifyMissingBirthDate(): Promise<{ notified: number; skipped: number }> {
    const r = await httpsCallable<void, { notified: number; skipped: number }>(
      backofficeFunctions(),
      'notifyMissingBirthDate',
    )();
    return r.data;
  }
}
