// Diritto all'oblio (GDPR): cancellazione completa di una cliente o di un account.
// L'app le chiede qui perché solo il server può cancellare tutto insieme (scheda, storico, timer, foto, account).
import type { Firestore } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { logger } from 'firebase-functions/v2';

export interface CallerAuth {
  uid: string;
  token: { email_verified?: boolean; auth_time?: number };
}

export interface DeletionDeps {
  db: Firestore;
  /** Cancella tutti i file (foto) che iniziano con questo percorso. */
  deleteFiles: (prefix: string) => Promise<void>;
  /** Cancella l'utente da Firebase Authentication. */
  deleteUser: (uid: string) => Promise<void>;
  now: () => Date;
}

const ID = /^[A-Za-z0-9_-]{1,64}$/;
/** Per cancellare l'account serve un accesso fatto da poco: 5 minuti. */
export const RECENT_LOGIN_SECONDS = 5 * 60;

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
    && Object.getPrototypeOf(value) === Object.prototype;
}

function invalid(): never {
  throw new HttpsError('invalid-argument', 'Richiesta non valida.', { reason: 'invalid' });
}

export function parseClientRequest(data: unknown): { salonId: string; clientId: string } {
  if (!isPlainObject(data)) invalid();
  for (const key of Object.keys(data)) {
    if (key !== 'salonId' && key !== 'clientId') invalid();
  }
  const { salonId, clientId } = data;
  if (typeof salonId !== 'string' || !ID.test(salonId)) invalid();
  if (typeof clientId !== 'string' || !ID.test(clientId)) invalid();
  return { salonId, clientId };
}

function requireVerified(auth: CallerAuth | undefined): CallerAuth {
  if (auth === undefined) throw new HttpsError('unauthenticated', 'Accesso richiesto.');
  if (auth.token.email_verified !== true) throw new HttpsError('permission-denied', 'Email non confermata.');
  return auth;
}

/** Elimina scheda, storico, timer e foto di una cliente. Solo il titolare del salone. */
export async function handleDeleteClient(authInput: CallerAuth | undefined, data: unknown, deps: DeletionDeps): Promise<{ deleted: boolean }> {
  const auth = requireVerified(authInput);
  const { salonId, clientId } = parseClientRequest(data);

  const member = await deps.db.doc(`salons/${salonId}/members/${auth.uid}`).get();
  if (!member.exists || member.get('role') !== 'owner') {
    throw new HttpsError('permission-denied', 'Solo il titolare può eliminare una cliente.');
  }

  const clientRef = deps.db.doc(`salons/${salonId}/clients/${clientId}`);
  const client = await clientRef.get();
  if (!client.exists) return { deleted: false };

  await deps.deleteFiles(`salons/${salonId}/clients/${clientId}/`);
  const timers = await deps.db.collection(`salons/${salonId}/timers`).where('clientId', '==', clientId).get();
  const batch = deps.db.batch();
  timers.docs.forEach((timer) => batch.delete(timer.ref));
  await batch.commit();
  await deps.db.recursiveDelete(clientRef);

  logger.info('Privacy: cliente eliminata', { timers: timers.size });
  return { deleted: true };
}

/**
 * Elimina l'account: i saloni di cui sei l'unica persona con tutti i loro dati,
 * l'appartenenza agli altri saloni, il profilo, il contatore di Horo AI e l'accesso.
 */
export async function handleDeleteAccount(auth: CallerAuth | undefined, data: unknown, deps: DeletionDeps): Promise<{ deleted: boolean }> {
  // Anche chi non ha ancora confermato l'email deve poter cancellare il proprio account.
  if (auth === undefined) throw new HttpsError('unauthenticated', 'Accesso richiesto.');
  if (data !== null && data !== undefined && !(isPlainObject(data) && Object.keys(data).length === 0)) invalid();

  const authTime = auth.token.auth_time;
  const nowSeconds = Math.floor(deps.now().getTime() / 1000);
  if (typeof authTime !== 'number' || nowSeconds - authTime > RECENT_LOGIN_SECONDS) {
    throw new HttpsError('failed-precondition', 'Serve un accesso recente.', { reason: 'recent-login' });
  }

  const uid = auth.uid;
  const owned = await deps.db.collection('salons').where('ownerUid', '==', uid).get();

  // Prima si controlla tutto, poi si cancella: un salone con altre persone non si chiude da qui.
  for (const salon of owned.docs) {
    const members = await salon.ref.collection('members').get();
    if (members.docs.some((member) => member.id !== uid)) {
      throw new HttpsError('failed-precondition', 'Nel salone lavorano altre persone.', { reason: 'salon-has-members' });
    }
  }

  // Ogni salone si segna "in chiusura" nella stessa transazione che ricontrolla la squadra:
  // da quel momento nessun invito può far entrare qualcuno mentre si cancella.
  for (const salon of owned.docs) {
    await deps.db.runTransaction(async (tx) => {
      const members = await tx.get(salon.ref.collection('members'));
      if (members.docs.some((member) => member.id !== uid)) {
        throw new HttpsError('failed-precondition', 'Nel salone lavorano altre persone.', { reason: 'salon-has-members' });
      }
      tx.update(salon.ref, { closing: true });
    });
  }

  for (const salon of owned.docs) {
    await deps.deleteFiles(`salons/${salon.id}/`);
    await deps.db.recursiveDelete(salon.ref);
  }

  // Appartenenza a un salone non tuo: si esce dal salone, i dati del salone restano al titolare.
  const profile = await deps.db.doc(`users/${uid}`).get();
  const salonId = profile.get('salonId');
  if (typeof salonId === 'string' && ID.test(salonId) && !owned.docs.some((salon) => salon.id === salonId)) {
    await deps.db.doc(`salons/${salonId}/members/${uid}`).delete();
  }

  await deps.db.doc(`users/${uid}`).delete();
  await deps.db.doc(`aiUsage/${uid}`).delete();
  await deps.deleteUser(uid);

  logger.info('Privacy: account eliminato', { salons: owned.size });
  return { deleted: true };
}
