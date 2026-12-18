// Squadra del salone: inviti con codice, ingresso e uscita dei collaboratori.
// Le appartenenze le scrive solo il server: le regole del database vietano all'app di farlo.
import { createHash, randomInt } from 'node:crypto';
import { FieldValue, Timestamp, type Firestore } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { logger } from 'firebase-functions/v2';
import type { CallerAuth } from '../privacy/deletion.js';

export interface TeamDeps {
  db: Firestore;
  now: () => Date;
  /** Un codice nuovo e casuale (nei test si sceglie a mano). */
  newCode?: () => string;
}

const ID = /^[A-Za-z0-9_-]{1,64}$/;
/** Niente lettere e cifre che si confondono (0/O, 1/I/L). 31 simboli: circa 49 bit per codice. */
const ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
export const CODE_LENGTH = 10;
const CODE = new RegExp(`^[${ALPHABET}]{${CODE_LENGTH}}$`);
/** Un invito vale 48 ore e si usa una volta sola. */
export const INVITE_HOURS = 48;
/** Inviti ancora validi per salone. */
export const MAX_OPEN_INVITES = 5;
/** Persone in un salone, titolare compreso. */
export const MAX_MEMBERS = 20;
/** Codici provati al giorno per persona: indovinare un codice di 50 bit è impossibile. */
export const MAX_ATTEMPTS_PER_DAY = 10;
const JOB_ROLES = ['colorista', 'collaboratore'] as const;
type InviteJobRole = (typeof JOB_ROLES)[number];

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
    && Object.getPrototypeOf(value) === Object.prototype;
}

function invalid(): never {
  throw new HttpsError('invalid-argument', 'Richiesta non valida.', { reason: 'invalid' });
}

function onlyKeys(data: Record<string, unknown>, keys: string[]): void {
  for (const key of Object.keys(data)) {
    if (!keys.includes(key)) invalid();
  }
}

function requireVerified(auth: CallerAuth | undefined): CallerAuth {
  if (auth === undefined) throw new HttpsError('unauthenticated', 'Accesso richiesto.');
  if (auth.token.email_verified !== true) throw new HttpsError('permission-denied', 'Email non confermata.');
  return auth;
}

/** Il documento dell'invito ha come nome l'impronta del codice: chi legge il database non trova codici usabili. */
export function inviteKey(code: string): string {
  return createHash('sha256').update(code).digest('hex');
}

export function generateCode(): string {
  let code = '';
  for (let i = 0; i < CODE_LENGTH; i += 1) code += ALPHABET[randomInt(ALPHABET.length)];
  return code;
}

/** Maiuscole, senza spazi e trattini: "k7mpq-r2xwz" diventa "K7MPQR2XWZ". */
export function normalizeCode(value: unknown): string {
  if (typeof value !== 'string' || value.length > 40) invalid();
  const code = value.toUpperCase().replace(/[\s-]/g, '');
  if (!CODE.test(code)) throw new HttpsError('not-found', 'Codice non valido o scaduto.', { reason: 'invalid-code' });
  return code;
}

async function requireOwner(db: Firestore, salonId: string, uid: string): Promise<void> {
  const member = await db.doc(`salons/${salonId}/members/${uid}`).get();
  if (!member.exists || member.get('role') !== 'owner') {
    throw new HttpsError('permission-denied', 'Solo il titolare gestisce la squadra.');
  }
}

/** Il giorno italiano, per il limite di tentativi. */
function italianDay(date: Date): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Rome', year: 'numeric', month: '2-digit', day: '2-digit' }).format(date);
}

