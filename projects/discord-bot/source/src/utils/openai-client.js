/** Responses API'yi mevcut sohbet akışının metin/refusal biçimine çevirir. */
function createOpenAIClient({ apiKey, reasoningEffort = 'none' }, fetchImpl = globalThis.fetch) {
  return {
    messages: {
      async create({ model, system, messages, max_tokens }) {
        const response = await fetchImpl('https://api.openai.com/v1/responses', {
          method: 'POST',
          redirect: 'error',
          signal: AbortSignal.timeout(60_000),
          headers: { Authorization: `Bearer ${apiKey}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            model,
            instructions: system,
            input: messages.map(({ role, content }) => ({ role, content })),
            max_output_tokens: max_tokens,
            reasoning: { effort: reasoningEffort },
            store: false,
          }),
        });
        const body = await response.json().catch(() => ({}));
        if (!response.ok || body.status === 'failed' || body.error) {
          // Sağlayıcının ham hata mesajı anahtar veya kullanıcı metni içerebilir; loglara taşıma.
          const code = body.error?.code;
          const safeCode = typeof code === 'string' && /^[a-z_]{1,64}$/.test(code) ? code : 'openai_error';
          throw Object.assign(new Error(`OpenAI request failed (${response.status}, ${safeCode})`), {
            status: response.status, code: safeCode,
          });
        }
        const blocks = (body.output ?? []).filter((item) => item.type === 'message').flatMap((item) => item.content ?? []);
        if (blocks.some((block) => block.type === 'refusal') || body.incomplete_details?.reason === 'content_filter') {
          return { content: [], stop_reason: 'refusal' };
        }
        if (body.status !== 'completed') {
          throw Object.assign(new Error('OpenAI response incomplete'), { code: 'incomplete_response' });
        }
        return {
          content: blocks.filter((block) => block.type === 'output_text' && typeof block.text === 'string')
            .map((block) => ({ type: 'text', text: block.text })),
          stop_reason: 'end_turn',
          usage: body.usage,
        };
      },
    },
  };
}

module.exports = { createOpenAIClient };
