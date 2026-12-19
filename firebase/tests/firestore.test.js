// Test delle regole Firestore: ogni blocco prova sia ciò che deve riuscire sia gli attacchi che devono fallire.
import assert from 'node:assert/strict';
import { after, before, beforeEach, describe, test } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  addDoc, collection, collectionGroup, deleteDoc, deleteField, orderBy, query, where, doc, getDoc, getDocs, serverTimestamp, setDoc, Timestamp, updateDoc, writeBatch,
} from 'firebase/firestore';
import {
  createEnv, createSalonBatch, seedSalon, validClient, validFormula, verified,
} from './helpers.js';

let env;

before(async () => { env = await createEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); });

describe('Accesso senza identità valida', () => {
  test('chi non ha fatto l\'accesso non legge nulla', async () => {
    await seedSalon(env);
    const db = env.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(db, 'salons/salonA')));
    await assertFails(getDoc(doc(db, 'salons/salonA/clients/c1')));
  });

  test('un utente con email non verificata non legge nemmeno il proprio salone', async () => {
    await seedSalon(env);
    const db = env.authenticatedContext('alice', { email_verified: false }).firestore();
    await assertFails(getDoc(doc(db, 'salons/salonA/clients/c1')));
  });

  test('i percorsi non previsti sono vietati a tutti', async () => {
    const db = verified(env, 'alice').firestore();
    await assertFails(setDoc(doc(db, 'limitiUtente/alice'), { totale: 0 }));
    await assertFails(getDoc(doc(db, 'limitiGlobali/oggi')));
  });

  test('il contatore delle domande a Horo AI lo scrive solo il server', async () => {
    const db = verified(env, 'alice').firestore();
    await assertFails(getDoc(doc(db, 'aiUsage/alice')));
    await assertFails(setDoc(doc(db, 'aiUsage/alice'), { day: '2026-12-17', count: 0 }));
    await assertFails(deleteDoc(doc(db, 'aiUsage/alice')));
    await assertFails(getDoc(doc(db, 'aiUsage/bob')));
  });
});

describe('Creazione del salone', () => {
  test('un utente crea il proprio salone diventandone titolare', async () => {
    const db = verified(env, 'alice').firestore();
    await assertSucceeds(createSalonBatch(db, 'nuovo', 'alice'));
    await assertSucceeds(getDoc(doc(db, 'salons/nuovo')));
  });

  test('non si crea un salone senza l\'appartenenza da titolare', async () => {
    const db = verified(env, 'alice').firestore();
    await assertFails(setDoc(doc(db, 'salons/nuovo'), { name: 'Salone', ownerUid: 'alice', createdAt: serverTimestamp() }));
  });

  test('non si crea un salone intestato a qualcun altro', async () => {
    const db = verified(env, 'bob').firestore();
    await assertFails(createSalonBatch(db, 'nuovo', 'bob', { ownerUid: 'alice' }));
  });

  test('non si aggiungono campi non previsti al salone', async () => {
    const db = verified(env, 'alice').firestore();
    await assertFails(createSalonBatch(db, 'nuovo', 'alice', { piano: 'gratis-per-sempre' }));
  });

  test('l\'app crea salone, appartenenza e profilo in un\'unica scrittura', async () => {
    const db = verified(env, 'alice').firestore();
    await assertSucceeds(createSalonBatch(db, 'nuovo', 'alice', { workMode: 'team' }, { jobRole: 'colorista' }, { displayName: 'Alice' }));
    const profile = await getDoc(doc(db, 'users/alice'));
    if (profile.data().salonId !== 'nuovo') throw new Error('salonId non salvato');
  });

  test('il modo di lavorare è solo "solo" o "team"', async () => {
    const db = verified(env, 'alice').firestore();
    await assertFails(createSalonBatch(db, 'nuovo', 'alice', { workMode: 'franchising' }));
    await assertFails(createSalonBatch(db, 'nuovo', 'alice', { workMode: undefined }));
  });

  test('il ruolo di lavoro è obbligatorio e tra quelli previsti', async () => {
    const db = verified(env, 'alice').firestore();
    await assertFails(createSalonBatch(db, 'nuovo', 'alice', {}, { jobRole: 'direttore' }));
    await assertFails(createSalonBatch(db, 'nuovo', 'alice', {}, { jobRole: undefined }));
  });

  test('chi ha l\'email non verificata non crea saloni', async () => {
    const db = env.authenticatedContext('alice', { email_verified: false }).firestore();
    await assertFails(createSalonBatch(db, 'nuovo', 'alice', {}, {}, { displayName: 'Alice' }));
  });

  test('non si falsifica la data di creazione', async () => {
    const db = verified(env, 'alice').firestore();
    await assertFails(createSalonBatch(db, 'nuovo', 'alice', { createdAt: Timestamp.fromDate(new Date('2020-01-01')) }));
  });
});