/** Il titolare crea un codice per far entrare una persona nel salone. */
export async function handleCreateInvite(
  authInput: CallerAuth | undefined,
  data: unknown,
  deps: TeamDeps,
): Promise<{ code: string; expiresAt: string }> {
  const auth = requireVerified(authInput);
  if (!isPlainObject(data)) invalid();
  onlyKeys(data, ['salonId', 'jobRole']);
  const { salonId, jobRole } = data;
  if (typeof salonId !== 'string' || !ID.test(salonId)) invalid();
  if (typeof jobRole !== 'string' || !JOB_ROLES.includes(jobRole as InviteJobRole)) invalid();

  await requireOwner(deps.db, salonId, auth.uid);

  const now = deps.now();
  const salonRef = deps.db.doc(`salons/${salonId}`);
  const salon = await salonRef.get();
  if (!salon.exists || salon.get('closing') === true) {
    throw new HttpsError('failed-precondition', 'Il salone non è disponibile.', { reason: 'salon-closed' });
  }

  const members = await salonRef.collection('members').count().get();
  if (members.data().count >= MAX_MEMBERS) {
    throw new HttpsError('resource-exhausted', 'Il salone è al completo.', { reason: 'team-full' });
  }

  // Gli inviti scaduti si tolgono; quelli ancora validi hanno un limite.
  const invites = await deps.db.collection('invites').where('salonId', '==', salonId).get();
  const batch = deps.db.batch();
  let open = 0;
  for (const invite of invites.docs) {
    const expiresAt = invite.get('expiresAt');
    if (expiresAt instanceof Timestamp && expiresAt.toMillis() > now.getTime()) open += 1;
    else batch.delete(invite.ref);
  }
  if (open >= MAX_OPEN_INVITES) {
    throw new HttpsError('resource-exhausted', 'Troppi inviti aperti.', { reason: 'too-many-invites' });
  }

  const code = (deps.newCode ?? generateCode)();
  const expiresAt = new Date(now.getTime() + INVITE_HOURS * 3600 * 1000);
  batch.create(deps.db.doc(`invites/${inviteKey(code)}`), {
    salonId,
    jobRole,
    createdBy: auth.uid,
    createdAt: Timestamp.fromDate(now),
    expiresAt: Timestamp.fromDate(expiresAt),
  });

  // Il nome del titolare nella squadra, per chi entra (il profilo utente è privato).
  const ownerProfile = await deps.db.doc(`users/${auth.uid}`).get();
  const ownerName = ownerProfile.get('displayName');
  if (typeof ownerName === 'string' && ownerName.length >= 1 && ownerName.length <= 60) {
    batch.update(salonRef.collection('members').doc(auth.uid), { displayName: ownerName });
  }

  await batch.commit();
  logger.info('Squadra: invito creato');
  return { code, expiresAt: expiresAt.toISOString() };
}

