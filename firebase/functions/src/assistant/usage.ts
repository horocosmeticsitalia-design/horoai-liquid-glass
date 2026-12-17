// Limite di domande al giorno per persona. Il contatore lo scrive solo il server:
// le regole Firestore vietano all'app di leggerlo o modificarlo.
import type { Firestore } from 'firebase-admin/firestore';
import { FieldValue } from 'firebase-admin/firestore';
import { LIMITS } from './schema.js';

export class DailyLimitError extends Error {
  constructor() {
    super('Limite giornaliero raggiunto');
    this.name = 'DailyLimitError';
  }
}

/** Giorno di calendario in Italia, per esempio "2026-12-17". */
export function italianDay(now: Date): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Europe/Rome', year: 'numeric', month: '2-digit', day: '2-digit',
  }).format(now);
}

/** Conta una domanda e restituisce quante ne restano oggi. */
export async function consumeDailyRequest(db: Firestore, uid: string, now: Date, limit: number = LIMITS.dailyRequests): Promise<number> {
  const ref = db.collection('aiUsage').doc(uid);
  const day = italianDay(now);
  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    const stored = snapshot.data();
    const used = stored !== undefined && stored.day === day && typeof stored.count === 'number' ? stored.count : 0;
    if (used >= limit) throw new DailyLimitError();
    transaction.set(ref, { day, count: used + 1, updatedAt: FieldValue.serverTimestamp() });
    return limit - used - 1;
  });
}
