# Il percorso, passo per passo

Ogni tappa si chiude solo quando tutte le sue caselle sono spuntate.
Accanto a ogni passo c'è chi lo fa: **Tu** (il titolare del progetto), **Claude**, **Codex**.

## Tappa 0 · Account e protezioni (Tu) ✅

Prima di scrivere codice si mettono in sicurezza gli account. Se un hacker entra in uno di questi, entra in tutto.

- [x] **GitHub:** verifica in due passaggi attiva (Settings → Password and authentication → Two-factor authentication). Meglio con una passkey o un'app di autenticazione, non con gli SMS.
- [x] **Apple ID dello sviluppatore:** verifica in due passaggi attiva (di solito lo è già).
- [x] **Account Google che userai per Firebase:** verifica in due passaggi attiva (myaccount.google.com → Sicurezza). Usa un account dell'azienda, non quello personale.
- [x] **Mac:** FileVault attivo (Impostazioni di Sistema → Privacy e sicurezza → FileVault), macOS aggiornato, password di accesso.
- [x] **Xcode:** installato dall'App Store e aperto almeno una volta.
- [x] **Gestore di password** (Password di Apple va benissimo) per tutte le password del progetto.

## Tappa 1 · Archivio del codice e regole (Claude) ✅

- [x] Struttura delle cartelle
- [x] Regole per persone e assistenti AI (`AGENTS.md`)
- [x] Checklist di sicurezza, privacy e modo di lavorare (`docs/`)
- [x] Regole del database su "tutto vietato" in attesa della tappa 2
- [x] Controllo automatico che blocca segreti finiti nel codice

## Tappa 2 · Firebase e database protetto

- [x] **Tu:** progetto nuovo e vuoto `horoai-2` ("HoroAI-2"), piano Blaze, Firestore e Storage in `europe-west1`
- [x] **Tu:** vecchia chiave Anthropic revocata
- [x] **Tu:** vecchio progetto `horo-ai-v2` eliminato
- [x] **Claude:** modello dei dati e regole di sicurezza "ogni salone vede solo i suoi dati"
- [x] **Claude:** 45 test automatici che provano ad attaccare le regole (girano a ogni modifica su GitHub)
- [x] Regole pubblicate su `horoai-2` (16/12/2026)
- [x] **Tu:** conto di fatturazione a pagamento collegato (il credito di prova scade il 6/1/2027)

## Tappa 3 · Scheletro dell'app

- [x] Progetto Xcode in `ios/`, iOS 26, Swift 6
- [x] Design system Horo AI in codice (colori, caratteri, vetro)
- [x] Barra delle tab e pulsante Horo AI
- [x] Prima installazione sul tuo iPhone

## Tappa 4 · Accesso

- [x] Firebase Authentication: solo email e password, protezione dall'enumerazione delle email, regole della password (almeno 8 caratteri, minuscola e numero)
- [x] App iPhone registrata in HoroAI-2 (file `GoogleService-Info.plist` solo sul Mac, mai su GitHub)
- [x] Schermate di accesso: Avvio, Benvenuto, Accedi, Crea account, Conferma email, Recupera l'accesso
- [x] Configura il salone (passo 1): crea salone e titolare in un'unica scrittura
- [ ] Accedi con Apple
- [x] Face ID per riaprire l'app (all'apertura e dopo un minuto fuori dall'app; senza codice sull'iPhone l'app resta bloccata)
- [ ] Invito dei collaboratori
- [x] Cancellazione dell'account ed esportazione dei dati

## Tappa 5 · Schermate

- [x] Oggi (identica alla Home approvata): Clienti di oggi a pagine con la salute del capello, In posa ora compatta con Tutti i timer, La tua settimana, Horo AI sta imparando, Le tue ricette; nella scheda cliente Servizio, Formula, Chiedi
- [ ] Clienti e scheda cliente (elenco, ricerca, filtri, da richiamare, nuovo cliente con consensi, scheda con salute e storico)
- [x] Crea formula (cliente, tono di arrivo, proposta di partenza con regole fisse, salvataggio nella scheda) e Le tue ricette in Oggi
- [x] Timer di posa (In posa ora in Oggi, Servizio libero, Avvia posa dalla proposta, pausa, +5 min, notifiche locali senza nome della cliente)
- [x] Andamento (servizi della settimana e del mese, clienti servite, salute media, toni più usati; lettura dei servizi di tutto il salone protetta dalle regole)
- [x] Profilo (tu e il tuo salone, Stile appreso, accessibilità che segue l'iPhone, Privacy e dati, uscita con conferma)

## Tappa 6 · Horo AI

- [x] Funzione server con chiave segreta in Secret Manager
- [x] Limiti di utilizzo per utente
- [x] Invio di soli dati tecnici, mai dati personali

## Tappa 7 · Prova sul campo

- [ ] TestFlight con 3–5 coloristi
- [ ] Correzioni

## Tappa 8 · Sicurezza prima del lancio

- [ ] Checklist `docs/02-sicurezza.md` tutta spuntata
- [ ] Test di sicurezza esterno (penetration test)
- [ ] Informativa privacy e nomina responsabile del trattamento

## Tappa 9 · App Store

- [ ] Scheda App Store, etichette privacy di Apple
- [ ] Invio a revisione
