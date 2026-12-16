# Regole del progetto Horo AI

Queste regole valgono per chiunque scriva codice in questo repository: persone, Claude, Codex o altri assistenti.
Se una richiesta va contro una regola di sicurezza, fermati e spiega perché invece di eseguirla.

## Cos'è

Horo AI è un'app iPhone per coloristi e saloni: schede clienti, salute del capello, formule colore, timer di posa e un assistente AI.
Tratta dati personali di clienti terzi (nomi, telefoni, foto, note sulla cute). Va trattata come un'app che custodisce dati sensibili.

## Tecnologie

| Parte | Scelta |
| --- | --- |
| App | Swift 6, SwiftUI, iOS 26 come minimo, Liquid Glass di sistema (`glassEffect`) |
| Architettura app | MVVM leggera con `@Observable`, Swift Concurrency (`async/await`), nessun singleton globale mutabile |
| Progetto Firebase | Sviluppo: `horo-ai-v2` (nome "Horo AI dev"). Produzione: da creare prima di TestFlight |
| Backend | Firebase: Authentication, Cloud Firestore, Cloud Storage, Cloud Functions (TypeScript), App Check |
| Regione dati | Unione Europea: `europe-west1` (Belgio) per Firestore, Storage e Functions. Mai fuori UE |
| AI | Solo tramite Cloud Function. L'app non chiama mai un fornitore AI direttamente |
| Design | Design system "Horo AI": colori, caratteri, misure in `docs/design/` |

Ogni nuova dipendenza esterna va approvata e annotata in `docs/decisioni/`. Meno dipendenze, meno superficie di attacco.

## Struttura delle cartelle

```
ios/                  App iPhone (progetto Xcode)
  HoroAI/
    App/              Avvio app, navigazione principale
    Features/         Una cartella per funzione: Oggi, Clienti, SchedaCliente, CreaFormula, Timer, Andamento, Profilo, HoroAI
    Core/             Modelli, servizi (Auth, Database, Storage, AI), sicurezza, utilità
    DesignSystem/     Colori, caratteri, componenti in vetro riusabili
    Resources/        Asset, localizzazioni (it)
  HoroAITests/        Test unitari
  HoroAIUITests/      Test dell'interfaccia
firebase/
  firestore.rules     Regole di sicurezza del database (la vera protezione dei dati)
  storage.rules       Regole di sicurezza dei file (foto)
  functions/          Codice server (TypeScript)
  tests/              Test delle regole di sicurezza con l'emulatore
docs/                 Documentazione, decisioni, checklist di sicurezza
.github/              Controlli automatici (CI) e modelli
```

## Regole di sicurezza (non negoziabili)

1. **Nessun segreto nel codice.** Nessuna chiave API, password, token, certificato, file `service-account`. I segreti dei server stanno in Google Secret Manager e si leggono solo dalle Cloud Functions. Se ne trovi uno nel codice, fermati e avvisa.
2. **Il server decide chi vede cosa.** Ogni dato appartiene a un salone (`salons/{salonId}/...`). Le regole Firestore e Storage verificano che l'utente sia membro di quel salone. L'app non è una barriera di sicurezza: un attaccante può scrivere un client tutto suo.
3. **Negato per default.** Le regole partono da "tutto vietato" e aprono solo ciò che serve, campo per campo. Ogni regola nuova ha un test in `firebase/tests/` che prova sia l'accesso consentito sia quello negato.
4. **Validazione lato server.** Le regole controllano tipi, lunghezze e campi ammessi di ogni scrittura. Le Cloud Functions validano ogni input con uno schema.
5. **App Check obbligatorio** su Firestore, Storage e Functions in produzione (App Attest su iPhone).
6. **AI con dati minimi.** Alla Cloud Function AI si mandano solo dati tecnici (toni, percentuali, servizio). Mai nome, telefono, foto del viso o note libere della cliente, salvo consenso esplicito e documentato. Limite di richieste per utente.
7. **Dati sul telefono.** Credenziali e token solo nel Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`). File locali con Data Protection `complete`. Niente dati personali in `UserDefaults`, nei log, negli screenshot del multitasking (oscurare quando l'app va in background).
8. **Rete.** Solo HTTPS (App Transport Security attivo, nessuna eccezione).
9. **Log.** Mai stampare dati personali, token o contenuti delle clienti. Usare `Logger` con `privacy: .private` per tutto ciò che è variabile.
10. **Foto.** Consenso registrato per cliente prima di caricare una foto. Rimuovere i metadati EXIF/GPS prima del caricamento. Accesso alle foto solo tramite regole Storage del salone.
11. **GDPR.** Ogni dato ha uno scopo documentato in `docs/03-dati-e-privacy.md`. Deve sempre essere possibile esportare e cancellare tutti i dati di una cliente e di un salone.
12. **Dipendenze.** Versioni fissate. Niente pacchetti abbandonati o sconosciuti. Le GitHub Actions sono fissate per hash.

## Come si lavora

- Un ramo per ogni modifica (`feature/...`, `fix/...`), poi pull request verso `main`. Su `main` si scrive direttamente solo per la configurazione iniziale.
- Ogni pull request: descrizione chiara, checklist di sicurezza compilata, controlli automatici verdi.
- Le modifiche a `firebase/firestore.rules`, `firebase/storage.rules`, `firebase/functions/`, `ios/HoroAI/Core/Security/` e all'autenticazione richiedono una revisione di sicurezza dedicata prima dell'unione.
- Commit piccoli, messaggi in italiano, al presente: "Aggiunge la scheda cliente".

## Stile del codice

- Nomi di tipi, funzioni e variabili in inglese; testi visibili all'utente in italiano, nel file di localizzazione.
- Testi dell'interfaccia: "tu" informale, niente emoji, niente punti esclamativi. Toni scritti come "6.3", ossidante come "20 vol".
- Accessibilità: ogni controllo ha un'etichetta VoiceOver, aree di tocco di almeno 44 pt, Dynamic Type supportato, contrasto almeno 4,5:1, rispetto di "Riduci movimento" e "Riduci trasparenza".
- Niente tema scuro (scelta del design system).
- Nessun `force unwrap` (`!`) e nessun `try!` fuori dai test.
