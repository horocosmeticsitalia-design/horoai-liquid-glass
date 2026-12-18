// Test della squadra (inviti) con il database di prova: nessun dato vero.
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp, deleteApp } from 'firebase-admin/app';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import {
  generateCode, handleAcceptInvite, handleCreateInvite, handleRemoveMember, inviteKey,
  MAX_ATTEMPTS_PER_DAY, MAX_OPEN_INVITES, normalizeCode,
} from '../lib/team/invites.js';
import { handleDeleteAccount } from '../lib/privacy/deletion.js';

let app;
let db;
let now = new Date('2026-12-18T10:00:00Z');
const verified = (uid) => ({ uid, token: { email_verified: true, auth_time: Math.floor(now.getTime() / 1000) - 10 } });
const alice = verified('alice');
const carla = verified('carla');
let nextCodes = [];

function deps() {
  return { db, now: () => now, newCode: () => nextCodes.shift() ?? generateCode() };
}

async function rejectsWith(promise, code, reason) {
  await assert.rejects(promise, (error) => error.code === code && (reason === undefined || error.details?.reason === reason));
}

async function exists(path) {
  return (await db.doc(path).get()).exists;
}

before(() => {
  app = initializeApp({ projectId: 'demo-horo' }, 'team');
  db = getFirestore(app);
});
after(async () => { await deleteApp(app); });
beforeEach(async () => {
  now = new Date('2026-12-18T10:00:00Z');
  nextCodes = [];
  for (const name of ['salons', 'users', 'invites', 'inviteAttempts', 'aiUsage']) await db.recursiveDelete(db.collection(name));
  await db.doc('salons/salonA').set({ name: 'Salone A', ownerUid: 'alice' });
  await db.doc('salons/salonA/members/alice').set({ role: 'owner', jobRole: 'titolare' });
  await db.doc('users/alice').set({ displayName: 'Alice', salonId: 'salonA' });
  await db.doc('salons/salonB').set({ name: 'Salone B', ownerUid: 'bob' });
  await db.doc('salons/salonB/members/bob').set({ role: 'owner', jobRole: 'titolare' });
  await db.doc('users/carla').set({ displayName: 'Carla' });
});

describe('Codici', () => {
  test('dieci caratteri senza simboli che si confondono', () => {
    for (let i = 0; i < 50; i += 1) assert.match(generateCode(), /^[ABCDEFGHJKMNPQRSTUVWXYZ2-9]{10}$/);
  });

  test('si accettano minuscole, spazi e trattini', () => {
    assert.equal(normalizeCode('k7mpq-r2xwz'), 'K7MPQR2XWZ');
    assert.equal(normalizeCode(' K7MPQ R2XWZ '), 'K7MPQR2XWZ');
  });

  test('un codice con simboli vietati non è valido', () => {
    assert.throws(() => normalizeCode('K7MPQ-R2XW0'), (e) => e.code === 'not-found');
    assert.throws(() => normalizeCode(42), (e) => e.code === 'invalid-argument');
  });
});

