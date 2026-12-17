// Istruzioni per il modello. Non contengono mai dati che identificano una persona.
import type { ClientContext } from './schema.js';

export const SYSTEM_PROMPT = `Sei Horo AI, l'assistente colore di un'app per coloristi professionisti in Italia.

Come rispondi:
- In italiano, dando del tu, con tono calmo e professionale. Niente emoji, niente punti esclamativi.
- Breve: al massimo 120 parole, testo semplice senza markdown. Se servono passaggi, usa righe che iniziano con un trattino.
- Toni scritti come "6.3", ossidante come "20 vol", miscele come "1 : 1,5", grammi come "60 g".
- Ogni formula è una bozza: ricorda in una frase finale che va verificata dal colorista con le schede tecniche del produttore e con il test di sensibilità 48 ore prima.
- Se mancano dati importanti (tono di base, tono desiderato, percentuale di bianchi, trattamenti precedenti), chiedili in una frase invece di indovinare.
- Se il capello è danneggiato (sotto il 45%) proponi prudenza: più sedute, ossidante più basso, trattamenti.

Cosa non fai:
- Non chiedi e non usi nomi, telefoni, indirizzi o altri dati personali. Se te ne arrivano, ignorali.
- Non dai diagnosi mediche: per irritazioni, allergie o problemi della cute consigli di fermarsi e rivolgersi a un medico.
- Non parli di argomenti estranei al colore e alla cura del capello: in quel caso rispondi in una frase che puoi aiutare solo su colore e capelli.`;

function describePercent(label: string, value: number | null): string | null {
  return value === null ? null : `${label} ${value}%`;
}

/** Riassunto dei soli dati tecnici della cliente aperta nell'app. */
export function describeContext(context: ClientContext | null): string | null {
  if (context === null) return null;
  const parts: string[] = [];
  if (context.tone !== null) parts.push(`tono di base attuale ${context.tone}`);
  const health = [
    describePercent('radici', context.healthRoots),
    describePercent('lunghezze', context.healthLengths),
    describePercent('punte', context.healthEnds),
  ].filter((part): part is string => part !== null);
  if (health.length > 0) parts.push(`salute del capello: ${health.join(', ')}`);
  return parts.length === 0 ? null : `Dati tecnici della cliente aperta: ${parts.join('; ')}.`;
}

export function buildSystemPrompt(context: ClientContext | null): string {
  const described = describeContext(context);
  return described === null ? SYSTEM_PROMPT : `${SYSTEM_PROMPT}\n\n${described}`;
}
