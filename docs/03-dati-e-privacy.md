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
| Formula applicata (stato: applicata come prevista, modificata o da completare; grammi usati; motivo della variazione; chi l'ha registrata e quando) | Cliente / lavoro del salone | Sapere cosa è stato usato davvero rispetto alla formula prevista, che resta com'era. Chi e quando li scrive il server | Tecnico. Il motivo è testo libero: solo tecnico, senza nomi o dati sulla salute | Firestore, nel servizio (`salons/{id}/clients/{id}/services/{id}`, campo `application`) | No |
| Salute del capello (percentuali) | Cliente | Proposte di trattamento. Manca finché non c'è la prima analisi | Tecnico | Firestore | Sì |
| Note su cute e allergie | Cliente | Sicurezza del servizio | **Potenzialmente sanitario** | Firestore | No |
| Foto | Cliente | Storico del risultato | Personale (biometrico se viso) | Storage | No, salvo consenso esplicito |
| Consensi | Cliente | Prova del consenso (trattamento dei dati obbligatorio per creare la scheda, foto facoltativo, con data del cambio) | Personale | Firestore | No |
| Ricette del salone (nome, toni, grammi, ossidante, minuti) | Salone | Riusare le formule che funzionano | Tecnico | Firestore `salons/{id}/recipes` | Sì |
| Andamento (servizi per giorno, toni più usati, salute media) | Salone | Vedere come va il lavoro. Si calcola sul telefono dai servizi già salvati; ogni servizio porta il codice del salone (`salonId`) perché le regole possano verificare chi lo legge | Tecnico | Calcolato, non salvato | No |
| Timer di posa (etichetta tecnica, durata, inizio, pausa, cliente collegata) | Salone | Seguire le pose in corso; si cancella a posa chiusa | Tecnico | Firestore `salons/{id}/timers` | No |
| Da richiamare (sì/no) | Cliente | Ricordare al salone chi richiamare | Personale | Firestore | No |
| Email, nome | Utente (colorista) | Accesso | Personale | Authentication | No |
| Identificativo Apple, email (anche quella nascosta di Apple) | Utente (colorista) | Accesso con Apple. Il nome arriva solo al primo accesso e finisce nel profilo; quando si elimina l'account si revoca l'accesso con Apple | Personale | Authentication | No |
| Nome nel profilo, salone di appartenenza | Utente (colorista) | Mostrare chi sei e aprire il tuo salone all'avvio | Personale | Firestore `users/{uid}` | No |
| Nome del salone, modo di lavorare (da soli / squadra) | Salone | Configurare l'app per il salone | Aziendale | Firestore `salons/{id}` | No |
| Ruolo di lavoro (titolare, colorista, collaboratore) | Utente (colorista) | Adattare l'app al lavoro di ognuno | Personale | Firestore `salons/{id}/members/{uid}` | No |
| Nome nella squadra | Utente (colorista) | Far vedere alla squadra chi lavora nel salone. Lo copia il server dal profilo quando si entra o si invita | Personale | Firestore `salons/{id}/members/{uid}` | No |
| Inviti (impronta del codice, salone, ruolo, scadenza) | Salone | Far entrare una persona nella squadra. Il codice vero non viene salvato; l'invito si cancella quando viene usato o, scaduto, al successivo invito | Tecnico | Firestore `invites/{impronta}`, solo server | No |
| Tentativi di codice del giorno | Utente (colorista) | Bloccare chi prova a indovinare i codici (10 al giorno) | Tecnico | Firestore `inviteAttempts/{uid}`, solo server | No |
| Domande a Horo AI e risposte | Utente (colorista) | Consigli su formule e trattamenti. La conversazione vive solo sul telefono finché Horo AI è aperto: il server non la salva | Tecnico (il colorista non deve scriverci dati personali) | Non salvate | Sì, è la domanda stessa |
| Contatore delle domande di oggi | Utente (colorista) | Limite di 30 domande al giorno. Lo legge e lo scrive solo il server | Tecnico | Firestore `aiUsage/{uid}` | No |

Le note su allergie e cute possono rientrare tra i dati relativi alla salute (art. 9 GDPR). Vanno raccolte solo se servono alla sicurezza del servizio, con consenso, e mai inviate all'AI.

## Principi applicati

- **Minimizzazione:** si raccoglie solo ciò che serve al servizio. Niente data di nascita, indirizzo, documenti.
- **Regione:** tutti i dati restano in Unione Europea.
- **Conservazione:** clienti senza servizi da 24 mesi vengono segnalate al salone per la cancellazione.
- **Diritti delle clienti:** dalla scheda cliente il titolare può esportare i dati (file JSON creato sul telefono e condiviso, nessuna copia salvata) e cancellarli. La cancellazione la fa il server (`deleteClient`, in Belgio): scheda, servizi, timer e foto, tutto insieme. Solo il titolare del salone può farlo. Per ogni visita l'esportazione contiene anche com'è stata applicata la formula: stato, motivo e date, senza grammi e senza i codici della squadra. La formula applicata sta dentro la visita e si cancella con lei.
- **Cancellazione dell'account:** dal Profilo, con password e doppia conferma. Il server (`deleteAccount`) chiede un accesso degli ultimi 5 minuti, cancella il salone di cui sei titolare (clienti, servizi, timer, foto), il tuo profilo, il contatore di Horo AI e l'account. Se nel salone ci sono altri collaboratori, l'eliminazione si ferma e non cancella niente.
- **Chiusura del salone:** cancellazione completa di tutti i dati entro 30 giorni dalla richiesta.

## Horo AI (assistente)

- L'app non parla mai direttamente con il fornitore AI: manda la domanda alla funzione `askHoroAI` in Belgio (`europe-west1`), che controlla chi sei, il salone e il limite di 30 domande al giorno, poi chiede ad Anthropic (modello Claude Opus 5.5).
- Arrivano all'AI solo: la domanda del colorista, le ultime domande e risposte della stessa conversazione, e della cliente aperta il tono di base e le percentuali di salute. Mai nome, telefono, note, foto o codici della cliente.
- La funzione rifiuta le domande che contengono un'email o un numero di telefono. Il colorista viene avvisato di non scrivere nomi.
- Nei log del server finiscono solo numeri tecnici (modello usato, token): mai la domanda, la risposta o chi l'ha fatta.
- **Regione dell'elaborazione AI:** i dati restano in UE in Firebase, ma Anthropic elabora la richiesta sui propri server (elaborazione globale, oggi non esiste un'opzione solo UE). È un trasferimento extra UE: va coperto dal DPA con Anthropic (clausole contrattuali standard) ed elencato nell'informativa. Da verificare con il consulente privacy prima del lancio, insieme ai tempi di conservazione di Anthropic.
- Se Claude Opus 5.5 non è disponibile, Anthropic risponde con il suo modello di riserva consigliato (stesse regole sui dati).
