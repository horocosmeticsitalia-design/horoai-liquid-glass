// Il percorso completo di una domanda: chi sei, di quale salone, cosa chiedi, quante domande ti restano.
import type { Firestore } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { logger } from 'firebase-functions/v2';
import { buildSystemPrompt } from './prompt.js';
import { parseAskRequest, ValidationError } from './schema.js';
import { consumeDailyRequest, DailyLimitError } from './usage.js';
import { ModelUnavailableError, type AskModel } from './model.js';

export interface CallerAuth {
  uid: string;
  token: { email_verified?: boolean };
}

export interface AssistantDeps {
  db: Firestore;
  ask: () => AskModel;
  now: () => Date;
}

export interface AskResponse {
  reply: string;
  remainingToday: number;
}

export async function handleAsk(auth: CallerAuth | undefined, data: unknown, deps: AssistantDeps): Promise<AskResponse> {
  if (auth === undefined) throw new HttpsError('unauthenticated', 'Accesso richiesto.');
  if (auth.token.email_verified !== true) throw new HttpsError('permission-denied', 'Email non confermata.');

  let request;
  try {
    request = parseAskRequest(data);
  } catch (error) {
    if (error instanceof ValidationError) {
      throw new HttpsError('invalid-argument', 'Richiesta non valida.', { reason: error.reason });
    }
    throw error;
  }

  const member = await deps.db.doc(`salons/${request.salonId}/members/${auth.uid}`).get();
  if (!member.exists) throw new HttpsError('permission-denied', 'Non fai parte di questo salone.');

  let remainingToday: number;
  try {
    remainingToday = await consumeDailyRequest(deps.db, auth.uid, deps.now());
  } catch (error) {
    if (error instanceof DailyLimitError) {
      throw new HttpsError('resource-exhausted', 'Hai usato tutte le domande di oggi.');
    }
    throw error;
  }

  let output;
  try {
    output = await deps.ask()({
      system: buildSystemPrompt(request.context),
      turns: [...request.history, { role: 'user', text: request.message }],
    });
  } catch (error) {
    if (error instanceof ModelUnavailableError) {
      logger.warn('Horo AI: fornitore non disponibile', { category: error.category });
      throw new HttpsError('unavailable', 'Horo AI non è disponibile in questo momento.');
    }
    logger.error('Horo AI: errore inatteso');
    throw new HttpsError('internal', 'Errore inatteso.');
  }

  if (output.kind === 'refusal') {
    logger.info('Horo AI: richiesta rifiutata dal modello');
    throw new HttpsError('failed-precondition', 'Horo AI non può rispondere a questa domanda.', { reason: 'refusal' });
  }

  // Solo numeri tecnici nei log: mai la domanda, la risposta o chi l'ha fatta.
  logger.info('Horo AI: risposta', {
    model: output.model,
    stopReason: output.stopReason,
    inputTokens: output.inputTokens,
    outputTokens: output.outputTokens,
  });
  return { reply: output.text, remainingToday };
}
