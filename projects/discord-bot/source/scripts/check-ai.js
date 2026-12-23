/** Sentetik tek istek; Discord'a bağlanmaz, kullanıcı geçmişini okumaz, anahtar yazdırmaz. */
const { ai } = require('../src/config');
const { createOpenAIClient } = require('../src/utils/openai-client');

(async () => {
  if (ai.provider !== 'openai' || !ai.apiKey) throw Object.assign(new Error('OpenAI not configured'), { code: 'not_configured' });
  const response = await createOpenAIClient(ai).messages.create({
    model: ai.model, max_tokens: 16, messages: [{ role: 'user', content: 'Reply only with OK.' }],
  });
  if (!response.content.some((block) => block.text?.trim())) throw Object.assign(new Error('Empty response'), { code: 'empty_response' });
  console.log(JSON.stringify({ provider: ai.provider, model: ai.model, status: 'ok', usage: response.usage }));
})().catch((err) => {
  const quota = ['insufficient_quota', 'credit_balance_exhausted', 'billing_hard_limit_reached'].includes(err.code);
  console.log(JSON.stringify({ provider: ai.provider, model: ai.model, status: quota ? 'quota_exhausted' : 'error', http: err.status, code: err.code ?? err.name }));
  process.exitCode = quota ? 2 : 1;
});