describe('Isolamento tra saloni', () => {
  test('il titolare e la colorista leggono le clienti del proprio salone', async () => {
    await seedSalon(env);
    await assertSucceeds(getDoc(doc(verified(env, 'alice').firestore(), 'salons/salonA/clients/c1')));
    await assertSucceeds(getDocs(collection(verified(env, 'carla').firestore(), 'salons/salonA/clients')));
  });

  test('un utente di un altro salone non legge né elenca le clienti', async () => {
    await seedSalon(env);
    await seedSalon(env, { salonId: 'salonB', owner: 'bob', staff: null, client: null });
    const db = verified(env, 'bob').firestore();
    await assertFails(getDoc(doc(db, 'salons/salonA')));
    await assertFails(getDoc(doc(db, 'salons/salonA/clients/c1')));
    await assertFails(getDocs(collection(db, 'salons/salonA/clients')));
    await assertFails(getDocs(collection(db, 'salons/salonA/members')));
  });

  test('un estraneo non scrive clienti in un salone altrui', async () => {
    await seedSalon(env);
    const db = verified(env, 'bob').firestore();
    await assertFails(addDoc(collection(db, 'salons/salonA/clients'), validClient('bob')));
  });

  test('un estraneo non si aggiunge come membro di un salone esistente', async () => {
    await seedSalon(env);
    const db = verified(env, 'bob').firestore();
    await assertFails(setDoc(doc(db, 'salons/salonA/members/bob'), { role: 'owner', jobRole: 'titolare', joinedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db, 'salons/salonA/members/bob'), { role: 'colorist', jobRole: 'colorista', joinedAt: serverTimestamp() }));
  });

  test('un estraneo non prende possesso di un salone esistente ricreandolo', async () => {
    await seedSalon(env);
    const db = verified(env, 'bob').firestore();
    await assertFails(createSalonBatch(db, 'salonA', 'bob'));
  });

  test('una colorista non si promuove a titolare', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    await assertFails(updateDoc(doc(db, 'salons/salonA/members/carla'), { role: 'owner' }));
  });

  test('solo il titolare rinomina il salone', async () => {
    await seedSalon(env);
    await assertFails(updateDoc(doc(verified(env, 'carla').firestore(), 'salons/salonA'), { name: 'Altro' }));
    await assertSucceeds(updateDoc(doc(verified(env, 'alice').firestore(), 'salons/salonA'), { name: 'Atelier Alice' }));
  });

  test('il titolare non cambia l\'intestatario del salone', async () => {
    await seedSalon(env);
    await assertFails(updateDoc(doc(verified(env, 'alice').firestore(), 'salons/salonA'), { ownerUid: 'bob' }));
  });

  test('nessuno elimina un salone dall\'app', async () => {
    await seedSalon(env);
    await assertFails(deleteDoc(doc(verified(env, 'alice').firestore(), 'salons/salonA')));
  });
});

