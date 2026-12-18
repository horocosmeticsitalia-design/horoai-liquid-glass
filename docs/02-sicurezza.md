# Checklist di sicurezza

Basata su OWASP MASVS (lo standard per la sicurezza delle app mobili) e sulle indicazioni di Firebase.
Prima del lancio ogni casella deve essere spuntata, con il riferimento a dove è verificata (test, file, impostazione).

## Account e accessi del team

- [ ] Verifica in due passaggi su GitHub, Apple, Google per tutte le persone del progetto
- [ ] Nella console Firebase solo le persone necessarie, con il ruolo minimo
- [x] Nessuna chiave di service account scaricata; dove serve, si usa l'identità della Cloud Function (verificato il 16/12/2026)

## Codice e repository

- [ ] Controllo automatico dei segreti attivo su ogni push (`.github/workflows/sicurezza.yml`)
- [ ] Nessun segreto nella storia del repository
- [ ] Dipendenze con versione fissata e aggiornamenti controllati (Dependabot)
- [ ] GitHub Actions fissate per hash

## Autenticazione (MASVS-AUTH)

- [x] Accesso con Apple (con nonce casuale e revoca del token quando si elimina l'account) oppure email e password con regole di robustezza. Email con link: non previsto
- [ ] Token solo nel Keychain, accessibili solo con dispositivo sbloccato e non trasferibili su altri dispositivi
- [x] Face ID / codice per riaprire l'app dopo un periodo in background (1 minuto)
- [ ] Uscita dall'account cancella token e dati locali
- [ ] Protezione dall'enumerazione delle email attiva in Firebase Authentication

## Dati sul server (MASVS-STORAGE, lato server)

- [x] Regole Firestore e Storage: tutto negato per default (`firebase/*.rules`)
- [x] Ogni percorso controlla l'appartenenza al salone
- [x] Ogni scrittura valida campi ammessi, tipi e lunghezze
- [x] Test automatici delle regole con tentativi di accesso da un altro salone, senza login e con dati malformati (`firebase/tests/`)
- [ ] App Check obbligatorio (enforcement attivo) su Firestore, Storage, Functions
- [x] Dati in regione UE (`europe-west1`)
- [ ] Backup giornalieri di Firestore attivi (Point-in-time recovery)
- [ ] Avvisi di budget e di traffico anomalo nella console Google Cloud

## Dati sul telefono (MASVS-STORAGE)

- [ ] Nessun dato personale in `UserDefaults`, log, appunti, cache delle immagini non protette
- [ ] File locali con Data Protection `complete`
- [ ] Contenuto oscurato nell'anteprima del multitasking
- [ ] Cache offline di Firestore cancellata all'uscita dall'account
- [ ] Esclusione dei file sensibili dai backup iCloud dove opportuno

## Rete (MASVS-NETWORK)

- [ ] App Transport Security attivo senza eccezioni
- [ ] Nessuna chiamata diretta a servizi esterni oltre Firebase

## Funzioni server e AI

- [ ] Ogni funzione verifica autenticazione, App Check e appartenenza al salone
- [ ] Input validati con uno schema
- [ ] Limite di richieste per utente e per salone
- [ ] Chiave del fornitore AI in Secret Manager, mai nel codice o nelle variabili d'ambiente in chiaro
- [ ] Alla AI vanno solo dati tecnici; testo libero ripulito da nomi e numeri di telefono
- [ ] Le risposte AI sono sempre presentate come proposte da verificare

## Piattaforma (MASVS-PLATFORM, MASVS-RESILIENCE)

- [ ] Nessun URL scheme o deep link che esegue azioni senza conferma
- [ ] Le foto vengono ripulite dai metadati EXIF/GPS prima del caricamento
- [ ] Rilevamento base di dispositivo compromesso (jailbreak) con avviso
- [ ] Build di rilascio senza log di debug

## Privacy (MASVS-PRIVACY)

- [ ] Consensi registrati per cliente (foto, trattamento dati)
- [x] Esportazione e cancellazione completa dei dati di una cliente (scheda cliente) e cancellazione dell'account con il salone (Profilo). Esportazione dell'intero salone: da fare
- [ ] Privacy manifest di Apple (`PrivacyInfo.xcprivacy`) compilato
- [ ] Etichette privacy dell'App Store coerenti con i dati reali
- [ ] Informativa privacy pubblicata e accordo sul trattamento dei dati con i saloni

## Prima del lancio

- [ ] Penetration test esterno su app, regole e funzioni
- [ ] Correzione di tutti i problemi gravi e medi emersi
