# 0004 · Libreria Firebase per iPhone e accesso

Data: 2026-12-16 · Stato: accettata

## Decisione
- Dipendenza: `firebase-ios-sdk` (Google, open source, Apache 2.0) da https://github.com/firebase/firebase-ios-sdk, **versione fissata 13.3.0** (`exactVersion`) tramite Swift Package Manager. Prodotti usati: solo `FirebaseAuth`, `FirebaseFirestore` e `FirebaseFunctions` (per chiamare Horo AI, aggiunto il 2026-12-17, vedi 0005) e `FirebaseAppCheck` (aggiunto il 2026-12-18, vedi 0007). Niente Analytics, niente Crashlytics, niente pubblicità.
- Nell'elenco delle versioni compaiono anche librerie Google di statistiche e pubblicità (GoogleAppMeasurement, Google Ads): fanno parte del pacchetto Firebase ma non entrano nell'app, perché non usiamo i prodotti che le richiedono.
- Le versioni esatte di tutte le librerie collegate sono scritte in `Package.resolved`, che sta nel repository. Un aggiornamento è una pull request a sé, con le note di rilascio lette.
- Il file `GoogleService-Info.plist` (identifica il progetto `horoai-2`, non contiene segreti) si scarica con `firebase apps:sdkconfig` e si mette in `ios/HoroAI/Resources/`. È escluso da git. Senza il file l'app non si chiude: mostra un avviso.
- Accesso solo con email e password per ora. Si entra solo con l'email confermata: anche le regole del database rifiutano chi non l'ha confermata. Dopo la conferma l'app rinnova il token, così le regole vedono la conferma subito.
- I messaggi di errore non rivelano se un'email è registrata (accesso e recupero password).
- Creazione del salone: salone, appartenenza da titolare e profilo in un'unica scrittura atomica, controllata dalle regole.
- Le schermate di test usano servizi finti, compilati solo nelle versioni di sviluppo (`#if DEBUG`): nell'app pubblicata non esistono.

## Da sapere
- Firebase Authentication salva la sessione nel Keychain con la sua impostazione (`AfterFirstUnlockThisDeviceOnly`), non con `WhenUnlockedThisDeviceOnly` chiesta dalla regola 7. Resta legata al telefono e non va nei backup. Il blocco con Face ID (prossimo passo) protegge l'apertura dell'app.
- Firestore tiene una copia locale dei dati per l'uso senza rete. È protetta dalla Data Protection `complete` dell'app.

## Alternative scartate
- Chiamare le API REST di Firebase a mano: più codice da mantenere e più occasioni di errore nella gestione dei token.
- CocoaPods: in dismissione, Swift Package Manager è lo standard.
