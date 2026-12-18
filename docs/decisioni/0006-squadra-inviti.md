# 0006 · Squadra del salone: inviti con codice

Data: 2026-12-18 · Stato: proposta

## Decisione
- Le appartenenze a un salone (`salons/{id}/members/{uid}`) le scrive solo il server. Le regole del database continuano a vietare all'app ogni scrittura sui membri, tranne la propria appartenenza da titolare quando crea un salone nuovo.
- Tre funzioni chiamabili in `europe-west1`:
  - `createInvite`: solo il titolare con email confermata. Crea un codice casuale di 10 caratteri (31 simboli senza 0/O e 1/I/L, circa 49 bit). Il codice vale 48 ore e si usa una volta sola. Ogni salone ha al massimo 5 inviti aperti e 20 persone.
  - `acceptInvite`: chi ha l'email confermata e non fa parte di nessun salone entra come `member`, mai come titolare. Massimo 10 codici provati al giorno per persona: indovinare un codice è impossibile.
  - `removeMember`: solo il titolare. Non può togliere sé stesso né un altro titolare. Le schede restano al salone.
- Nel database non c'è mai il codice: il documento `invites/{impronta}` ha come nome lo SHA-256 del codice. Chi riuscisse a leggere il database non troverebbe codici utilizzabili.
- `invites` e `inviteAttempts` sono vietati all'app dalle regole (negato per default). Ci sono i test.
- Contro la corsa tra "elimina account" e "entra con il codice": la cancellazione segna il salone `closing: true` nella stessa transazione che ricontrolla la squadra; l'ingresso, in transazione, rifiuta un salone in chiusura.
- Nella squadra si vede il nome di ogni persona (`displayName` nell'appartenenza), copiato dal suo profilo dal server.

## Nuove dipendenze
Nessuna: si usano `node:crypto` e le librerie già approvate in 0004 e 0005.

## Da fare più avanti
- Passare il salone a un altro titolare.
- Uscire da un salone senza eliminare l'account.
- Permessi più fini per ruolo (chi vede cosa), oggi tutti i membri vedono tutte le clienti del salone.
