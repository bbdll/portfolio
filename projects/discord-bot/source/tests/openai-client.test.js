const test = require('node:test');
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { createOpenAIClient } = require('../src/utils/openai-client');

const request = {
  model: 'gpt-5.4-mini', system: 'Türkçe ve kısa yaz.', max_tokens: 2048,
  messages: [{ role: 'user', content: 'Selam' }, { role: 'assistant', content: 'Merhaba' }, { role: 'user', content: 'Nasılsın' }],
};
const result = (body, status = 200) => ({ ok: status >= 200 && status < 300, status, json: async () => body });

test('Responses: geçmiş, talimat, çıktı sınırı ve saklamama ayarı; yalnızca metin alınır', async () => {
  const client = createOpenAIClient({ apiKey: 'test-key' }, async (url, options) => {
    assert.equal(url, 'https://api.openai.com/v1/responses');
    assert.equal(options.redirect, 'error');
    assert.equal(options.headers.Authorization, 'Bearer test-key');
    const body = JSON.parse(options.body);
    assert.equal(body.instructions, request.system);
    assert.deepEqual(body.input, request.messages);
    assert.equal(body.max_output_tokens, 2048);
    assert.equal(body.store, false);
    assert.deepEqual(body.reasoning, { effort: 'none' });
    assert.equal(body.tools, undefined);
    assert.ok(options.signal instanceof AbortSignal);
    return result({ status: 'completed', output: [
      { type: 'reasoning', content: [{ type: 'output_text', text: 'hidden' }] },
      { type: 'message', content: [{ type: 'output_text', text: 'İyiyim.' }] },
    ] });
  });
  assert.deepEqual((await client.messages.create(request)).content, [{ type: 'text', text: 'İyiyim.' }]);
});

test('OpenAI refusal ve içerik filtresi metin gibi gönderilmez', async () => {
  for (const body of [
    { status: 'completed', output: [{ type: 'message', content: [{ type: 'refusal', refusal: 'no' }, { type: 'output_text', text: 'partial' }] }] },
    { status: 'incomplete', incomplete_details: { reason: 'content_filter' } },
  ]) {
    const client = createOpenAIClient({ apiKey: 'test-key' }, async () => result(body));
    assert.deepEqual(await client.messages.create(request), { content: [], stop_reason: 'refusal' });
  }
});

test('HTTP ve bakiye hatalarında anahtar ve sağlayıcının ham mesajı loglanmaz', async () => {
  for (const [status, code] of [[401, 'invalid_api_key'], [429, 'credit_balance_exhausted'], [500, 'server_error']]) {
    const client = createOpenAIClient({ apiKey: 'test-key' }, async () => result({ error: { code, message: 'secret-key and private transcript' } }, status));
    await assert.rejects(client.messages.create(request), (err) => {
      assert.equal(err.status, status);
      assert.equal(err.code, code);
      assert.doesNotMatch(err.message, /secret-key|private transcript|test-key/);
      return true;
    });
  }
});

test('yarım kalmış veya başarısız yanıt başarılı sohbet olarak kaydedilemez', async () => {
  for (const body of [
    { status: 'incomplete', incomplete_details: { reason: 'max_output_tokens' } },
    { status: 'failed', error: { code: 'server_error' } },
  ]) {
    const client = createOpenAIClient({ apiKey: 'test-key' }, async () => result(body));
    await assert.rejects(client.messages.create(request));
  }
});

test('sağlayıcı seçimi anahtarları karıştırmaz ve yanlış sağlayıcıda kapanır', () => {
  const load = (overrides) => JSON.parse(execFileSync(process.execPath, ['-e', `
    const {ai}=require('./src/config');
    console.log(JSON.stringify({provider:ai.provider,model:ai.model,key:ai.apiKey}));
  `], {
    cwd: require('node:path').join(__dirname, '..'), encoding: 'utf8',
    env: { ...process.env, OPENAI_API_KEY: '', ANTHROPIC_API_KEY: '', AI_PROVIDER: '', AI_MODEL: '', ...overrides },
  }));
  assert.deepEqual(load({ OPENAI_API_KEY: 'openai-test' }), { provider: 'openai', model: 'gpt-5.4-mini', key: 'openai-test' });
  assert.deepEqual(load({ ANTHROPIC_API_KEY: 'anthropic-test' }), { provider: 'anthropic', model: 'claude-opus-5-5', key: 'anthropic-test' });
  assert.equal(load({ AI_PROVIDER: 'openai', ANTHROPIC_API_KEY: 'anthropic-test' }).key, null);
  assert.equal(load({ AI_PROVIDER: 'invalid', OPENAI_API_KEY: 'openai-test' }).key, null);
});
