import type { Env } from '../types';

export type AiProvider = 'groq' | 'workers-ai' | 'openai' | 'anthropic' | 'huggingface';

export interface AiMessage {
  role: 'user' | 'assistant' | 'system';
  content: string;
}

export interface AiOptions {
  messages: AiMessage[];
  stream?: boolean;
  maxTokens?: number;
  provider?: AiProvider;
}

export async function callAi(options: AiOptions, env: Env): Promise<Response | unknown> {
  const primary = (options.provider ?? env.AI_PROVIDER ?? 'groq') as AiProvider;
  const fallback = (env.AI_FALLBACK ?? 'workers-ai') as AiProvider;

  try {
    return await _callProvider(primary, options, env);
  } catch (err) {
    console.warn(`[AiRouter] ${primary} failed: ${err}. Falling back to ${fallback}`);
    if (fallback === primary) throw err;
    return await _callProvider(fallback, options, env);
  }
}

async function _callProvider(provider: AiProvider, opts: AiOptions, env: Env) {
  switch (provider) {
    case 'groq': {
      if (!env.GROQ_API_KEY) {
        throw new Error('GROQ_API_KEY is not configured');
      }
      const res = await fetch('https://api.groq.com/openai/v1/chat/completions', {
        method: 'POST',
        signal: AbortSignal.timeout(12_000),
        headers: {
          Authorization: `Bearer ${env.GROQ_API_KEY}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          model: env.GROQ_MODEL || 'openai/gpt-oss-20b',
          messages: opts.messages,
          stream: opts.stream ?? true,
          max_tokens: opts.maxTokens ?? 2048
        })
      });
      if (!res.ok) {
        throw new Error(`Groq HTTP ${res.status}`);
      }
      return res;
    }

    case 'workers-ai': {
      if (!env.AI) {
        throw new Error('Workers AI binding is not configured');
      }
      return env.AI.run('@cf/meta/llama-3.1-8b-instruct', {
        messages: opts.messages,
        stream: opts.stream,
        max_tokens: opts.maxTokens ?? 768
      });
    }

    case 'openai': {
      if (!env.OPENAI_API_KEY) {
        throw new Error('OPENAI_API_KEY is not configured');
      }
      const res = await fetch('https://api.openai.com/openai/v1/chat/completions', {
        method: 'POST',
        signal: AbortSignal.timeout(12_000),
        headers: {
          Authorization: `Bearer ${env.OPENAI_API_KEY}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          model: 'gpt-4o-mini',
          messages: opts.messages,
          stream: opts.stream ?? true,
          max_tokens: opts.maxTokens ?? 2048
        })
      });
      if (!res.ok) {
        throw new Error(`OpenAI HTTP ${res.status}`);
      }
      return res;
    }

    default:
      throw new Error(`Unsupported AI_PROVIDER: ${provider}`);
  }
}
