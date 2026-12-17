// Controllo di ogni richiesta che arriva dall'app. Tutto ciò che non è previsto viene rifiutato.

export const LIMITS = {
  /** Lunghezza massima di una domanda, in caratteri. */
  messageMax: 500,
  /** Turni precedenti che l'app può rimandare (domanda + risposta = 2). */
  historyMax: 8,
  /** Lunghezza massima di una risposta precedente rimandata dall'app. */
  historyTextMax: 2000,
  /** Domande al giorno per persona. */
  dailyRequests: 30,
} as const;

export type Role = 'user' | 'assistant';

export interface Turn {
  role: Role;
  text: string;
}

/** Solo dati tecnici della cliente: mai nome, telefono, foto o note. */
export interface ClientContext {
  tone: string | null;
  healthRoots: number | null;
  healthLengths: number | null;
  healthEnds: number | null;
}

export interface AskRequest {
  salonId: string;
  message: string;
  history: Turn[];
  context: ClientContext | null;
}

export type ValidationReason = 'invalid' | 'personal-data';

export class ValidationError extends Error {
  constructor(readonly reason: ValidationReason, message: string) {
    super(message);
    this.name = 'ValidationError';
  }
}

const SALON_ID = /^[A-Za-z0-9_-]{1,128}$/;
/** Toni scritti come "6", "6.3", "10.01". */
const TONE = /^(?:[1-9]|10)(?:\.[0-9]{1,2})?$/;
/** Un indirizzo email. */
const EMAIL = /[^\s@]+@[^\s@]+\.[^\s@]+/;
/** Gruppi di almeno 2 cifre separati da spazi, punti o trattini: candidati numeri di telefono. */
const DIGIT_GROUPS = /\+?[0-9]{2,}(?:[ .\-/]?[0-9]{2,})*/g;

/** Vero se il testo contiene un numero con 9 cifre o più, come un telefono. Una lista di toni ("6.3 7.1") non lo è. */
export function containsPhoneNumber(text: string): boolean {
  for (const match of text.matchAll(DIGIT_GROUPS)) {
    if (match[0].replace(/[^0-9]/g, '').length >= 9) return true;
  }
  return false;
}
/** Caratteri di controllo, tranne a capo. */
const CONTROL = /[\u0000-\u0009\u000B-\u001F\u007F-\u009F\u200B-\u200F\u2028-\u202E\u2060-\u206F\uFEFF]/g;

function fail(message: string): never {
  throw new ValidationError('invalid', message);
}

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
    && Object.getPrototypeOf(value) === Object.prototype;
}

function onlyKeys(value: Record<string, unknown>, allowed: readonly string[], where: string): void {
  for (const key of Object.keys(value)) {
    if (!allowed.includes(key)) fail(`${where}: campo non previsto`);
  }
}

/** Ripulisce il testo libero e rifiuta quello che sembra un dato personale. */
export function cleanText(value: unknown, max: number, where: string, checkPersonalData: boolean): string {
  if (typeof value !== 'string') fail(`${where}: deve essere un testo`);
  const text = value.normalize('NFC').replace(CONTROL, '').replace(/\n{3,}/g, '\n\n').trim();
  if (text.length === 0) fail(`${where}: vuoto`);
  if (text.length > max) fail(`${where}: troppo lungo`);
  if (checkPersonalData && (EMAIL.test(text) || containsPhoneNumber(text))) {
    throw new ValidationError('personal-data', `${where}: contiene un'email o un telefono`);
  }
  return text;
}

function percent(value: unknown, where: string): number | null {
  if (value === undefined || value === null) return null;
  if (typeof value !== 'number' || !Number.isInteger(value) || value < 0 || value > 100) fail(`${where}: percentuale non valida`);
  return value;
}

function parseContext(value: unknown): ClientContext | null {
  if (value === undefined || value === null) return null;
  if (!isPlainObject(value)) fail('context: formato non valido');
  onlyKeys(value, ['tone', 'healthRoots', 'healthLengths', 'healthEnds'], 'context');
  let tone: string | null = null;
  if (value.tone !== undefined && value.tone !== null) {
    if (typeof value.tone !== 'string' || !TONE.test(value.tone)) fail('context.tone: tono non valido');
    tone = value.tone;
  }
  return {
    tone,
    healthRoots: percent(value.healthRoots, 'context.healthRoots'),
    healthLengths: percent(value.healthLengths, 'context.healthLengths'),
    healthEnds: percent(value.healthEnds, 'context.healthEnds'),
  };
}

function parseHistory(value: unknown): Turn[] {
  if (value === undefined || value === null) return [];
  if (!Array.isArray(value)) fail('history: deve essere un elenco');
  if (value.length > LIMITS.historyMax || value.length % 2 !== 0) fail('history: numero di turni non valido');
  return value.map((item, index) => {
    if (!isPlainObject(item)) fail('history: turno non valido');
    onlyKeys(item, ['role', 'text'], 'history');
    const expected: Role = index % 2 === 0 ? 'user' : 'assistant';
    if (item.role !== expected) fail('history: ordine dei turni non valido');
    const text = expected === 'user'
      ? cleanText(item.text, LIMITS.messageMax, 'history', true)
      : cleanText(item.text, LIMITS.historyTextMax, 'history', false);
    return { role: expected, text };
  });
}

export function parseAskRequest(data: unknown): AskRequest {
  if (!isPlainObject(data)) fail('richiesta: formato non valido');
  onlyKeys(data, ['salonId', 'message', 'history', 'context'], 'richiesta');
  if (typeof data.salonId !== 'string' || !SALON_ID.test(data.salonId)) fail('salonId: non valido');
  return {
    salonId: data.salonId,
    message: cleanText(data.message, LIMITS.messageMax, 'message', true),
    history: parseHistory(data.history),
    context: parseContext(data.context),
  };
}