describe('Creare un invito', () => {
  test('il titolare riceve un codice; nel database c\'è solo la sua impronta', async () => {
    nextCodes = ['K7MPQR2XWZ'];
    const result = await handleCreateInvite(alice, { salonId: 'salonA', jobRole: 'colorista' }, deps());
    assert.equal(result.code, 'K7MPQR2XWZ');
    assert.equal(result.expiresAt, '2026-12-20T10:00:00.000Z');
    const invite = await db.doc(`invites/${inviteKey('K7MPQR2XWZ')}`).get();
    assert.equal(invite.get('salonId'), 'salonA');
    assert.equal(invite.get('jobRole'), 'colorista');
    assert.equal(await exists('invites/K7MPQR2XWZ'), false);
    assert.equal((await db.doc('salons/salonA/members/alice').get()).get('displayName'), 'Alice');
  });

  test('chi non è titolare non può invitare', async () => {
    await db.doc('salons/salonA/members/dario').set({ role: 'member', jobRole: 'colorista' });
    await rejectsWith(handleCreateInvite(verified('dario'), { salonId: 'salonA', jobRole: 'colorista' }, deps()), 'permission-denied');
    await rejectsWith(handleCreateInvite(verified('bob'), { salonId: 'salonA', jobRole: 'colorista' }, deps()), 'permission-denied');
  });

  test('senza accesso o con email non confermata: rifiutato', async () => {
    await rejectsWith(handleCreateInvite(undefined, { salonId: 'salonA', jobRole: 'colorista' }, deps()), 'unauthenticated');
    await rejectsWith(handleCreateInvite({ uid: 'alice', token: {} }, { salonId: 'salonA', jobRole: 'colorista' }, deps()), 'permission-denied');
  });

  test('non si può invitare un altro titolare né aggiungere campi', async () => {
    await rejectsWith(handleCreateInvite(alice, { salonId: 'salonA', jobRole: 'titolare' }, deps()), 'invalid-argument');
    await rejectsWith(handleCreateInvite(alice, { salonId: 'salonA', jobRole: 'colorista', role: 'owner' }, deps()), 'invalid-argument');
    await rejectsWith(handleCreateInvite(alice, { salonId: '../x', jobRole: 'colorista' }, deps()), 'invalid-argument');
  });

  test('al massimo cinque inviti aperti; quelli scaduti non contano', async () => {
    for (let i = 0; i < MAX_OPEN_INVITES; i += 1) await handleCreateInvite(alice, { salonId: 'salonA', jobRole: 'colorista' }, deps());
    await rejectsWith(handleCreateInvite(alice, { salonId: 'salonA', jobRole: 'colorista' }, deps()), 'resource-exhausted', 'too-many-invites');
    now = new Date('2026-12-21T10:00:00Z');
    await handleCreateInvite(alice, { salonId: 'salonA', jobRole: 'colorista' }, deps());
    assert.equal((await db.collection('invites').get()).size, 1);
  });
});

describe('Entrare con il codice', () => {
  beforeEach(async () => {
    nextCodes = ['K7MPQR2XWZ'];
    await handleCreateInvite(alice, { salonId: 'salonA', jobRole: 'colorista' }, deps());
  });

  test('chi ha il codice entra come collaboratore, non come titolare', async () => {
    assert.deepEqual(await handleAcceptInvite(carla, { code: 'k7mpq-r2xwz' }, deps()), { salonId: 'salonA' });
    const member = await db.doc('salons/salonA/members/carla').get();
    assert.equal(member.get('role'), 'member');
    assert.equal(member.get('jobRole'), 'colorista');
    assert.equal(member.get('displayName'), 'Carla');
    assert.equal((await db.doc('users/carla').get()).get('salonId'), 'salonA');
  });

  test('il codice si usa una volta sola', async () => {
    await handleAcceptInvite(carla, { code: 'K7MPQR2XWZ' }, deps());
    await db.doc('users/dario').set({ displayName: 'Dario' });
    await rejectsWith(handleAcceptInvite(verified('dario'), { code: 'K7MPQR2XWZ' }, deps()), 'not-found', 'invalid-code');
    assert.equal(await exists('salons/salonA/members/dario'), false);
  });

  test('un codice scaduto non vale', async () => {
    now = new Date('2026-12-20T10:00:01Z');
    await rejectsWith(handleAcceptInvite(carla, { code: 'K7MPQR2XWZ' }, deps()), 'not-found', 'invalid-code');
  });

  test('un codice sbagliato non vale e conta come tentativo', async () => {
    await rejectsWith(handleAcceptInvite(carla, { code: 'AAAAABBBBB' }, deps()), 'not-found', 'invalid-code');
    assert.equal((await db.doc('inviteAttempts/carla').get()).get('count'), 1);
  });

  test('dopo dieci tentativi in un giorno ci si ferma, anche con il codice giusto', async () => {
    for (let i = 0; i < MAX_ATTEMPTS_PER_DAY; i += 1) {
      await rejectsWith(handleAcceptInvite(carla, { code: 'AAAAABBBBB' }, deps()), 'not-found');
    }
    await rejectsWith(handleAcceptInvite(carla, { code: 'K7MPQR2XWZ' }, deps()), 'resource-exhausted', 'too-many-attempts');
    assert.equal(await exists('salons/salonA/members/carla'), false);
  });

  test('chi fa già parte di un salone non può entrare in un altro', async () => {
    await rejectsWith(handleAcceptInvite(verified('bob'), { code: 'K7MPQR2XWZ' }, deps()), 'failed-precondition', 'already-member');
    await db.doc('users/bob').set({ displayName: 'Bob', salonId: 'salonB' });
    await rejectsWith(handleAcceptInvite(verified('bob'), { code: 'K7MPQR2XWZ' }, deps()), 'failed-precondition', 'already-member');
    assert.equal(await exists('salons/salonA/members/bob'), false);
  });

  test('senza email confermata o con campi in più: rifiutato', async () => {
    await rejectsWith(handleAcceptInvite({ uid: 'carla', token: {} }, { code: 'K7MPQR2XWZ' }, deps()), 'permission-denied');
    await rejectsWith(handleAcceptInvite(carla, { code: 'K7MPQR2XWZ', role: 'owner' }, deps()), 'invalid-argument');
  });

  test('un salone in chiusura non accetta nessuno', async () => {
    await db.doc('salons/salonA').update({ closing: true });
    await rejectsWith(handleAcceptInvite(carla, { code: 'K7MPQR2XWZ' }, deps()), 'not-found', 'invalid-code');
  });
});

