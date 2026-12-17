// Test del controllo delle richieste: cosa passa e cosa viene rifiutato prima di arrivare all'AI.
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { containsPhoneNumber, parseAskRequest, ValidationError } from '../lib/assistant/schema.js';
import { buildSystemPrompt, describeContext } from '../lib/assistant/prompt.js';

const base = { salonId: 'salonA', message: 'Come neutralizzo i riflessi gialli su base 9?' };

function rejects(data, reason = 'invalid') {
  assert.throws(() => parseAskRequest(data), (error) => error instanceof ValidationError && error.reason === reason);
}

describe('Richiesta valida', () => {
  test('una domanda semplice passa, ripulita', () => {
    const parsed = parseAskRequest({ ...base, message: '  Miscela 1 : 1,5 per 60 g\u200B  ' });
    assert.equal(parsed.message, 'Miscela 1 : 1,5 per 60 g');
    assert.deepEqual(parsed.history, []);
    assert.equal(parsed.context, null);
  });

  test('passano storia e dati tecnici della cliente', () => {
    const parsed = parseAskRequest({
      ...base,
      history: [{ role: 'user', text: 'Ciao' }, { role: 'assistant', text: 'Dimmi pure.' }],
      context: { tone: '6.3', healthRoots: 80, healthLengths: 60, healthEnds: 40 },
    });
    assert.equal(parsed.history.length, 2);
    assert.equal(parsed.context.tone, '6.3');
  });

  test('una lista di toni non viene scambiata per un telefono', () => {
    assert.equal(containsPhoneNumber('Prova 6.3 7.1 8.0 9.1 con 20 vol'), false);
    assert.doesNotThrow(() => parseAskRequest({ ...base, message: 'Toni 6.3 7.1 8.0 9.1 10.1, 30 g e 45 g' }));
  });
});

describe('Richiesta rifiutata', () => {
  test('forme sbagliate', () => {
    rejects(null);
    rejects('ciao');
    rejects([base]);
    rejects({ ...base, extra: true });
    rejects({ ...base, salonId: '../altro' });
    rejects({ ...base, salonId: '' });
    rejects({ ...base, message: '' });
    rejects({ ...base, message: '   ' });
    rejects({ ...base, message: 42 });
    rejects({ ...base, message: 'x'.repeat(501) });
  });

  test('storia manomessa', () => {
    rejects({ ...base, history: 'ciao' });
    rejects({ ...base, history: [{ role: 'user', text: 'a' }] });
    rejects({ ...base, history: [{ role: 'assistant', text: 'a' }, { role: 'user', text: 'b' }] });
    rejects({ ...base, history: [{ role: 'system', text: 'a' }, { role: 'assistant', text: 'b' }] });
    rejects({ ...base, history: [{ role: 'user', text: 'a', extra: 1 }, { role: 'assistant', text: 'b' }] });
    const tooLong = Array.from({ length: 10 }, (_, i) => ({ role: i % 2 === 0 ? 'user' : 'assistant', text: 'a' }));
    rejects({ ...base, history: tooLong });
  });

  test('dati della cliente non tecnici o fuori misura', () => {
    rejects({ ...base, context: { name: 'Giulia' } });
    rejects({ ...base, context: { tone: 'biondo' } });
    rejects({ ...base, context: { tone: '11.1' } });
    rejects({ ...base, context: { healthEnds: 101 } });
    rejects({ ...base, context: { healthEnds: 40.5 } });
  });

  test('email e telefoni non arrivano mai all\'AI', () => {
    rejects({ ...base, message: 'Scrivile a giulia@example.com' }, 'personal-data');
    rejects({ ...base, message: 'Il suo numero è 333 123 4567' }, 'personal-data');
    rejects({ ...base, message: 'Chiama +39 3331234567' }, 'personal-data');
    rejects({ ...base, history: [{ role: 'user', text: 'tel 3331234567' }, { role: 'assistant', text: 'ok' }] }, 'personal-data');
  });
});

describe('Istruzioni al modello', () => {
  test('senza cliente restano le istruzioni di base', () => {
    assert.equal(describeContext(null), null);
    assert.ok(buildSystemPrompt(null).startsWith('Sei Horo AI'));
  });

  test('con la cliente aggiungono solo numeri tecnici', () => {
    const text = describeContext({ tone: '6.3', healthRoots: 80, healthLengths: null, healthEnds: 40 });
    assert.equal(text, 'Dati tecnici della cliente aperta: tono di base attuale 6.3; salute del capello: radici 80%, punte 40%.');
  });
});