/** Una persona senza salone entra con il codice ricevuto dal titolare. */
export async function handleAcceptInvite(
  authInput: CallerAuth | undefined,
  data: unknown,
  deps: TeamDeps,
): Promise<{ salonId: string }> {
  const auth = requireVerified(authInput);
  if (!isPlainObject(data)) invalid();
  onlyKeys(data, ['code']);
  const code = normalizeCode(data.code);
  const now = deps.now();
  const uid = auth.uid;

  // Ogni codice provato conta, giusto o sbagliato.
  const day = italianDay(now);
  const attemptsRef = deps.db.doc(`inviteAttempts/${uid}`);
  await deps.db.runTransaction(async (tx) => {
    const attempts = await tx.get(attemptsRef);
    const count = attempts.get('day') === day ? Number(attempts.get('count') ?? 0) : 0;
    if (count >= MAX_ATTEMPTS_PER_DAY) {
      throw new HttpsError('resource-exhausted', 'Troppi tentativi.', { reason: 'too-many-attempts' });
    }
    tx.set(attemptsRef, { day, count: count + 1 });
  });

  const profileRef = deps.db.doc(`users/${uid}`);
  const inviteRef = deps.db.doc(`invites/${inviteKey(code)}`);

  const salonId = await deps.db.runTransaction(async (tx) => {
    const profile = await tx.get(profileRef);
    const currentSalon = profile.get('salonId');
    if (typeof currentSalon === 'string' && ID.test(currentSalon)) {
      const membership = await tx.get(deps.db.doc(`salons/${currentSalon}/members/${uid}`));
      if (membership.exists) {
        throw new HttpsError('failed-precondition', 'Fai già parte di un salone.', { reason: 'already-member' });
      }
    }

    // Anche chi è titolare di un salone (con o senza profilo) resta nel suo.
    const owned = await tx.get(deps.db.collection('salons').where('ownerUid', '==', uid).limit(1));
    if (!owned.empty) {
      throw new HttpsError('failed-precondition', 'Fai già parte di un salone.', { reason: 'already-member' });
    }

    const invite = await tx.get(inviteRef);
    const expiresAt = invite.get('expiresAt');
    const target = invite.get('salonId');
    const jobRole = invite.get('jobRole');
    if (!invite.exists || !(expiresAt instanceof Timestamp) || expiresAt.toMillis() <= now.getTime()
      || typeof target !== 'string' || !ID.test(target) || !JOB_ROLES.includes(jobRole)) {
      throw new HttpsError('not-found', 'Codice non valido o scaduto.', { reason: 'invalid-code' });
    }

    const salonRef = deps.db.doc(`salons/${target}`);
    const salon = await tx.get(salonRef);
    // Un salone in chiusura non accetta nessuno: la stessa lettura la fa la cancellazione dell'account.
    if (!salon.exists || salon.get('closing') === true) {
      throw new HttpsError('not-found', 'Codice non valido o scaduto.', { reason: 'invalid-code' });
    }
    const members = await tx.get(salonRef.collection('members'));
    if (members.size >= MAX_MEMBERS) {
      throw new HttpsError('resource-exhausted', 'Il salone è al completo.', { reason: 'team-full' });
    }

    const name = profile.get('displayName');
    const displayName = typeof name === 'string' && name.length >= 1 && name.length <= 60 ? name : 'Collaboratore';

    tx.create(salonRef.collection('members').doc(uid), {
      role: 'member',
      jobRole,
      displayName,
      joinedAt: FieldValue.serverTimestamp(),
    });
    tx.set(profileRef, { displayName, salonId: target, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    tx.delete(inviteRef);
    return target;
  });

  logger.info('Squadra: nuova persona nel salone');
  return { salonId };
}

/** Il titolare toglie una persona dalla squadra. I dati del salone restano al salone. */
export async function handleRemoveMember(
  authInput: CallerAuth | undefined,
  data: unknown,
  deps: TeamDeps,
): Promise<{ removed: boolean }> {
  const auth = requireVerified(authInput);
  if (!isPlainObject(data)) invalid();
  onlyKeys(data, ['salonId', 'memberUid']);
  const { salonId, memberUid } = data;
  if (typeof salonId !== 'string' || !ID.test(salonId)) invalid();
  if (typeof memberUid !== 'string' || !ID.test(memberUid)) invalid();

  await requireOwner(deps.db, salonId, auth.uid);
  if (memberUid === auth.uid) {
    throw new HttpsError('failed-precondition', 'Il titolare non può togliersi.', { reason: 'owner' });
  }

  const memberRef = deps.db.doc(`salons/${salonId}/members/${memberUid}`);
  const profileRef = deps.db.doc(`users/${memberUid}`);
  const removed = await deps.db.runTransaction(async (tx) => {
    const member = await tx.get(memberRef);
    if (!member.exists) return false;
    if (member.get('role') === 'owner') {
      throw new HttpsError('failed-precondition', 'Il titolare non può essere tolto.', { reason: 'owner' });
    }
    const profile = await tx.get(profileRef);
    tx.delete(memberRef);
    if (profile.exists && profile.get('salonId') === salonId) {
      tx.update(profileRef, { salonId: FieldValue.delete(), updatedAt: FieldValue.serverTimestamp() });
    }
    return true;
  });

  if (removed) logger.info('Squadra: persona tolta dal salone');
  return { removed };
}