describe('Schede clienti', () => {
  test('una colorista crea una scheda valida', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    await assertSucceeds(addDoc(collection(db, 'salons/salonA/clients'), validClient('carla', { phone: '+39 333 1234567', notes: 'Cute sensibile' })));
  });

  const invalid = {
    'campo non previsto': { codiceFiscale: 'RSSGLI80A01H501Z' },
    'tono malformato': { tone: 'biondo' },
    'percentuale oltre 100': { health: { roots: 150, lengths: 74, ends: 55 } },
    'percentuale non intera': { health: { roots: 88.5, lengths: 74, ends: 55 } },
    'nome vuoto': { firstName: '' },
    'nome troppo lungo': { firstName: 'x'.repeat(61) },
    'note troppo lunghe': { notes: 'x'.repeat(1001) },
    'telefono con lettere': { phone: 'chiamami' },
    'consensi incompleti': { consents: { data: true } },
    'autore falsificato': { createdBy: 'alice' },
    'senza consenso al trattamento dei dati': { consents: { data: false, photos: false, updatedAt: serverTimestamp() } },
    'data del consenso inventata': { consents: { data: true, photos: true, updatedAt: Timestamp.fromDate(new Date('2020-01-01')) } },
    'richiamo non booleano': { recall: 'sì' },
  };
  for (const [name, extra] of Object.entries(invalid)) {
    test(`rifiuta una scheda con ${name}`, async () => {
      await seedSalon(env);
      const db = verified(env, 'carla').firestore();
      await assertFails(addDoc(collection(db, 'salons/salonA/clients'), validClient('carla', extra)));
    });
  }

  test('rifiuta una scheda senza campi obbligatori', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const { consents, ...missing } = validClient('carla');
    await assertFails(addDoc(collection(db, 'salons/salonA/clients'), missing));
  });

  test('si aggiorna una scheda ma non si cambia chi l\'ha creata', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const ref = doc(db, 'salons/salonA/clients/c1');
    await assertSucceeds(updateDoc(ref, { tone: '7.3', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { createdBy: 'carla', updatedAt: serverTimestamp() }));
  });

  test('salvare una formula scrive lo storico e aggiorna tono e ultimo servizio insieme', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const client = doc(db, 'salons/salonA/clients/c1');
    const batch = writeBatch(db);
    batch.set(doc(collection(client, 'services')), {
      type: 'colore', salonId: 'salonA', date: serverTimestamp(), createdBy: 'carla', createdAt: serverTimestamp(),
      formula: { colors: [{ tone: '8.3', grams: 20 }, { tone: '8.0', grams: 20 }], oxidantVol: 30, oxidantGrams: 60, minutes: 40 },
    });
    batch.update(client, { tone: '8.3', lastServiceAt: serverTimestamp(), updatedAt: serverTimestamp() });
    await assertSucceeds(batch.commit());

    const bad = writeBatch(db);
    bad.set(doc(collection(client, 'services')), {
      type: 'colore', salonId: 'salonA', date: serverTimestamp(), createdBy: 'carla', createdAt: serverTimestamp(),
      formula: { colors: ['8.3'], oxidantVol: 30, oxidantGrams: 60, minutes: 40 },
    });
    bad.update(client, { tone: '8.3', lastServiceAt: serverTimestamp(), updatedAt: serverTimestamp() });
    await assertFails(bad.commit());
  });

  test('una scheda nuova si crea senza analisi del capello', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const { health, ...withoutHealth } = validClient('carla', { recall: false });
    await assertSucceeds(addDoc(collection(db, 'salons/salonA/clients'), withoutHealth));
  });

  test('si segna una cliente da richiamare senza toccare i consensi', async () => {
    await seedSalon(env);
    const ref = doc(verified(env, 'carla').firestore(), 'salons/salonA/clients/c1');
    await assertSucceeds(updateDoc(ref, { recall: true, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { recall: 1, updatedAt: serverTimestamp() }));
  });

  test('il consenso alle foto si cambia solo con la data del cambio', async () => {
    await seedSalon(env);
    const ref = doc(verified(env, 'carla').firestore(), 'salons/salonA/clients/c1');
    await assertFails(updateDoc(ref, { 'consents.photos': false, updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref, { consents: { data: true, photos: false, updatedAt: serverTimestamp() }, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { consents: { data: false, photos: false, updatedAt: serverTimestamp() }, updatedAt: serverTimestamp() }));
  });

  test('solo il titolare cancella una cliente', async () => {
    await seedSalon(env);
    await assertFails(deleteDoc(doc(verified(env, 'carla').firestore(), 'salons/salonA/clients/c1')));
    await assertSucceeds(deleteDoc(doc(verified(env, 'alice').firestore(), 'salons/salonA/clients/c1')));
  });
});

describe('Storico servizi', () => {
  const service = (uid, extra = {}) => ({
    type: 'ritocco', salonId: 'salonA', date: Timestamp.now(), formula: validFormula(),
    createdBy: uid, createdAt: serverTimestamp(), ...extra,
  });

  test('una colorista registra un servizio per una cliente esistente', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    await assertSucceeds(addDoc(collection(db, 'salons/salonA/clients/c1/services'), service('carla')));
  });

  test('rifiuta servizi per clienti inesistenti, tipi sconosciuti o ossidanti non validi', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    await assertFails(addDoc(collection(db, 'salons/salonA/clients/nessuna/services'), service('carla')));
    await assertFails(addDoc(collection(db, 'salons/salonA/clients/c1/services'), service('carla', { type: 'tatuaggio' })));
    await assertFails(addDoc(collection(db, 'salons/salonA/clients/c1/services'), service('carla', { formula: { ...validFormula(), oxidantVol: 50 } })));
  });

  const badColors = {
    'un colore scritto come testo libero': ['6.3'],
    'un tono malformato': [{ tone: 'biondo', grams: 40 }],
    'grammi non interi': [{ tone: '6.3', grams: 40.5 }],
    'grammi esagerati': [{ tone: '6.3', grams: 301 }],
    'un campo in più nel colore': [{ tone: '6.3', grams: 40, nota: 'x' }],
    'un sesto colore sbagliato': [1, 2, 3, 4, 5].map(() => ({ tone: '6.3', grams: 10 })).concat([{ tone: '6.3' }]),
    'sette colori': [1, 2, 3, 4, 5, 6, 7].map(() => ({ tone: '6.3', grams: 10 })),
    'nessun colore': [],
  };
  for (const [name, colors] of Object.entries(badColors)) {
    test(`rifiuta una formula con ${name}`, async () => {
      await seedSalon(env);
      const db = verified(env, 'carla').firestore();
      await assertFails(addDoc(collection(db, 'salons/salonA/clients/c1/services'), service('carla', { formula: { ...validFormula(), colors } })));
    });
  }

  test('accetta una miscela di più colori, come per la copertura dei bianchi', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const colors = [{ tone: '6.3', grams: 20 }, { tone: '6.0', grams: 20 }];
    await assertSucceeds(addDoc(collection(db, 'salons/salonA/clients/c1/services'), service('carla', { formula: { ...validFormula(), colors } })));
  });

  test('dopo la posa si modificano solo esito e note', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const ref = await addDoc(collection(db, 'salons/salonA/clients/c1/services'), service('carla'));
    await assertSucceeds(updateDoc(ref, { outcome: 'Copertura piena', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { formula: { ...validFormula(), minutes: 5 }, updatedAt: serverTimestamp() }));
  });

  test('un estraneo non legge lo storico', async () => {
    await seedSalon(env);
    await assertFails(getDocs(collection(verified(env, 'bob').firestore(), 'salons/salonA/clients/c1/services')));
  });

  test('un servizio deve dichiarare il salone del suo percorso', async () => {
    await seedSalon(env);
    await seedSalon(env, { salonId: 'salonB', owner: 'bob', staff: null, client: 'c9' });
    const db = verified(env, 'carla').firestore();
    const services = collection(db, 'salons/salonA/clients/c1/services');
    const { salonId, ...withoutSalon } = service('carla');
    await assertFails(addDoc(services, withoutSalon));
    await assertFails(addDoc(services, service('carla', { salonId: 'salonB' })));
    await assertFails(addDoc(services, service('carla', { salonId: 42 })));
  });

  test('Andamento: si leggono i servizi di tutto il proprio salone, mai quelli degli altri', async () => {
    await seedSalon(env);
    await seedSalon(env, { salonId: 'salonB', owner: 'bob', staff: null, client: 'c9' });
    await env.withSecurityRulesDisabled(async (ctx) => {
      const admin = ctx.firestore();
      await setDoc(doc(admin, 'salons/salonA/clients/c1/services/s1'), service('carla'));
      await setDoc(doc(admin, 'salons/salonB/clients/c9/services/s9'), service('bob', { salonId: 'salonB' }));
    });
    const sinceMonday = Timestamp.fromMillis(Date.now() - 7 * 86400000);
    const forSalon = (db, id) => query(collectionGroup(db, 'services'), where('salonId', '==', id), where('date', '>=', sinceMonday), orderBy('date'));

    const carla = verified(env, 'carla').firestore();
    const mine = await assertSucceeds(getDocs(forSalon(carla, 'salonA')));
    if (mine.size !== 1) throw new Error(`attesi 1 servizio, trovati ${mine.size}`);
    await assertFails(getDocs(forSalon(carla, 'salonB')));
    await assertFails(getDocs(query(collectionGroup(carla, 'services'))));
    await assertFails(getDoc(doc(carla, 'salons/salonB/clients/c9/services/s9')));

    await assertFails(getDocs(forSalon(env.unauthenticatedContext().firestore(), 'salonA')));
    await assertFails(getDocs(forSalon(verified(env, 'mallory').firestore(), 'salonA')));
  });
});

