# Sicurezza

## Segnalare un problema

Se trovi una vulnerabilità, non aprire una issue pubblica e non condividerla.
Scrivi in privato al responsabile del progetto, descrivendo come riprodurla.
Rispondiamo entro 3 giorni lavorativi e ti teniamo aggiornato fino alla correzione.

## Cosa fare se un segreto finisce nel codice

1. Considera il segreto compromesso: va **revocato e rigenerato subito** nella console del servizio (Firebase, Apple, fornitore AI).
2. Solo dopo si rimuove dal codice. Cancellarlo dalla storia di Git non basta: chiunque abbia scaricato il repository lo ha già.
3. Annota l'incidente in `docs/incidenti/` con data, cosa è successo e cosa è stato fatto.

## Versioni supportate

Riceve correzioni di sicurezza solo l'ultima versione pubblicata sull'App Store.
