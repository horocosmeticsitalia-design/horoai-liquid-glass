// Funzioni server di Horo AI. Tutte in Europa (Belgio).
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { defineSecret } from 'firebase-functions/params';
import { onCall } from 'firebase-functions/v2/https';
import { handleAsk } from './assistant/handler.js';
import { createAnthropicModel, type AskModel } from './assistant/model.js';
import { handleDeleteAccount, handleDeleteClient, type DeletionDeps } from './privacy/deletion.js';
import { handleAcceptInvite, handleCreateInvite, handleRemoveMember, type TeamDeps } from './team/invites.js';

initializeApp();

/** La chiave Anthropic: la inserisce il titolare in Secret Manager, nessuno la vede nel codice. */
const anthropicKey = defineSecret('ANTHROPIC_API_KEY');

/** App Check è obbligatorio ovunque, tranne nel progetto di sviluppo e negli emulatori. */
const project = process.env.GCLOUD_PROJECT ?? '';
const enforceAppCheck = !(project === 'horoai-2' || project.startsWith('demo-'));

let model: AskModel | undefined;

export const askHoroAI = onCall(
  {
    region: 'europe-west1',
    secrets: [anthropicKey],
    enforceAppCheck,
    timeoutSeconds: 60,
    memory: '256MiB',
    maxInstances: 5,
    concurrency: 20,
  },
  (request) => handleAsk(request.auth, request.data, {
    db: getFirestore(),
    ask: () => {
      model ??= createAnthropicModel(anthropicKey.value());
      return model;
    },
    now: () => new Date(),
  }),
);

/** Cancella i file con questo prefisso. Se Storage non è ancora attivo non c'è niente da cancellare. */
async function deleteFiles(prefix: string): Promise<void> {
  try {
    await getStorage().bucket().deleteFiles({ prefix });
  } catch (error) {
    const code = (error as { code?: unknown }).code;
    if (code === 404) return;
    throw error;
  }
}

function deletionDeps(): DeletionDeps {
  return {
    db: getFirestore(),
    deleteFiles,
    deleteUser: async (uid) => {
      try {
        await getAuth().deleteUser(uid);
      } catch (error) {
        if ((error as { code?: unknown }).code === 'auth/user-not-found') return;
        throw error;
      }
    },
    now: () => new Date(),
  };
}

const privacyOptions = {
  region: 'europe-west1',
  enforceAppCheck,
  timeoutSeconds: 300,
  memory: '512MiB' as const,
  maxInstances: 3,
};

/** Elimina una cliente con storico, timer e foto (diritto all'oblio). */
export const deleteClient = onCall(privacyOptions, (request) => handleDeleteClient(request.auth, request.data, deletionDeps()));

/** Elimina l'account e i saloni di cui si è l'unica persona. */
export const deleteAccount = onCall(privacyOptions, (request) => handleDeleteAccount(request.auth, request.data, deletionDeps()));

function teamDeps(): TeamDeps {
  return { db: getFirestore(), now: () => new Date() };
}

const teamOptions = {
  region: 'europe-west1',
  enforceAppCheck,
  timeoutSeconds: 30,
  memory: '256MiB' as const,
  maxInstances: 3,
};

/** Il titolare crea un codice di invito per la squadra. */
export const createInvite = onCall(teamOptions, (request) => handleCreateInvite(request.auth, request.data, teamDeps()));

/** Una persona entra nel salone con il codice di invito. */
export const acceptInvite = onCall(teamOptions, (request) => handleAcceptInvite(request.auth, request.data, teamDeps()));

/** Il titolare toglie una persona dalla squadra. */
export const removeMember = onCall(teamOptions, (request) => handleRemoveMember(request.auth, request.data, teamDeps()));
