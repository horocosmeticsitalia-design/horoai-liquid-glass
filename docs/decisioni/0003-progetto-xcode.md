# 0003 · Come è fatto il progetto Xcode

Data: 2026-12-16 · Stato: accettata

## Decisione
- Progetto in `ios/HoroAI.xcodeproj` con cartelle sincronizzate: ogni file messo in `ios/HoroAI/` entra nell'app senza toccare il file di progetto.
- Nessuna dipendenza esterna in questa tappa. Firebase arriva alla tappa 4 con Swift Package Manager, versione fissata.
- Caratteri Inter (testo) e Inter Tight (titoli e numeri), come deciso dal titolare l'11/12. Sono inclusi nell'app in `Resources/Fonts`, con licenza SIL Open Font License (file `*-OFL.txt`), presi da github.com/google/fonts e ridotti ai pesi usati. Seguono la dimensione del testo scelta dall'utente (Dynamic Type).
- Identificativo dell'app: `com.horocosmetics.horoai`. Si può cambiare fino alla prima pubblicazione su App Store Connect.
- Solo iPhone, solo verticale, solo tema chiaro.
- Protezione dei file: `NSFileProtectionComplete` per tutta l'app (file illeggibili a telefono bloccato).
- Avvisi Swift trattati come errori, concorrenza controllata in modo completo.

## Conseguenze
- Il file `ios/Config/HoroAI.entitlements` va rivisto in ogni revisione di sicurezza.
- Il team di sviluppo Apple si sceglie in Xcode al momento dell'installazione sull'iPhone: non è salvato nel codice.

## Riferimento del design (16/12/2026)
Stile, colori e componenti dalla tela https://claude.ai/artifact/4WL8zjTaQx4zNUnKjPhSqY (token in `docs/design/tokens.json`); funzioni e schermate da tutte le 102 schermate del prototipo dell'11/12 (https://claude.ai/artifact/DptBgySUPn6uB6586L4g7P).
