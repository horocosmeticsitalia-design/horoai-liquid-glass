// Test del percorso completo con il database finto (emulatore) e un'AI finta: nessuna chiamata vera.
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp, deleteApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { handleAsk } from '../lib/assistant/handler.js';
import { consumeDailyRequest, italianDay } from '../lib/assistant/usage.js';
import { ModelUnavailableError } from '../lib/assistant/model.js';

let app;
let db;
const now = new Date('2026-12-17T10:00:00Z');
const alice = { uid: 'alice', token: { email_verified: true } };
const request = { salonId: 'salonA', message: 'Formula per coprire i bianchi su base 6' };

function deps(reply = async () => ({ kind: 'reply', text: 'Bozza: 6.0 con 20 vol.', inputTokens: 10, outputTokens: 5, model: 'm', stopReason: 'end_turn' }), seen = []) {
  return {
    db,
    now: () => now,
    ask: () => async (input) => { seen.push(input); return reply(input); },
  };
}

async function rejectsWith(promise, code) {
  await assert.rejects(promise, (error) => error.code === code);
}

before(() => {
  app = initializeApp({ projectId: 'demo-horo' }, 'test');
  db = getFirestore(app);
});
after(async () => { await deleteApp(app); });
beforeEach(async () => {
  await db.recursiveDelete(db.collection('salons'));
  await db.recursiveDelete(db.collection('aiUsage'));
  await db.doc('salons/salonA').set({ name: 'Salone A' });
  await db.doc('salons/salonA/members/alice').set({ role: 'owner' });
});

describe('Chi può chiedere', () => {
  test('chi non ha fatto l\'accesso viene rifiutato', async () => {
    await rejectsWith(handleAsk(undefined, request, deps()), 'unauthenticated');
  });

  test('chi non ha confermato l\'email viene rifiutato', async () => {
    await rejectsWith(handleAsk({ uid: 'alice', token: { email_verified: false } }, request, deps()), 'permission-denied');
  });

  test('chi non è membro del salone viene rifiutato e non consuma domande', async () => {
    const seen = [];
    await rejectsWith(handleAsk({ uid: 'mallory', token: { email_verified: true } }, request, deps(undefined, seen)), 'permission-denied');
    assert.equal(seen.length, 0);
    assert.equal((await db.doc('aiUsage/mallory').get()).exists, false);
  });

  test('una richiesta non valida non arriva all\'AI', async () => {
    const seen = [];
    await rejectsWith(handleAsk(alice, { ...request, message: 'tel 3331234567' }, deps(undefined, seen)), 'invalid-argument');
    assert.equal(seen.length, 0);
  });
});

describe('Risposta', () => {
  test('un membro riceve la risposta e quante domande restano', async () => {
    const seen = [];
    const result = await handleAsk(alice, { ...request, context: { tone: '6.3', healthEnds: 40 } }, deps(undefined, seen));
    assert.deepEqual(result, { reply: 'Bozza: 6.0 con 20 vol.', remainingToday: 29 });
    assert.equal(seen.length, 1);
    assert.match(seen[0].system, /tono di base attuale 6\.3; salute del capello: punte 40%/);
    assert.deepEqual(seen[0].turns, [{ role: 'user', text: request.message }]);
  });

  test('un rifiuto del modello diventa un errore chiaro', async () => {
    await rejectsWith(handleAsk(alice, request, deps(async () => ({ kind: 'refusal' }))), 'failed-precondition');
  });

  test('se il fornitore non risponde, l\'app riceve "non disponibile"', async () => {
    await rejectsWith(handleAsk(alice, request, deps(async () => { throw new ModelUnavailableError('busy'); })), 'unavailable');
  });
});

describe('Limite giornaliero', () => {
  test('dopo 30 domande il server dice basta', async () => {
    await db.doc('aiUsage/alice').set({ day: italianDay(now), count: 30 });
    const seen = [];
    await rejectsWith(handleAsk(alice, request, deps(undefined, seen)), 'resource-exhausted');
    assert.equal(seen.length, 0);
  });

  test('il giorno dopo il contatore riparte', async () => {
    await db.doc('aiUsage/alice').set({ day: '2026-12-16', count: 30 });
    assert.equal(await consumeDailyRequest(db, 'alice', now), 29);
  });

  test('il giorno è quello italiano', () => {
    assert.equal(italianDay(new Date('2026-12-16T23:30:00Z')), '2026-12-17');
  });

  test('richieste contemporanee non superano il limite', async () => {
    const results = await Promise.allSettled(Array.from({ length: 5 }, () => consumeDailyRequest(db, 'alice', now, 3)));
    assert.equal(results.filter((r) => r.status === 'fulfilled').length, 3);
  });
});