describe('Ricette e timer', () => {
  test('ricette: creazione valida, campi estranei rifiutati, estranei esclusi', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const recipe = { name: 'Biondo miele', formula: validFormula(), createdBy: 'carla', createdAt: serverTimestamp() };
    await assertSucceeds(addDoc(collection(db, 'salons/salonA/recipes'), recipe));
    await assertFails(addDoc(collection(db, 'salons/salonA/recipes'), { ...recipe, prezzo: 10 }));
    await assertFails(addDoc(collection(verified(env, 'bob').firestore(), 'salons/salonA/recipes'), { ...recipe, createdBy: 'bob' }));
  });

  test('timer: avvio, pausa e limiti di durata', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const timer = { label: 'Anna Testa · 6.3', totalSeconds: 1800, startedAt: Timestamp.now(), createdBy: 'carla', createdAt: serverTimestamp() };
    const ref = await assertSucceeds(addDoc(collection(db, 'salons/salonA/timers'), timer));
    await assertSucceeds(updateDoc(ref, { pausedAt: Timestamp.now(), remainingSeconds: 760 }));
    await assertFails(updateDoc(ref, { label: 'Altro' }));
    await assertFails(addDoc(collection(db, 'salons/salonA/timers'), { ...timer, totalSeconds: 99999 }));
  });

  test('timer: ripresa dopo la pausa, minuti in più e fine posa', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const timer = { label: '6.3 · 20 vol', totalSeconds: 1800, startedAt: Timestamp.now(), clientId: 'c1', createdBy: 'carla', createdAt: serverTimestamp() };
    const ref = await assertSucceeds(addDoc(collection(db, 'salons/salonA/timers'), timer));
    await assertSucceeds(updateDoc(ref, { pausedAt: Timestamp.now(), remainingSeconds: 30 }));
    await assertSucceeds(updateDoc(ref, { startedAt: Timestamp.now(), pausedAt: null, remainingSeconds: null }));
    await assertSucceeds(updateDoc(ref, { totalSeconds: 2100 }));
    await assertFails(updateDoc(ref, { totalSeconds: 7500 }));
    await assertFails(updateDoc(ref, { remainingSeconds: -5 }));
    await assertFails(updateDoc(ref, { clientId: 'c2' }));
    await assertFails(deleteDoc(doc(verified(env, 'bob').firestore(), ref.path)));
    await assertSucceeds(deleteDoc(ref));
  });

  test('timer: la cliente deve esistere nel salone, e solo i membri vedono i timer', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    const timer = { label: 'Servizio libero', totalSeconds: 900, startedAt: Timestamp.now(), createdBy: 'carla', createdAt: serverTimestamp() };
    await assertSucceeds(addDoc(collection(db, 'salons/salonA/timers'), timer));
    await assertFails(addDoc(collection(db, 'salons/salonA/timers'), { ...timer, clientId: 'inventata' }));
    await assertFails(addDoc(collection(db, 'salons/salonA/timers'), { ...timer, totalSeconds: 30 }));
    await assertFails(getDocs(collection(verified(env, 'bob').firestore(), 'salons/salonA/timers')));
  });
});

