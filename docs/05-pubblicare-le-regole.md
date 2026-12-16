# Pubblicare le regole di sicurezza dal Mac

Le regole non si copiano a mano nella console: si pubblicano dal codice, così quello che è online è sempre uguale a quello testato su GitHub.

## Preparazione (una volta sola)

1. **Node.js:** scarica la versione **LTS** da nodejs.org e installala con il file `.pkg`.
2. **GitHub Desktop:** scaricalo da desktop.github.com, accedi con il tuo account GitHub.
3. In GitHub Desktop: **File → Clone repository** → scegli `horoai-liquid-glass` → **Clone**.
   Il progetto finisce in `Documenti/GitHub/horoai-liquid-glass`.

## Ogni volta che le regole cambiano

1. In GitHub Desktop clicca **Fetch origin** e poi **Pull origin**, per avere l'ultima versione.
2. Su GitHub, nella scheda **Actions**, controlla che l'ultimo controllo "Sicurezza" sia **verde**. Se è rosso, non pubblicare.
3. Apri il **Terminale** e incolla, una riga alla volta:

```bash
cd ~/Documents/GitHub/horoai-liquid-glass/firebase
```

```bash
npm ci
```

```bash
npx firebase login
```

Si apre il browser: entra con l'account Google dell'azienda e consenti. (Serve solo la prima volta.)

```bash
npx firebase deploy --only firestore:rules,storage --project dev
```

Alla fine deve comparire **Deploy complete!**

## Controllo

Nella console Firebase, in **Firestore → Regole** e **Storage → Regole**, devono comparire le regole nuove, con in cima il commento "Regole di sicurezza di Cloud Firestore · Horo AI".
