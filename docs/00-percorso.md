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
- [ ] **Tu:** eliminare il vecchio progetto `horo-ai-v2` (il credito resta sul conto di fatturazione)
- [x] **Claude:** modello dei dati e regole di sicurezza "ogni salone vede solo i suoi dati"
- [x] **Claude:** 45 test automatici che provano ad attaccare le regole (girano a ogni modifica su GitHub)
- [ ] **Tu:** pubblichi le regole con i comandi in `docs/05-pubblicare-le-regole.md`
- [ ] **Tu:** il 6 gennaio 2027 scade il credito di prova: passa a un conto a pagamento prima di quella data

## Tappa 3 · Scheletro dell'app

- [ ] Progetto Xcode in `ios/`, iOS 26, Swift 6
- [ ] Design system Horo AI in codice (colori, caratteri, vetro)
- [ ] Barra delle tab e pulsante Horo AI
- [ ] Prima installazione sul tuo iPhone

## Tappa 4 · Accesso

- [ ] Accedi con Apple ed email
- [ ] Face ID per riaprire l'app
- [ ] Creazione del salone e invito dei collaboratori

## Tappa 5 · Schermate

- [ ] Oggi (identica alla Home approvata)
- [ ] Clienti e scheda cliente
- [ ] Crea formula
- [ ] Timer di posa (con notifiche)
- [ ] Andamento, Profilo

## Tappa 6 · Horo AI

- [ ] Funzione server con chiave segreta in Secret Manager
- [ ] Limiti di utilizzo per utente
- [ ] Invio di soli dati tecnici, mai dati personali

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