describe('Avvio della posa dalla formula', () => {
  // L'app salva in un'unica scrittura il servizio nello storico, l'ultimo servizio sulla scheda
  // e il timer della posa. I codici dei documenti li sceglie l'app: se riprova, usa gli stessi.
  // Il tono della scheda non si tocca: all'avvio il risultato non è ancora confermato.
  const serviceId = 'Kx7Qp2Lm9Rt4Vb8Nc1Zd';
  const timerId = 'Hw3Ys6Fj0Ug5Ea2Pk8Tn';
  const serviceRef = (db) => doc(db, 'salons/salonA/clients/c1/services', serviceId);
  const timerRef = (db) => doc(db, 'salons/salonA/timers', timerId);
  const serviceFields = (uid) => ({
    type: 'colore', salonId: 'salonA', date: serverTimestamp(), formula: validFormula(),
    createdBy: uid, createdAt: serverTimestamp(),
  });
  const timerFields = (uid, extra = {}) => ({
    label: '6.3 · 20 vol', totalSeconds: 1800, startedAt: Timestamp.now(), clientId: 'c1',
    createdBy: uid, createdAt: serverTimestamp(), ...extra,
  });

  function startPosa(db, uid, timerExtra = {}) {
    const batch = writeBatch(db);
    batch.set(serviceRef(db), serviceFields(uid));
    batch.update(doc(db, 'salons/salonA/clients/c1'), { lastServiceAt: serverTimestamp(), updatedAt: serverTimestamp() });
    batch.set(timerRef(db), timerFields(uid, timerExtra));
    return batch.commit();
  }

  test('storico, ultimo servizio e timer si salvano insieme, e il tono resta com\'è', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    await assertSucceeds(startPosa(db, 'carla'));

    const client = (await getDoc(doc(db, 'salons/salonA/clients/c1'))).data();
    if (client.tone !== '6.3') throw new Error(`il tono è cambiato in ${client.tone}`);
    if (!client.lastServiceAt) throw new Error('ultimo servizio non salvato');
    const service = (await getDoc(serviceRef(db))).data();
    if (service?.formula.colors[0].grams !== 40) throw new Error('grammi non salvati nello storico');
    const timer = (await getDoc(timerRef(db))).data();
    if (timer?.clientId !== 'c1') throw new Error('timer non collegato alla cliente');
  });

  test('riprovare con gli stessi codici non crea doppioni e non sovrascrive', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    await assertSucceeds(startPosa(db, 'carla'));
    await assertFails(startPosa(db, 'carla'));
    // Nemmeno una parte da sola sovrascrive quella già salvata.
    await assertFails(setDoc(serviceRef(db), serviceFields('carla')));
    await assertFails(setDoc(timerRef(db), timerFields('carla')));

    const services = await getDocs(collection(db, 'salons/salonA/clients/c1/services'));
    const timers = await getDocs(collection(db, 'salons/salonA/timers'));
    if (services.size !== 1 || timers.size !== 1) {
      throw new Error(`attesi 1 servizio e 1 timer, trovati ${services.size} e ${timers.size}`);
    }
  });

  test('se una parte non è valida non si salva niente', async () => {
    await seedSalon(env);
    const db = verified(env, 'carla').firestore();
    await assertFails(startPosa(db, 'carla', { totalSeconds: 99999 }));
    await assertFails(startPosa(db, 'carla', { clientId: 'inventata' }));

    const service = await getDoc(serviceRef(db));
    const timer = await getDoc(timerRef(db));
    const client = (await getDoc(doc(db, 'salons/salonA/clients/c1'))).data();
    if (service.exists() || timer.exists() || client.lastServiceAt) {
      throw new Error('una scrittura rifiutata ha lasciato dati a metà');
    }
  });

  test('chi non è del salone non avvia una posa sulle sue clienti', async () => {
    await seedSalon(env);
    await seedSalon(env, { salonId: 'salonB', owner: 'bob', staff: null, client: null });
    await assertFails(startPosa(verified(env, 'bob').firestore(), 'bob'));
  });
});