describe('Togliere una persona', () => {
  beforeEach(async () => {
    nextCodes = ['K7MPQR2XWZ'];
    await handleCreateInvite(alice, { salonId: 'salonA', jobRole: 'colorista' }, deps());
    await handleAcceptInvite(carla, { code: 'K7MPQR2XWZ' }, deps());
  });

  test('il titolare toglie una persona; i dati del salone restano', async () => {
    await db.doc('salons/salonA/clients/c1').set({ firstName: 'Giulia' });
    assert.deepEqual(await handleRemoveMember(alice, { salonId: 'salonA', memberUid: 'carla' }, deps()), { removed: true });
    assert.equal(await exists('salons/salonA/members/carla'), false);
    assert.equal((await db.doc('users/carla').get()).get('salonId'), undefined);
    assert.equal(await exists('salons/salonA/clients/c1'), true);
  });

  test('un collaboratore non può togliere nessuno', async () => {
    await rejectsWith(handleRemoveMember(carla, { salonId: 'salonA', memberUid: 'alice' }, deps()), 'permission-denied');
  });

  test('il titolare non può togliere sé stesso', async () => {
    await rejectsWith(handleRemoveMember(alice, { salonId: 'salonA', memberUid: 'alice' }, deps()), 'failed-precondition', 'owner');
  });

  test('con la squadra, il titolare non può cancellare l\'account; senza, sì', async () => {
    const deletion = { db, now: () => now, deleteFiles: async () => {}, deleteUser: async () => {} };
    await rejectsWith(handleDeleteAccount(alice, {}, deletion), 'failed-precondition', 'salon-has-members');
    assert.equal(await exists('salons/salonA'), true);
    await handleRemoveMember(alice, { salonId: 'salonA', memberUid: 'carla' }, deps());
    await handleDeleteAccount(alice, {}, deletion);
    assert.equal(await exists('salons/salonA'), false);
  });

  test('chi è nella squadra può cancellare il proprio account: il salone resta', async () => {
    const deletion = { db, now: () => now, deleteFiles: async () => {}, deleteUser: async () => {} };
    await handleDeleteAccount(carla, {}, deletion);
    assert.equal(await exists('salons/salonA/members/carla'), false);
    assert.equal(await exists('salons/salonA'), true);
  });
});
