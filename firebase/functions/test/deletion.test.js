// Test della cancellazione (diritto all'oblio) con il database di prova: nessuna cancellazione vera.
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp, deleteApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { handleDeleteAccount, handleDeleteClient, RECENT_LOGIN_SECONDS } from '../lib/privacy/deletion.js';

let app;
let db;
const now = new Date('2026-12-18T10:00:00Z');
const nowSeconds = Math.floor(now.getTime() / 1000);
const owner = { uid: 'alice', token: { email_verified: true, auth_time: nowSeconds - 30 } };

function deps(log = { files: [], users: [] }) {
  return {
    db,
    now: () => now,
    deleteFiles: async (prefix) => { log.files.push(prefix); },
    deleteUser: async (uid) => { log.users.push(uid); },
  };
}

async function rejectsWith(promise, code, reason) {
  await assert.rejects(promise, (error) => error.code === code && (reason === undefined || error.details?.reason === reason));
}

async function exists(path) {
  return (await db.doc(path).get()).exists;
}

before(() => {
  app = initializeApp({ projectId: 'demo-horo' }, 'deletion');
  db = getFirestore(app);
});
after(async () => { await deleteApp(app); });
beforeEach(async () => {
  for (const name of ['salons', 'users', 'aiUsage']) await db.recursiveDelete(db.collection(name));
  await db.doc('salons/salonA').set({ name: 'Salone A', ownerUid: 'alice' });
  await db.doc('salons/salonA/members/alice').set({ role: 'owner' });
  await db.doc('salons/salonA/clients/c1').set({ firstName: 'Giulia' });
  await db.doc('salons/salonA/clients/c1/services/s1').set({ salonId: 'salonA' });
  await db.doc('salons/salonA/clients/c2').set({ firstName: 'Elena' });
  await db.doc('salons/salonA/timers/t1').set({ clientId: 'c1' });
  await db.doc('salons/salonA/timers/t2').set({ clientId: 'c2' });
  await db.doc('salons/salonB').set({ name: 'Salone B', ownerUid: 'bob' });
  await db.doc('salons/salonB/members/bob').set({ role: 'owner' });
  await db.doc('salons/salonB/clients/c9').set({ firstName: 'Marta' });
  await db.doc('users/alice').set({ displayName: 'Alice', salonId: 'salonA' });
  await db.doc('aiUsage/alice').set({ day: '2026-12-18', count: 3 });
});

describe('Eliminare una cliente', () => {
  test('il titolare elimina scheda, storico, timer e foto della cliente', async () => {
    const log = { files: [], users: [] };
    assert.deepEqual(await handleDeleteClient(owner, { salonId: 'salonA', clientId: 'c1' }, deps(log)), { deleted: true });
    assert.equal(await exists('salons/salonA/clients/c1'), false);
    assert.equal(await exists('salons/salonA/clients/c1/services/s1'), false);
    assert.equal(await exists('salons/salonA/timers/t1'), false);
    assert.deepEqual(log.files, ['salons/salonA/clients/c1/']);
  });

  test('le altre clienti e i loro timer restano', async () => {
    await handleDeleteClient(owner, { salonId: 'salonA', clientId: 'c1' }, deps());
    assert.equal(await exists('salons/salonA/clients/c2'), true);
    assert.equal(await exists('salons/salonA/timers/t2'), true);
  });

  test('un collaboratore non titolare non può eliminare', async () => {
    await db.doc('salons/salonA/members/carla').set({ role: 'member' });
    await rejectsWith(handleDeleteClient({ uid: 'carla', token: { email_verified: true } }, { salonId: 'salonA', clientId: 'c1' }, deps()), 'permission-denied');
    assert.equal(await exists('salons/salonA/clients/c1'), true);
  });

  test('nessuno elimina le clienti di un altro salone', async () => {
    await rejectsWith(handleDeleteClient(owner, { salonId: 'salonB', clientId: 'c9' }, deps()), 'permission-denied');
    assert.equal(await exists('salons/salonB/clients/c9'), true);
  });

  test('senza accesso o con email non confermata si viene rifiutati', async () => {
    await rejectsWith(handleDeleteClient(undefined, { salonId: 'salonA', clientId: 'c1' }, deps()), 'unauthenticated');
    await rejectsWith(handleDeleteClient({ uid: 'alice', token: { email_verified: false } }, { salonId: 'salonA', clientId: 'c1' }, deps()), 'permission-denied');
  });

  test('richieste manomesse vengono rifiutate', async () => {
    for (const data of [null, 'c1', { salonId: 'salonA' }, { salonId: '../x', clientId: 'c1' }, { salonId: 'salonA', clientId: 'c1', extra: 1 }]) {
      await rejectsWith(handleDeleteClient(owner, data, deps()), 'invalid-argument');
    }
  });

  test('una cliente già eliminata non dà errore', async () => {
    assert.deepEqual(await handleDeleteClient(owner, { salonId: 'salonA', clientId: 'nessuna' }, deps()), { deleted: false });
  });
});