describe('Formula applicata', () => {
  // La formula prevista (A1) resta nel servizio così com'è. Com'è stata applicata si aggiunge
  // accanto, nel campo application dello stesso documento, scritto come lo scrive l'app.
  const plan = () => ({
    colors: [{ tone: '6.3', grams: 20 }, { tone: '6.0', grams: 20 }], oxidantVol: 20, oxidantGrams: 60, minutes: 35,
  });
  const path = 'salons/salonA/clients/c1/services/s1';
  const db = (uid) => verified(env, uid).firestore();
  const ref = (uid) => doc(db(uid), path);
  const isTimestamp = (v) => typeof v?.toMillis === 'function';
  const read = async () => {
    let data;
    await env.withSecurityRulesDisabled(async (ctx) => { data = (await getDoc(doc(ctx.firestore(), path))).data(); });
    return data;
  };

  // Salone con titolare alice e due coloriste, carla e dario, e una visita preparata da carla.
  async function seedVisit(extra = {}) {
    await seedSalon(env);
    await env.withSecurityRulesDisabled(async (ctx) => {
      const admin = ctx.firestore();
      await setDoc(doc(admin, 'salons/salonA/members/dario'), { role: 'member', jobRole: 'colorista', joinedAt: Timestamp.now() });
      await setDoc(doc(admin, path), {
        type: 'colore', salonId: 'salonA', date: Timestamp.now(), formula: plan(),
        createdBy: 'carla', createdAt: Timestamp.now(), ...extra,
      });
    });
  }

  // A1 usata così com'era: la mappa intera.
  const unchanged = (uid, extra = {}) => ({
    application: { status: 'unchanged', appliedBy: uid, appliedAt: serverTimestamp(), ...extra },
    updatedAt: serverTimestamp(),
  });
  // Variante confermata: campo per campo, così chi ha salvato la bozza resta registrato.
  const modified = (uid, extra = {}) => ({
    'application.status': 'modified',
    'application.colorGrams': [20, 30],
    'application.oxidantGrams': 75,
    'application.reason': 'Più capelli bianchi del previsto',
    'application.appliedBy': uid,
    'application.appliedAt': serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...extra,
  });
  // Variante da completare: la mappa intera, il motivo può mancare.
  const draft = (uid, extra = {}) => ({
    application: { status: 'draft', colorGrams: [25, 20], oxidantGrams: 70, draftBy: uid, draftAt: serverTimestamp(), ...extra },
    updatedAt: serverTimestamp(),
  });

  test('una colorista conferma la formula prevista: A1 resta com\'era e la conferma è definitiva', async () => {
    await seedVisit();
    await assertSucceeds(updateDoc(ref('carla'), unchanged('carla')));

    const saved = await read();
    assert.deepEqual(saved.formula, plan(), 'la formula prevista è cambiata');
    assert.equal(saved.application.status, 'unchanged');
    assert.equal(saved.application.appliedBy, 'carla');
    assert.ok(isTimestamp(saved.application.appliedAt), 'manca l\'ora della conferma');

    // Nessuno la cambia più, nemmeno la titolare, e non si cancella.
    await assertFails(updateDoc(ref('carla'), unchanged('carla')));
    await assertFails(updateDoc(ref('carla'), modified('carla')));
    await assertFails(updateDoc(ref('alice'), modified('alice')));
    await assertFails(updateDoc(ref('alice'), { application: deleteField(), updatedAt: serverTimestamp() }));
    // Esito e note si aggiungono ancora.
    await assertSucceeds(updateDoc(ref('carla'), { outcome: 'Copertura piena', updatedAt: serverTimestamp() }));
  });

  test('variante confermata: grammi usati e motivo accanto alla prevista, e la visita resta una sola', async () => {
    await seedVisit();
    await assertSucceeds(updateDoc(ref('dario'), modified('dario')));

    const saved = await read();
    assert.deepEqual(saved.formula, plan(), 'la variante ha sovrascritto la formula prevista');
    assert.deepEqual(saved.application.colorGrams, [20, 30]);
    assert.equal(saved.application.oxidantGrams, 75);
    assert.equal(saved.application.reason, 'Più capelli bianchi del previsto');
    assert.equal(saved.application.appliedBy, 'dario');
    assert.equal(saved.createdBy, 'carla', 'chi ha preparato la formula è cambiato');

    // Andamento: una visita, non due.
    const visits = await getDocs(query(collectionGroup(db('alice'), 'services'), where('salonId', '==', 'salonA')));
    assert.equal(visits.size, 1);

    await assertFails(updateDoc(ref('dario'), modified('dario', { 'application.colorGrams': [20, 35] })));
    await assertFails(updateDoc(ref('dario'), draft('dario')));
    await assertFails(updateDoc(ref('alice'), unchanged('alice')));
  });

  const badVariants = {
    'uguale alla prevista': { 'application.colorGrams': [20, 20], 'application.oxidantGrams': 60 },
    'con un colore in meno': { 'application.colorGrams': [30] },
    'con un colore in più': { 'application.colorGrams': [20, 30, 10] },
    'con zero grammi di colore': { 'application.colorGrams': [0, 30] },
    'con grammi esagerati': { 'application.colorGrams': [20, 301] },
    'con grammi non interi': { 'application.colorGrams': [20, 30.5] },
    'con grammi scritti come testo': { 'application.colorGrams': [20, '30'] },
    'con troppo ossidante': { 'application.oxidantGrams': 501 },
    'con ossidante negativo': { 'application.oxidantGrams': -5 },
    'senza motivo': { 'application.reason': deleteField() },
    'con il motivo vuoto': { 'application.reason': '' },
    'con il motivo fatto di soli spazi': { 'application.reason': '   ' },
    'con il motivo troppo lungo': { 'application.reason': 'x'.repeat(301) },
    'con il motivo non di testo': { 'application.reason': 42 },
    'con un tono cambiato': { 'application.tone': '7.3' },
    'a nome di un\'altra persona': { 'application.appliedBy': 'alice' },
    'con un\'ora scelta dal telefono': { 'application.appliedAt': Timestamp.fromMillis(Date.now() - 86400000) },
    'con uno stato sconosciuto': { 'application.status': 'approvata' },
    'insieme a una formula prevista cambiata': { formula: { ...plan(), minutes: 50 } },
    'insieme a un\'altra data della visita': { date: Timestamp.fromMillis(Date.now() - 86400000) },
  };
  for (const [name, extra] of Object.entries(badVariants)) {
    test(`rifiuta una variante ${name}`, async () => {
      await seedVisit();
      await assertFails(updateDoc(ref('carla'), modified('carla', extra)));
      assert.equal((await read()).application, undefined, 'una variante rifiutata ha lasciato dati');
    });
  }

  test('la conferma della prevista ha solo stato, autore e ora del server', async () => {
    await seedVisit();
    await assertFails(updateDoc(ref('carla'), unchanged('carla', { colorGrams: [20, 30] })));
    await assertFails(updateDoc(ref('carla'), unchanged('carla', { reason: 'Nessuno' })));
    await assertFails(updateDoc(ref('carla'), unchanged('alice')));
    await assertFails(updateDoc(ref('carla'), unchanged('carla', { appliedAt: Timestamp.now() })));
    await assertFails(updateDoc(ref('carla'), { application: { status: 'unchanged', appliedBy: 'carla', appliedAt: serverTimestamp() } }));
    await assertSucceeds(updateDoc(ref('carla'), unchanged('carla')));
  });

  test('variazione da completare: la riprende solo chi l\'ha salvata o la titolare', async () => {
    await seedVisit();
    await assertSucceeds(updateDoc(ref('carla'), draft('carla')));
    const saved = await read();
    assert.equal(saved.application.status, 'draft');
    assert.equal(saved.application.draftBy, 'carla');
    assert.equal(saved.application.reason, undefined);

    // Un'altra colorista non la tocca.
    await assertFails(updateDoc(ref('dario'), modified('dario')));
    await assertFails(updateDoc(ref('dario'), unchanged('dario')));
    await assertFails(updateDoc(ref('dario'), draft('dario', { colorGrams: [30, 20] })));

    // Chi l'ha salvata la corregge, poi la titolare la completa.
    await assertSucceeds(updateDoc(ref('carla'), draft('carla', { colorGrams: [30, 20], reason: 'Serviva più prodotto' })));
    await assertSucceeds(updateDoc(ref('alice'), modified('alice', { 'application.colorGrams': [30, 20] })));

    const done = (await read()).application;
    assert.equal(done.status, 'modified');
    assert.equal(done.draftBy, 'carla', 'si è perso chi ha salvato la variazione');
    assert.ok(isTimestamp(done.draftAt), 'si è persa l\'ora della variazione');
    assert.equal(done.appliedBy, 'alice');
    assert.deepEqual(done.colorGrams, [30, 20]);

    await assertFails(updateDoc(ref('carla'), unchanged('carla')));
    await assertFails(updateDoc(ref('alice'), draft('alice')));
  });

  test('completando la variazione non si cambiano autore e ora della bozza', async () => {
    await seedVisit();
    await assertSucceeds(updateDoc(ref('carla'), draft('carla')));
    await assertFails(updateDoc(ref('carla'), modified('carla', { 'application.draftBy': 'dario' })));
    await assertFails(updateDoc(ref('carla'), modified('carla', { 'application.draftAt': Timestamp.now() })));
    // Riscrivere la mappa intera cancellerebbe la bozza: rifiutato.
    await assertFails(updateDoc(ref('carla'), {
      application: {
        status: 'modified', colorGrams: [20, 30], oxidantGrams: 75, reason: 'Serviva più prodotto',
        appliedBy: 'carla', appliedAt: serverTimestamp(),
      },
      updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(ref('carla'), modified('carla')));
  });

  test('una variazione da completare si può chiudere confermando la prevista', async () => {
    await seedVisit();
    await assertSucceeds(updateDoc(ref('carla'), draft('carla')));
    await assertSucceeds(updateDoc(ref('carla'), unchanged('carla')));
    const application = (await read()).application;
    assert.deepEqual(Object.keys(application).sort(), ['appliedAt', 'appliedBy', 'status']);
  });

  test('la bozza ha i suoi campi, a nome di chi la salva e con l\'ora del server', async () => {
    await seedVisit();
    await assertFails(updateDoc(ref('carla'), draft('carla', { colorGrams: [20, 20], oxidantGrams: 60 })));
    await assertFails(updateDoc(ref('carla'), draft('alice')));
    await assertFails(updateDoc(ref('carla'), draft('carla', { draftAt: Timestamp.now() })));
    await assertFails(updateDoc(ref('carla'), draft('carla', { reason: '' })));
    await assertFails(updateDoc(ref('carla'), draft('carla', { appliedBy: 'carla' })));
    await assertSucceeds(updateDoc(ref('carla'), draft('carla', { reason: 'Richiesta della cliente' })));
  });

  // Firebase valuta al massimo 1000 espressioni per scrittura: oltre, rifiuta anche le scritture giuste.
  // Il caso più lungo da controllare è una formula di 6 colori in cui cambia solo l'ultimo.
  const sixColors = () => ({
    colors: [
      { tone: '6.3', grams: 10 }, { tone: '6.0', grams: 20 }, { tone: '7.1', grams: 30 },
      { tone: '8.0', grams: 40 }, { tone: '5.0', grams: 50 }, { tone: '9.03', grams: 60 },
    ],
    oxidantVol: 20, oxidantGrams: 60, minutes: 35,
  });
  const lastColorChanged = { colorGrams: [10, 20, 30, 40, 50, 65], oxidantGrams: 60 };
  const lastColorChangedFields = { 'application.colorGrams': [10, 20, 30, 40, 50, 65], 'application.oxidantGrams': 60 };
  const longestReason = 'x'.repeat(300);

  test('con 6 colori la colorista salva la variazione e poi la completa', async () => {
    await seedVisit({ formula: sixColors() });
    await assertSucceeds(updateDoc(ref('carla'), draft('carla', lastColorChanged)));
    await assertSucceeds(updateDoc(ref('carla'), modified('carla', lastColorChangedFields)));
    const done = (await read()).application;
    assert.equal(done.status, 'modified');
    assert.deepEqual(done.colorGrams, lastColorChanged.colorGrams);
    assert.equal(done.draftBy, 'carla');
  });

  test('con 6 colori la titolare risalva e completa la variazione di una collega', async () => {
    await seedVisit({ formula: sixColors() });
    await assertSucceeds(updateDoc(ref('carla'), draft('carla', { ...lastColorChanged, reason: longestReason })));
    await assertSucceeds(updateDoc(ref('alice'), draft('alice', { ...lastColorChanged, reason: longestReason })));
    await assertSucceeds(updateDoc(ref('alice'), modified('alice', { ...lastColorChangedFields, 'application.reason': longestReason })));
    const done = (await read()).application;
    assert.equal(done.status, 'modified');
    assert.equal(done.draftBy, 'alice');
    assert.equal(done.appliedBy, 'alice');
  });

  test('con 6 colori si conferma subito la variante, oppure la prevista sopra una bozza', async () => {
    await seedVisit({ formula: sixColors() });
    await assertSucceeds(updateDoc(ref('dario'), modified('dario', { ...lastColorChangedFields, 'application.reason': longestReason })));
    assert.equal((await read()).application.status, 'modified');

    await seedVisit({ formula: sixColors() });
    await assertSucceeds(updateDoc(ref('carla'), draft('carla', lastColorChanged)));
    await assertSucceeds(updateDoc(ref('alice'), unchanged('alice')));
    assert.equal((await read()).application.status, 'unchanged');
  });

  test('una visita vecchia senza grammi resta non confermata', async () => {
    await seedVisit({ formula: { colors: ['6.3', '6.0'], oxidantVol: 20, minutes: 35 } });
    await assertFails(updateDoc(ref('carla'), unchanged('carla')));
    await assertFails(updateDoc(ref('carla'), modified('carla')));
    await assertFails(updateDoc(ref('alice'), draft('alice')));
    // Le note si aggiungono come prima.
    await assertSucceeds(updateDoc(ref('carla'), { notes: 'Riflesso caldo', updatedAt: serverTimestamp() }));
  });

  test('una visita non nasce già confermata e chi non è del salone non registra niente', async () => {
    await seedVisit();
    await seedSalon(env, { salonId: 'salonB', owner: 'bob', staff: null, client: null });
    await assertFails(addDoc(collection(db('carla'), 'salons/salonA/clients/c1/services'), {
      type: 'colore', salonId: 'salonA', date: Timestamp.now(), formula: plan(),
      createdBy: 'carla', createdAt: serverTimestamp(),
      application: { status: 'unchanged', appliedBy: 'carla', appliedAt: serverTimestamp() },
    }));
    await assertFails(updateDoc(ref('bob'), unchanged('bob')));
    await assertFails(updateDoc(ref('bob'), draft('bob')));
    await assertFails(updateDoc(doc(env.authenticatedContext('carla').firestore(), path), unchanged('carla')));
  });
});

describe('Profilo utente', () => {
  test('ognuno legge e scrive solo il proprio profilo', async () => {
    const alice = verified(env, 'alice').firestore();
    await assertSucceeds(setDoc(doc(alice, 'users/alice'), { displayName: 'Sara', updatedAt: serverTimestamp() }));
    await assertSucceeds(getDoc(doc(alice, 'users/alice')));
    const bob = verified(env, 'bob').firestore();
    await assertFails(getDoc(doc(bob, 'users/alice')));
    await assertFails(setDoc(doc(bob, 'users/alice'), { displayName: 'Bob', updatedAt: serverTimestamp() }));
  });

  test('il profilo indica solo un salone di cui si è membri', async () => {
    await seedSalon(env);
    await assertSucceeds(setDoc(doc(verified(env, 'carla').firestore(), 'users/carla'), { displayName: 'Carla', salonId: 'salonA', updatedAt: serverTimestamp() }));
    const bob = verified(env, 'bob').firestore();
    await assertFails(setDoc(doc(bob, 'users/bob'), { displayName: 'Bob', salonId: 'salonA', updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(bob, 'users/bob'), { displayName: 'Bob', salonId: 42, updatedAt: serverTimestamp() }));
  });

  test('il salone nel profilo non può contenere un percorso', async () => {
    await seedSalon(env, { salonId: 'salonB', owner: 'bob', staff: null, client: null });
    const bob = verified(env, 'bob').firestore();
    await assertSucceeds(setDoc(doc(bob, 'users/bob'), { displayName: 'Bob', salonId: 'salonB', updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(bob, 'users/bob'), { displayName: 'Bob', salonId: 'salonB/members/bob/../..', updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(bob, 'users/bob'), { displayName: 'Bob', salonId: '', updatedAt: serverTimestamp() }));
  });

  test('il titolare cambia il modo di lavorare, con valori ammessi', async () => {
    await seedSalon(env);
    const alice = verified(env, 'alice').firestore();
    await assertSucceeds(updateDoc(doc(alice, 'salons/salonA'), { workMode: 'solo' }));
    await assertFails(updateDoc(doc(alice, 'salons/salonA'), { workMode: 'altro' }));
    await assertFails(updateDoc(doc(verified(env, 'carla').firestore(), 'salons/salonA'), { workMode: 'solo' }));
  });
});

describe('Squadra e inviti', () => {
  test('gli inviti e i tentativi li gestisce solo il server', async () => {
    await seedSalon(env);
    const db = verified(env, 'alice').firestore();
    await assertFails(getDoc(doc(db, 'invites/abc')));
    await assertFails(getDocs(query(collection(db, 'invites'), where('salonId', '==', 'salonA'))));
    await assertFails(setDoc(doc(db, 'invites/abc'), { salonId: 'salonA', jobRole: 'colorista' }));
    await assertFails(getDoc(doc(db, 'inviteAttempts/alice')));
    await assertFails(setDoc(doc(db, 'inviteAttempts/alice'), { day: '2026-12-18', count: 0 }));
  });

  test('chi è nella squadra vede la squadra; chi è fuori no', async () => {
    await seedSalon(env);
    await assertSucceeds(getDocs(collection(verified(env, 'carla').firestore(), 'salons/salonA/members')));
    await assertSucceeds(getDocs(collection(verified(env, 'alice').firestore(), 'salons/salonA/members')));
    await assertFails(getDocs(collection(verified(env, 'mallory').firestore(), 'salons/salonA/members')));
  });

  test('nessuno entra in un salone esistente scrivendo da solo la propria appartenenza', async () => {
    await seedSalon(env);
    const db = verified(env, 'mallory').firestore();
    await assertFails(setDoc(doc(db, 'salons/salonA/members/mallory'), { role: 'owner', jobRole: 'titolare', joinedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db, 'salons/salonA/members/mallory'), { role: 'member', jobRole: 'colorista', joinedAt: serverTimestamp() }));
  });

  test('chi è nella squadra non si promuove e non toglie gli altri; nemmeno il titolare dall\'app', async () => {
    await seedSalon(env);
    const carla = verified(env, 'carla').firestore();
    await assertFails(updateDoc(doc(carla, 'salons/salonA/members/carla'), { role: 'owner' }));
    await assertFails(deleteDoc(doc(carla, 'salons/salonA/members/alice')));
    const alice = verified(env, 'alice').firestore();
    await assertFails(deleteDoc(doc(alice, 'salons/salonA/members/carla')));
    await assertFails(updateDoc(doc(alice, 'salons/salonA/members/carla'), { role: 'owner' }));
  });

  test('chi è nella squadra lavora sulle clienti ma non le elimina', async () => {
    await seedSalon(env);
    const carla = verified(env, 'carla').firestore();
    await assertSucceeds(getDoc(doc(carla, 'salons/salonA/clients/c1')));
    await assertSucceeds(setDoc(doc(carla, 'salons/salonA/clients/c2'), validClient('carla')));
    await assertFails(deleteDoc(doc(carla, 'salons/salonA/clients/c1')));
  });

  test('chi è nella squadra non cambia nome e modo di lavorare del salone', async () => {
    await seedSalon(env);
    const carla = verified(env, 'carla').firestore();
    await assertFails(updateDoc(doc(carla, 'salons/salonA'), { name: 'Salone Carla' }));
  });
});
