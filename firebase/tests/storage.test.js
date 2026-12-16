// Test delle regole Storage: foto delle clienti.
import { after, before, beforeEach, describe, test } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { deleteObject, getBytes, ref, uploadBytes } from 'firebase/storage';
import { createEnv, seedSalon, verified } from './helpers.js';

let env;
const PHOTO = 'salons/salonA/clients/c1/photos/a1b2c3d4e5f6g7h8.jpg';
const jpeg = (size = 1024) => new Uint8Array(size);
const asJpeg = { contentType: 'image/jpeg' };

before(async () => { env = await createEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
});

async function seedPhoto() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await uploadBytes(ref(ctx.storage(), PHOTO), jpeg(), asJpeg);
  });
}

describe('Foto delle clienti', () => {
  test('una colorista carica una foto se la cliente ha dato il consenso', async () => {
    await seedSalon(env);
    const storage = verified(env, 'carla').storage();
    await assertSucceeds(uploadBytes(ref(storage, PHOTO), jpeg(), asJpeg));
  });

  test('senza consenso foto il caricamento è rifiutato', async () => {
    await seedSalon(env, { photos: false });
    const storage = verified(env, 'carla').storage();
    await assertFails(uploadBytes(ref(storage, PHOTO), jpeg(), asJpeg));
  });

  test('rifiuta file troppo grandi, di tipo diverso o con nomi non previsti', async () => {
    await seedSalon(env);
    const storage = verified(env, 'carla').storage();
    await assertFails(uploadBytes(ref(storage, PHOTO), jpeg(9 * 1024 * 1024), asJpeg));
    await assertFails(uploadBytes(ref(storage, PHOTO), jpeg(), { contentType: 'text/html' }));
    await assertFails(uploadBytes(ref(storage, 'salons/salonA/clients/c1/photos/../../x.jpg'), jpeg(), asJpeg));
    await assertFails(uploadBytes(ref(storage, 'salons/salonA/clients/c1/photos/a.jpg'), jpeg(), asJpeg));
  });

  test('un estraneo non vede, non carica e non cancella foto', async () => {
    await seedSalon(env);
    await seedPhoto();
    const storage = verified(env, 'bob').storage();
    await assertFails(getBytes(ref(storage, PHOTO)));
    await assertFails(uploadBytes(ref(storage, 'salons/salonA/clients/c1/photos/zzzzzzzzzzzzzzzz.jpg'), jpeg(), asJpeg));
    await assertFails(deleteObject(ref(storage, PHOTO)));
  });

  test('chi non ha fatto l\'accesso non vede le foto', async () => {
    await seedSalon(env);
    await seedPhoto();
    await assertFails(getBytes(ref(env.unauthenticatedContext().storage(), PHOTO)));
  });

  test('una foto non si sovrascrive e la cancella solo il titolare', async () => {
    await seedSalon(env);
    await seedPhoto();
    await assertFails(uploadBytes(ref(verified(env, 'carla').storage(), PHOTO), jpeg(), asJpeg));
    await assertFails(deleteObject(ref(verified(env, 'carla').storage(), PHOTO)));
    await assertSucceeds(deleteObject(ref(verified(env, 'alice').storage(), PHOTO)));
  });

  test('nessun file fuori dalla cartella delle foto', async () => {
    await seedSalon(env);
    const storage = verified(env, 'alice').storage();
    await assertFails(uploadBytes(ref(storage, 'pubblico/index.html'), jpeg(), { contentType: 'text/html' }));
    await assertFails(uploadBytes(ref(storage, 'salons/salonA/backup.jpg'), jpeg(), asJpeg));
  });
});
