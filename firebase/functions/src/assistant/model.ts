// Chiamata a Claude. La chiave arriva da Secret Manager e non lascia mai il server.
import Anthropic from '@anthropic-ai/sdk';
import type { Turn } from './schema.js';

export const MODEL = 'claude-opus-5-5';

export interface ModelInput {
  system: string;
  turns: Turn[];
}

export type ModelOutput =
  | { kind: 'reply'; text: string; inputTokens: number; outputTokens: number; model: string; stopReason: string }
  | { kind: 'refusal' };

export type AskModel = (input: ModelInput) => Promise<ModelOutput>;

/** Errore del fornitore AI già tradotto in una categoria che possiamo mostrare. */
export class ModelUnavailableError extends Error {
  constructor(readonly category: 'busy' | 'configuration' | 'other') {
    super(`Fornitore AI non disponibile: ${category}`);
    this.name = 'ModelUnavailableError';
  }
}

export function createAnthropicModel(apiKey: string): AskModel {
  const client = new Anthropic({ apiKey, timeout: 50_000, maxRetries: 1 });
  return async ({ system, turns }) => {
    let response;
    try {
      response = await client.beta.messages.create({
        model: MODEL,
        max_tokens: 4000,
        system,
        messages: turns.map((turn) => ({ role: turn.role, content: turn.text })),
        output_config: { effort: 'low' },
        // Se Opus 5.5 non è disponibile, Anthropic risponde con il modello di riserva consigliato.
        betas: ['server-side-fallback-2026-07-01'],
        fallbacks: 'default',
      });
    } catch (error) {
      if (error instanceof Anthropic.AuthenticationError || error instanceof Anthropic.PermissionDeniedError) {
        throw new ModelUnavailableError('configuration');
      }
      if (error instanceof Anthropic.RateLimitError || error instanceof Anthropic.InternalServerError
        || error instanceof Anthropic.APIConnectionError) {
        throw new ModelUnavailableError('busy');
      }
      throw new ModelUnavailableError('other');
    }
    if (response.stop_reason === 'refusal') return { kind: 'refusal' };
    const text = response.content
      .flatMap((block) => (block.type === 'text' ? [block.text] : []))
      .join('\n')
      .trim();
    if (text.length === 0) throw new ModelUnavailableError('other');
    return {
      kind: 'reply',
      text,
      inputTokens: response.usage.input_tokens,
      outputTokens: response.usage.output_tokens,
      model: response.model,
      stopReason: response.stop_reason ?? 'unknown',
    };
  };
}