describe('Eliminare l\'account', () => {
  test('il titolare unico elimina account, salone con tutti i dati, profilo e contatore AI', async () => {
    const log = { files: [], users: [] };
    assert.deepEqual(await handleDeleteAccount(owner, {}, deps(log)), { deleted: true });
    for (const path of ['salons/salonA', 'salons/salonA/members/alice', 'salons/salonA/clients/c1', 'salons/salonA/clients/c1/services/s1', 'salons/salonA/timers/t2', 'users/alice', 'aiUsage/alice']) {
      assert.equal(await exists(path), false, path);
    }
    assert.deepEqual(log.users, ['alice']);
    assert.deepEqual(log.files, ['salons/salonA/']);
  });

  test('i saloni degli altri restano intatti', async () => {
    await handleDeleteAccount(owner, {}, deps());
    assert.equal(await exists('salons/salonB/clients/c9'), true);
  });

  test('senza un accesso recente non si cancella nulla', async () => {
    const old = { uid: 'alice', token: { email_verified: true, auth_time: nowSeconds - RECENT_LOGIN_SECONDS - 1 } };
    await rejectsWith(handleDeleteAccount(old, {}, deps()), 'failed-precondition', 'recent-login');
    await rejectsWith(handleDeleteAccount({ uid: 'alice', token: {} }, {}, deps()), 'failed-precondition', 'recent-login');
    assert.equal(await exists('salons/salonA/clients/c1'), true);
  });

  test('un salone con altre persone non si chiude da qui e nulla viene cancellato', async () => {
    await db.doc('salons/salonA/members/carla').set({ role: 'member' });
    const log = { files: [], users: [] };
    await rejectsWith(handleDeleteAccount(owner, {}, deps(log)), 'failed-precondition', 'salon-has-members');
    assert.equal(await exists('salons/salonA/clients/c1'), true);
    assert.equal(await exists('users/alice'), true);
    assert.deepEqual(log.users, []);
  });

  test('un collaboratore esce dal salone, i dati restano al titolare', async () => {
    await db.doc('salons/salonA/members/carla').set({ role: 'member' });
    await db.doc('users/carla').set({ displayName: 'Carla', salonId: 'salonA' });
    const carla = { uid: 'carla', token: { email_verified: true, auth_time: nowSeconds } };
    await handleDeleteAccount(carla, {}, deps());
    assert.equal(await exists('salons/salonA/members/carla'), false);
    assert.equal(await exists('users/carla'), false);
    assert.equal(await exists('salons/salonA/clients/c1'), true);
  });

  test('anche chi non ha confermato l\'email può eliminare l\'account', async () => {
    const fresh = { uid: 'nuovo', token: { email_verified: false, auth_time: nowSeconds } };
    const log = { files: [], users: [] };
    await handleDeleteAccount(fresh, {}, deps(log));
    assert.deepEqual(log.users, ['nuovo']);
  });

  test('senza accesso o con dati in più si viene rifiutati', async () => {
    await rejectsWith(handleDeleteAccount(undefined, {}, deps()), 'unauthenticated');
    await rejectsWith(handleDeleteAccount(owner, { uid: 'bob' }, deps()), 'invalid-argument');
  });
});
