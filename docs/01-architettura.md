# Architettura

```
 iPhone                               Google Cloud · Unione Europea
┌─────────────────────┐              ┌───────────────────────────────────────┐
│ App Horo AI (Swift) │── HTTPS ───▶ │ Firebase Authentication (chi sei)     │
│                     │              │ App Check (sei la vera app?)          │
│ Keychain: token     │── HTTPS ───▶ │ Cloud Firestore + regole (i dati)     │
│ File cifrati        │── HTTPS ───▶ │ Cloud Storage + regole (le foto)      │
│                     │── HTTPS ───▶ │ Cloud Functions ──▶ fornitore AI      │
└─────────────────────┘              │   └ chiave AI in Secret Manager       │
                                     └───────────────────────────────────────┘
```

## Le tre barriere

1. **Chi sei:** Firebase Authentication (Accedi con Apple, email con link). Ogni richiesta porta un token che scade dopo un'ora.
2. **Sei la vera app:** App Check con App Attest. Un programma scritto da un attaccante, anche con un token valido, viene rifiutato.
3. **Puoi vedere questo dato:** le regole di Firestore e Storage controllano, a ogni lettura e scrittura, che tu sia membro del salone a cui il dato appartiene e con quale ruolo.

La terza è la più importante: anche se le prime due cedessero, un utente vedrebbe solo i dati del proprio salone.

## Organizzazione dei dati

Regole complete e commentate in `firebase/firestore.rules` e `firebase/storage.rules`.

```
salons/{salonId}                     nome, impostazioni
  members/{uid}                      ruolo: owner (titolare) | colorist
  clients/{clientId}                 nome, telefono, tono, salute (radici, lunghezze, punte), consensi
    services/{serviceId}             storico servizi, formula usata, esito
  recipes/{recipeId}                 ricette salvate
  timers/{timerId}                   pose in corso
users/{uid}                          nome visualizzato
```

Foto: `salons/{salonId}/clients/{clientId}/photos/{photoId}.jpg` in Cloud Storage.

## Horo AI

L'app chiama la funzione `askHoro`. La funzione:
1. verifica token e App Check;
2. verifica che l'utente appartenga al salone e non abbia superato il limite di richieste;
3. costruisce la richiesta con soli dati tecnici (tono di partenza, tono di arrivo, percentuali di salute, bianchi);
4. chiama il fornitore AI con la chiave letta da Secret Manager;
5. restituisce una proposta che l'app mostra sempre come bozza da verificare.
