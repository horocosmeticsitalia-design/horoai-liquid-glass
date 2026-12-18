import { readFileSync } from 'node:fs';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  doc, setDoc, serverTimestamp, Timestamp, writeBatch,
} from 'firebase/firestore';

export const PROJECT_ID = 'demo-horo';

export async function createEnv() {
  return initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
    storage: {
      rules: readFileSync(new URL('../storage.rules', import.meta.url), 'utf8'),
      host: '127.0.0.1',
      port: 9199,
    },
  });
}

// Utente con email verificata (come dopo l'accesso con Apple o con il link email)
export function verified(env, uid) {
  return env.authenticatedContext(uid, { email_verified: true });
}

export const now = () => serverTimestamp();

export function validClient(uid, extra = {}) {
  return {
    firstName: 'Giulia',
    lastName: 'Rinaldi',
    tone: '6.3',
    health: { roots: 88, lengths: 74, ends: 55 },
    consents: { data: true, photos: true, updatedAt: serverTimestamp() },
    createdBy: uid,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...extra,
  };
}

export function validFormula() {
  return { colors: [{ tone: '6.3', grams: 40 }], oxidantVol: 20, oxidantGrams: 60, minutes: 30 };
}

// Prepara, senza passare dalle regole, un salone con titolare e colorista.
export async function seedSalon(env, { salonId = 'salonA', owner = 'alice', staff = 'carla', client = 'c1', photos = true } = {}) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, `salons/${salonId}`), { name: 'Salone A', ownerUid: owner, workMode: 'team', createdAt: Timestamp.now() });
    await setDoc(doc(db, `salons/${salonId}/members/${owner}`), { role: 'owner', jobRole: 'titolare', joinedAt: Timestamp.now() });
    if (staff) await setDoc(doc(db, `salons/${salonId}/members/${staff}`), { role: 'member', jobRole: 'colorista', displayName: 'Carla', joinedAt: Timestamp.now() });
    if (client) {
      await setDoc(doc(db, `salons/${salonId}/clients/${client}`), {
        firstName: 'Giulia', lastName: 'Rinaldi', tone: '6.3',
        health: { roots: 88, lengths: 74, ends: 55 },
        consents: { data: true, photos, updatedAt: Timestamp.now() },
        createdBy: owner, createdAt: Timestamp.now(), updatedAt: Timestamp.now(),
      });
    }
  });
}

// Crea un salone come fa l'app: salone, appartenenza da titolare e profilo, tutti insieme.
// profileOverrides = null per non scrivere il profilo.
// Un valore undefined toglie il campo.
export function createSalonBatch(db, salonId, uid, salonOverrides = {}, memberOverrides = {}, profileOverrides = null) {
  const clean = (obj) => Object.fromEntries(Object.entries(obj).filter(([, v]) => v !== undefined));
  const batch = writeBatch(db);
  batch.set(doc(db, `salons/${salonId}`), clean({ name: 'Salone', ownerUid: uid, workMode: 'solo', createdAt: serverTimestamp(), ...salonOverrides }));
  batch.set(doc(db, `salons/${salonId}/members/${uid}`), clean({ role: 'owner', jobRole: 'titolare', joinedAt: serverTimestamp(), ...memberOverrides }));
  if (profileOverrides) {
    batch.set(doc(db, `users/${uid}`), clean({ displayName: 'Utente', salonId, updatedAt: serverTimestamp(), ...profileOverrides }));
  }
  return batch.commit();
}
