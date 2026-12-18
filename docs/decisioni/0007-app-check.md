# 0007 · App Check con App Attest

Data: 2026-12-18 · Stato: accettata

## Decisione
- Aggiungiamo il prodotto `FirebaseAppCheck` dello stesso pacchetto `firebase-ios-sdk` 13.3.0 già approvato (0004). Nessuna nuova libreria esterna.
- Sul telefono l'app usa **App Attest** di Apple: ogni richiesta a Firestore e alle Functions porta un gettone che dimostra che viene dalla nostra app firmata, su un iPhone vero. Un programma scritto da un attaccante con le stesse chiavi pubbliche di Firebase viene rifiutato.
- Permesso `com.apple.developer.devicecheck.appattest-environment`: `production` in tutte le versioni, anche in quelle di sviluppo, in un solo file `Config/HoroAI.entitlements`. Il 18/12/2026 abbiamo provato `development` nelle versioni di sviluppo: Firebase rifiutava ogni attestazione (errore 403 "App attestation failed"). Apple permette l'ambiente `production` anche nelle app firmate per lo sviluppo.
- Nel simulatore, solo con `#if DEBUG`, si usa il fornitore di prova di Firebase. Il suo codice di prova si registra in console a mano, non si scrive mai nel repository o in chat, e si cancella quando non serve più. Nella versione pubblicata il fornitore di prova non esiste.

## Ordine di attivazione
1. Si pubblica l'app con App Check e si registra App Attest in console (Team ID 65MRQ789NU).
2. Si guarda nelle metriche di App Check che quasi tutte le richieste siano verificate.
3. Solo dopo si attiva l'obbligo: `enforceAppCheck` nelle Functions anche su `horoai-2`, e l'obbligo per Firestore e Storage in console. Prima di questo passo App Check non protegge ancora nulla: misura soltanto.

## Alternative scartate
- DeviceCheck: più vecchio, non lega il gettone all'app firmata come App Attest.
- Nessun App Check: chiunque con la configurazione pubblica di Firebase potrebbe provare a chiamare le Functions, comprese quelle che costano (Horo AI).
