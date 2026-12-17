# 0005 · Server di Horo AI (Cloud Function e Claude)

Data: 2026-12-17 · Stato: proposta

## Decisione
- L'assistente gira in una Cloud Function chiamabile, `askHoroAI`, in `europe-west1`, scritta in TypeScript (`firebase/functions/`). L'app non contiene chiavi AI e non chiama mai il fornitore.
- Fornitore: Anthropic, modello `claude-opus-5-5` con impegno basso (risposte brevi, costo contenuto) e modello di riserva automatico lato Anthropic (`fallbacks: "default"`) se Opus non è disponibile.
- La chiave `ANTHROPIC_API_KEY` sta in Google Secret Manager. La inserisce il titolare dal proprio Mac; nessun assistente la vede.
- Ogni richiesta: accesso con email confermata, appartenenza al salone verificata sul database, input controllato da uno schema scritto a mano (campi ammessi, lunghezze, toni, percentuali; rifiuto di email e telefoni), limite di 30 domande al giorno per persona con un contatore che solo il server scrive.
- App Check obbligatorio su tutti i progetti tranne `horoai-2` (sviluppo) e gli emulatori.
- Limiti di costo: al massimo 5 istanze, 60 secondi per richiesta.

## Nuove dipendenze (versioni fissate)
- `firebase-functions` 7.4.1 e `firebase-admin` 14.7.0 (Google, open source): il modo standard di scrivere funzioni Firebase.
- `@anthropic-ai/sdk` 1.22.0 (Anthropic, open source): client ufficiale, gestisce errori, tentativi e tempi di attesa.
- Solo per lo sviluppo: `typescript` 5.9.3, `@types/node` 22.20.8.
- Nessuna libreria di validazione: lo schema è piccolo e scritto a mano, così c'è un pacchetto in meno da sorvegliare.

## Da sapere
- Anthropic elabora le richieste fuori dall'UE (oggi non esiste un'opzione solo UE). Per questo all'AI arrivano solo dati tecnici: vedi `docs/03-dati-e-privacy.md`.
- Serve il piano Blaze sul progetto Firebase (funzioni e Secret Manager).
- Costo indicativo: 2-3 centesimi a domanda, al massimo circa 0,75 euro al giorno per colorista con il limite di 30.

## Alternative scartate
- Chiamare Anthropic dall'app: la chiave finirebbe sul telefono, chiunque potrebbe estrarla.
- Salvare le conversazioni sul server: più dati da proteggere senza un vantaggio oggi.
