# Verifiche finali della prima versione

Controlli da fare quando tutte le funzioni della prima versione di Horo AI sono pronte.
Si aggiorna alla fine di ogni fase. Si spunta una casella solo dopo la prova vera.

## Revisione complessiva

- [ ] Revisione tecnica complessiva di tutta l'app, quando le funzioni della prima versione sono complete (decisione del 19/12/2026).

## Accessibilità (su iPhone vero)

- [ ] **VoiceOver:** ogni schermata si legge nell'ordine giusto; pulsanti e quantità hanno nomi chiari (per esempio "Grammi di 6.3").
- [ ] **Testo grande:** con le dimensioni del testo al massimo nessuna scritta è tagliata o sovrapposta.
- [ ] **Contrasto:** tutto il testo si legge bene. Le pillole di stato delle visite sono già misurate dai test automatici (almeno 4,5:1).
- [ ] **Riduci trasparenza:** vetro e schede restano leggibili.
- [ ] **Riduci movimento:** niente scorrimenti animati, solo dissolvenze.
- [ ] **Tastiera:** il campo del motivo non resta sotto la tastiera e "Fine" la chiude.
- [ ] **Uso a una mano:** le azioni principali si raggiungono con il pollice.
- [ ] **Rientro dopo lo sblocco:** dopo Face ID si torna dov'eri, senza perdere quello che stavi scrivendo.

## Regole del database

- [ ] Test delle regole con l'emulatore (`npm run test:rules` nella cartella `firebase`). Girano da soli su GitHub (controllo "Sicurezza") e sul Mac: Java 21 è installato con Homebrew in una cartella a parte, quindi sul Mac il comando è `env PATH=/opt/homebrew/opt/openjdk@21/bin:$PATH npm run test:rules`. Fase 1B: 115 prove su 115 riuscite sul Mac il 19/12/2026; anche le prove del server (`npm run test:functions`): 55 su 55.
- [ ] Ogni regola nuova va provata anche nel caso più lungo da controllare (per esempio una formula di 6 colori): Firebase valuta al massimo 1000 espressioni per scrittura e, oltre, rifiuta anche le scritture giuste.
- [ ] Pubblicazione delle regole su Firebase, solo con i test verdi, seguendo `docs/05-pubblicare-le-regole.md`.

Nota: dalla versione 16 degli strumenti Firebase servirà Java 25 o più recente. Oggi si usa Java 21, come su GitHub.

## Prove sul campo

- [ ] **Due account su due iPhone** (titolare e collaboratore): una conferma o una variante registrata su un telefono compare sull'altro; il collaboratore non può completare la variazione salvata da un altro.
- [ ] **Senza rete:** una conferma o una variante registrata senza rete parte quando la rete torna; se il server la rifiuta, l'app lo dice in chiaro.

## Test automatici dell'interfaccia

- [ ] Il test "crea account, conferma email e configura il salone" si ferma sul simulatore: compare la domanda di iOS "Vuoi salvare la password?". Va gestita nel test, oppure va spento il salvataggio delle password nel simulatore.
