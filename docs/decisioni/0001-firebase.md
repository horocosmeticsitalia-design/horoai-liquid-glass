# 0001 · Firebase come backend

Data: 2026-12-16 · Stato: accettata

## Contesto
Servono accesso utenti, database sincronizzato, archivio foto e funzioni server per l'AI, con dati in Unione Europea.

## Decisione
Firebase (Authentication, Cloud Firestore, Cloud Storage, Cloud Functions, App Check), progetto in regione UE.
Scelta del titolare del progetto.

## Conseguenze
- La sicurezza dei dati dipende dalle regole Firestore e Storage: vanno scritte "tutto vietato per default" e testate a ogni modifica.
- App Check obbligatorio per impedire l'uso del backend da programmi che non sono la nostra app.
- Funzionamento offline incluso nell'SDK; la cache locale va cancellata all'uscita dall'account.
- Dipendenza da Google: il codice dell'app accede ai dati solo tramite i servizi in `Core/`, così un cambio futuro tocca un'area sola.
