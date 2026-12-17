# Dati e privacy (GDPR)

Horo AI tratta dati delle clienti dei saloni. Ruoli secondo il GDPR:

- **Il salone** è il *titolare del trattamento*: decide quali dati raccogliere sulle proprie clienti.
- **Horo AI (la tua azienda)** è il *responsabile del trattamento*: custodisce i dati per conto del salone. Serve un accordo scritto (DPA) con ogni salone.
- **Google (Firebase)** e il **fornitore AI** sono *sub-responsabili*: vanno elencati nell'informativa e nel DPA.

Questo documento è una base tecnica, non una consulenza legale: prima del lancio va rivisto da un professionista privacy.

## Inventario dei dati

| Dato | Di chi | Perché serve | Sensibilità | Dove sta | Va all'AI? |
| --- | --- | --- | --- | --- | --- |
| Nome e cognome | Cliente | Riconoscere la cliente | Personale | Firestore | No |
| Telefono | Cliente | Richiamare la cliente | Personale | Firestore | No |
| Tono attuale, storico formule | Cliente | Servizio colore | Tecnico | Firestore | Sì |
| Salute del capello (percentuali) | Cliente | Proposte di trattamento. Manca finché non c'è la prima analisi | Tecnico | Firestore | Sì |
| Note su cute e allergie | Cliente | Sicurezza del servizio | **Potenzialmente sanitario** | Firestore | No |
| Foto | Cliente | Storico del risultato | Personale (biometrico se viso) | Storage | No, salvo consenso esplicito |
| Consensi | Cliente | Prova del consenso (trattamento dei dati obbligatorio per creare la scheda, foto facoltativo, con data del cambio) | Personale | Firestore | No |
| Ricette del salone (nome, toni, grammi, ossidante, minuti) | Salone | Riusare le formule che funzionano | Tecnico | Firestore `salons/{id}/recipes` | Sì |
| Andamento (servizi per giorno, toni più usati, salute media) | Salone | Vedere come va il lavoro. Si calcola sul telefono dai servizi già salvati; ogni servizio porta il codice del salone (`salonId`) perché le regole possano verificare chi lo legge | Tecnico | Calcolato, non salvato | No |
| Timer di posa (etichetta tecnica, durata, inizio, pausa, cliente collegata) | Salone | Seguire le pose in corso; si cancella a posa chiusa | Tecnico | Firestore `salons/{id}/timers` | No |
| Da richiamare (sì/no) | Cliente | Ricordare al salone chi richiamare | Personale | Firestore | No |
| Email, nome | Utente (colorista) | Accesso | Personale | Authentication | No |
| Nome nel profilo, salone di appartenenza | Utente (colorista) | Mostrare chi sei e aprire il tuo salone all'avvio | Personale | Firestore `users/{uid}` | No |
| Nome del salone, modo di lavorare (da soli / squadra) | Salone | Configurare l'app per il salone | Aziendale | Firestore `salons/{id}` | No |
| Ruolo di lavoro (titolare, colorista, collaboratore) | Utente (colorista) | Adattare l'app al lavoro di ognuno | Personale | Firestore `salons/{id}/members/{uid}` | No |

Le note su allergie e cute possono rientrare tra i dati relativi alla salute (art. 9 GDPR). Vanno raccolte solo se servono alla sicurezza del servizio, con consenso, e mai inviate all'AI.

## Principi applicati

- **Minimizzazione:** si raccoglie solo ciò che serve al servizio. Niente data di nascita, indirizzo, documenti.
- **Regione:** tutti i dati restano in Unione Europea.
- **Conservazione:** clienti senza servizi da 24 mesi vengono segnalate al salone per la cancellazione.
- **Diritti delle clienti:** dalla scheda cliente il salone può esportare (PDF/JSON) e cancellare tutti i dati, foto comprese.
- **Chiusura del salone:** cancellazione completa di tutti i dati entro 30 giorni dalla richiesta.
