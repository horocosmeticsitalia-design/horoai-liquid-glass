# Come si lavora

## In parole semplici

- `main` è la versione buona. Non si modifica direttamente.
- Ogni lavoro nasce su un **ramo** (una copia separata), per esempio `feature/scheda-cliente`.
- Finito il lavoro si apre una **pull request**: la richiesta di unire il ramo a `main`.
- I **controlli automatici** girano da soli. Se diventano rossi, non si unisce.
- Qualcuno **rivede** il codice. Solo dopo si unisce.

## Chi fa cosa

| Lavoro | Chi |
| --- | --- |
| Regole di sicurezza, autenticazione, funzioni server, modello dati | Claude scrive, revisione di sicurezza prima di unire |
| Schermate e componenti dell'interfaccia | Codex o Claude |
| Revisione di ogni pull request di Codex | Claude |
| Decisioni di prodotto, prove sul telefono, account e console | Tu |

Codex e Claude leggono entrambi `AGENTS.md`, quindi seguono le stesse regole.

## Come dare un compito a Codex

Scrivi a Codex sempre in questo formato:

```
Leggi AGENTS.md.
Compito: [cosa deve fare, una sola cosa].
Lavora sul ramo feature/[nome].
Non toccare firebase/ né ios/HoroAI/Core/Security/.
Alla fine apri una pull request e compila la checklist.
```

Poi mi incolli il link della pull request e la rivedo.

## Rilasci

- Le versioni di prova vanno su TestFlight.
- Ogni versione ha un numero (1.0.0, 1.0.1 …) e una nota su cosa cambia.
- Prima di ogni versione pubblica si ripassa `docs/02-sicurezza.md`.
