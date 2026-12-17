// Funzioni server di Horo AI. Tutte in Europa (Belgio).
import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { defineSecret } from 'firebase-functions/params';
import { onCall } from 'firebase-functions/v2/https';
import { handleAsk } from './assistant/handler.js';
import { createAnthropicModel, type AskModel } from './assistant/model.js';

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
