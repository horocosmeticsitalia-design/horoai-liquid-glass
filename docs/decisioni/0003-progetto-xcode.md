# 0003 · Come è fatto il progetto Xcode

Data: 2026-12-16 · Stato: accettata

## Decisione
- Progetto in `ios/HoroAI.xcodeproj` con cartelle sincronizzate: ogni file messo in `ios/HoroAI/` entra nell'app senza toccare il file di progetto.
- Nessuna dipendenza esterna in questa tappa. Firebase arriva alla tappa 4 con Swift Package Manager, versione fissata.
- Carattere di sistema (SF Pro) al posto di Inter: segue da solo la dimensione del testo scelta dall'utente ed è già nell'iPhone. Colori, misure e vetro restano quelli del design system.
- Identificativo dell'app: `com.horocosmetics.horoai`. Si può cambiare fino alla prima pubblicazione su App Store Connect.
- Solo iPhone, solo verticale, solo tema chiaro.
- Protezione dei file: `NSFileProtectionComplete` per tutta l'app (file illeggibili a telefono bloccato).
- Avvisi Swift trattati come errori, concorrenza controllata in modo completo.

## Conseguenze
- Il file `ios/Config/HoroAI.entitlements` va rivisto in ogni revisione di sicurezza.
- Il team di sviluppo Apple si sceglie in Xcode al momento dell'installazione sull'iPhone: non è salvato nel codice.
