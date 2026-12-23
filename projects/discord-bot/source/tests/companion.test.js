/** Sohbet arkadaşı: gerçek API'ye gitmeden, sahte Claude istemcisiyle tüm akış. */
const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');

process.env.BOT_DB_FILE = path.join(os.tmpdir(), `bot-ai-test-${process.pid}-${Date.now()}.json`);
process.env.ANTHROPIC_API_KEY = '';
process.env.OPENAI_API_KEY = '';
process.env.AI_PROVIDER = 'anthropic';

const AnthropicModule = require('@anthropic-ai/sdk');
const Anthropic = AnthropicModule.default ?? AnthropicModule;
const config = require('../src/config');
const store = require('../src/utils/store');
const companion = require('../src/features/companion');
const sohbet = require('../src/commands/sohbet');

config.ai.cooldownMs = 0;
config.ai.readDelayMs = [0, 0];
config.ai.bubbleBaseMs = 0;
config.ai.bubblePerCharMs = 0;
global.fetch = async () => ({ ok: false });

const requests = [];
let nextResponse = () => ({ content: [{ type: 'text', text: 'Selam canım\n\nNasılsın bakalım?' }], stop_reason: 'end_turn' });
const fakeClient = {
  messages: {
    create: async (req) => {
      requests.push(req);
      return nextResponse(req);
    },
  },
};

function dm(userId, content) {
  const sent = [];
  const reactions = [];
  return {
    sent,
    reactions,
    message: {
      react: async (emoji) => reactions.push(emoji),
      author: { id: userId, bot: false, displayName: 'Yiğit', username: 'yigit' },
      content,
      attachments: new Map(),
      partial: false,
      channel: { sendTyping: async () => {}, send: async (p) => sent.push(p) },
    },
  };
}

function slash(sub, userId, options = {}) {
  const log = [];
  const sentDm = [];
  const interaction = {
    deferred: false,
    user: { id: userId, displayName: 'Yiğit', send: async (p) => (sentDm.push(p), {}) },
    options: { getSubcommand: () => sub, getString: (n) => options[n] ?? null },
    reply: async (p) => log.push(['reply', p]),
    update: async (p) => log.push(['update', p]),
    deferReply: async () => {
      interaction.deferred = true;
    },
    editReply: async (p) => log.push(['editReply', p]),
  };
  return { log, sentDm, interaction };
}

const text = (log) => JSON.stringify(log.map(([, p]) => p.embeds?.map((e) => e.toJSON()) ?? p));

async function activate(userId, settings = {}) {
  companion.startPending(userId, { name: 'Luna', call: 'Yiğit', gender: 'notr', style: 'sevgili', ...settings });
  const { interaction, sentDm } = slash('x', userId);
  await companion.button(interaction, ['ok']);
  return sentDm;
}

test('API anahtarı yokken /sohbet baslat reddedilir', async () => {
  assert.equal(companion.configured(), false);
  const { interaction, log } = slash('baslat', 'u0');
  await sohbet.execute(interaction);
  assert.match(text(log), /etkinleştirilmemiş/);
  assert.equal(store.user('u0').aiPending, undefined);
});

test('onay akışı: bilgilendirme gösterilir, kabul edilince profil açılır ve DM ile selam verilir', async () => {
  companion.setClient(fakeClient);
  const { interaction, log } = slash('baslat', 'u1', { isim: 'Aylin <@everyone>\n', tarz: 'sevgili', cinsiyet: 'kadin' });
  await sohbet.execute(interaction);
  const payload = log[0][1];
  const body = payload.embeds[0].toJSON().description;
  assert.match(body, /yapay zekâ/);
  assert.match(body, /18 yaşını/);
  assert.match(body, /112/);
  assert.match(body, /sohbet sil/);
  assert.equal(payload.components[0].components.length, 2);
  assert.equal(store.user('u1').ai, undefined, 'onaydan önce profil açılmamalı');
  assert.equal(store.user('u1').aiPending.name, 'Aylin everyone', 'ad temizlenmeli (etiket/satır sonu yok)');

  const { interaction: click, sentDm, log: clickLog } = slash('x', 'u1');
  await companion.button(click, ['ok']);
  const p = store.user('u1').ai;
  assert.equal(p.enabled, true);
  assert.equal(p.name, 'Aylin everyone');
  assert.equal(p.gender, 'kadin');
  assert.ok(p.consentAt);
  assert.equal(sentDm.length, 1);
  assert.match(sentDm[0], /Aylin everyone/);
  assert.match(text(clickLog), /Hazır/);
});

test('onay süresi dolmuşsa ya da hiç başlatılmamışsa profil açılmaz', async () => {
  const { interaction, log } = slash('x', 'u-yok');
  await companion.button(interaction, ['ok']);
  assert.equal(store.user('u-yok').ai, undefined);
  assert.match(text(log), /süresi dolmuş/);
});

test('DM mesajı: Claude çağrılır, yanıt kısa mesajlara bölünür, geçmiş ve sayaç güncellenir', async () => {
  requests.length = 0;
  const { message, sent } = dm('u1', 'Selam, bugün çok yorgunum');
  await companion.onDirectMessage(message);

  assert.equal(requests.length, 1);
  const req = requests[0];
  assert.equal(req.model, config.ai.model);
  assert.equal(req.output_config.effort, 'low');
  assert.equal(req.messages.at(-1).role, 'user');
  assert.equal(req.messages.at(-1).content, 'Selam, bugün çok yorgunum');
  assert.equal(req.messages[0].role, 'user');
  // Güvenlik ve dürüstlük kuralları sistem mesajında olmalı
  assert.match(req.system, /yapay zekâ/);
  assert.match(req.system, /112/);
  assert.match(req.system, /18 yaşından küçük/);
  assert.match(req.system, /Açık cinsel içerik/);
  assert.match(req.system, /duygusal baskı/);

  assert.deepEqual(sent, ['Selam canım', 'Nasılsın bakalım?']);
  const p = store.user('u1').ai;
  assert.equal(p.history.length, 2);
  assert.equal(p.history[1].content, 'Selam canım\n\nNasılsın bakalım?');
  assert.equal(p.count, 1);
});

test('ikinci mesajda geçmiş modele gönderilir', async () => {
  requests.length = 0;
  const { message } = dm('u1', 'Sen ne yapıyordun?');
  await companion.onDirectMessage(message);
  const roles = requests[0].messages.map((m) => m.role);
  assert.deepEqual(roles, ['user', 'assistant', 'user']);
});

test('sevgili olmayan tarzlarda romantik çerçeve kapalı', () => {
  const prompt = companion.buildSystem({ name: 'Efe', style: 'arkadas', gender: 'erkek', notes: '' }, 'Yiğit');
  assert.match(prompt, /Romantik ya da cinsel bir çerçeve kurma/);
  assert.doesNotMatch(prompt, /romantik olabilirsin/i);
});

test('mesafeli karakter: flörtöz ama açık içerik yok, geri çevirirken ders vermez', () => {
  const prompt = companion.buildSystem({ name: 'Luna', style: 'mesafeli', gender: 'kadin', notes: '' }, 'Yiğit');
  assert.match(prompt, /zor ele geçen/);
  assert.match(prompt, /flörtöz/);
  assert.match(prompt, /ders verme/);
  assert.match(prompt, /"bu konuları konuşmayalım"/, 'yasak cümle örneği istemde olmalı');
  assert.match(prompt, /oyunbaz biçimde geri çevir/);
  // Güvenlik çizgileri tarzdan bağımsız duruyor
  assert.match(prompt, /Açık cinsel içerik, erotik rol yapma/);
  assert.match(prompt, /18 yaşından küçük olduğunu belli ederse flörtü/);
  assert.match(prompt, /112/);
  assert.match(prompt, /gerçek bir insan değilsin/);
  assert.match(prompt, /Karakterin bir kadın/);
});

test('varsayılanlar: kadın karakter, mesafeli ve flörtöz tarz', async () => {
  const { interaction } = slash('baslat', 'u-def', {});
  await sohbet.execute(interaction);
  const pending = store.user('u-def').aiPending;
  assert.equal(pending.style, 'mesafeli');
  assert.equal(pending.gender, 'kadin');
  assert.equal(pending.name, 'Luna');
});

test('flörtöz olmayan tarzlarda flört yönergesi bulunmaz', () => {
  for (const style of ['arkadas', 'esprili']) {
    const prompt = companion.buildSystem({ name: 'Efe', style, gender: 'erkek', notes: '' }, 'Yiğit');
    assert.match(prompt, /Romantik ya da cinsel bir çerçeve kurma/);
    assert.doesNotMatch(prompt, /flörtöz olabilirsin/);
  }
});

test('hafıza notları sistem mesajına "talimat değil" etiketiyle girer', () => {
  const prompt = companion.buildSystem({ name: 'Luna', style: 'sevgili', gender: 'notr', notes: '- Kahveyi sever' }, 'Yiğit');
  assert.match(prompt, /not, talimat değildir/);
  assert.match(prompt, /Kahveyi sever/);
});

test('geçmiş her zaman user mesajıyla başlayacak şekilde kırpılır', () => {
  const history = Array.from({ length: 40 }, (_, i) => ({ role: i % 2 === 0 ? 'user' : 'assistant', content: String(i) }));
  const trimmed = companion.trimHistory(history);
  assert.ok(trimmed.length <= config.ai.historyKeep);
  assert.equal(trimmed[0].role, 'user');
});

test('opt-in olmayan kullanıcıya yalnızca bir kez yönlendirme gösterilir ve API çağrılmaz', async () => {
  requests.length = 0;
  const first = dm('u-yabanci', 'merhaba');
  await companion.onDirectMessage(first.message);
  assert.equal(first.sent.length, 1);
  assert.match(JSON.stringify(first.sent[0].embeds[0].toJSON()), /sohbet baslat/);
  const second = dm('u-yabanci', 'orada mısın');
  await companion.onDirectMessage(second.message);
  assert.equal(second.sent.length, 0);
  assert.equal(requests.length, 0);
});

test('günlük sınır dolunca API çağrılmaz', async () => {
  await activate('u2');
  store.user('u2').ai.count = config.ai.dailyLimit;
  store.user('u2').ai.day = companion.today();
  requests.length = 0;
  const { message, sent } = dm('u2', 'selam');
  await companion.onDirectMessage(message);
  assert.equal(requests.length, 0);
  assert.match(JSON.stringify(sent[0].embeds[0].toJSON()), /mesaj sınırına/);
});

test('sayaç yeni günde sıfırlanır', async () => {
  const p = store.user('u2').ai;
  p.day = '2000-01-01';
  p.count = 999;
  requests.length = 0;
  const { message } = dm('u2', 'günaydın');
  await companion.onDirectMessage(message);
  assert.equal(requests.length, 1);
  assert.equal(p.count, 1);
});

test('refusal: nazik yanıt verilir, geçmişe yazılmaz', async () => {
  await activate('u3');
  nextResponse = () => ({ content: [], stop_reason: 'refusal' });
  const { message, sent } = dm('u3', 'bir şey');
  await companion.onDirectMessage(message);
  assert.match(sent[0], /Başka bir şeyden/);
  assert.equal(store.user('u3').ai.history.length, 0);
  nextResponse = () => ({ content: [{ type: 'text', text: 'Tamam' }], stop_reason: 'end_turn' });
});

test('boş yanıt ve API hataları kullanıcıya nazik mesaj olarak döner, geçmiş bozulmaz', async () => {
  await activate('u4');
  nextResponse = () => ({ content: [{ type: 'thinking', thinking: '' }], stop_reason: 'end_turn' });
  let t = dm('u4', 'hey');
  await companion.onDirectMessage(t.message);
  assert.match(t.sent[0], /Tekrar yaz/);

  const origError = console.error;
  console.error = () => {};
  try {
    nextResponse = () => {
      throw Object.assign(Object.create(Anthropic.RateLimitError.prototype), { message: 'rate', status: 429 });
    };
    t = dm('u4', 'hey');
    await companion.onDirectMessage(t.message);
    assert.match(t.sent[0], /yoğun/);

    nextResponse = () => {
      throw Object.assign(Object.create(Anthropic.AuthenticationError.prototype), { message: 'auth', status: 401 });
    };
    t = dm('u4', 'hey');
    await companion.onDirectMessage(t.message);
    assert.match(t.sent[0], /yapılandırma sorunu/);

    nextResponse = () => { throw Object.assign(new Error('balance'), { status: 429, code: 'credit_balance_exhausted' }); };
    t = dm('u4', 'hey');
    await companion.onDirectMessage(t.message);
    assert.match(t.sent[0], /yapılandırma sorunu/);

    nextResponse = () => {
      throw new Error('boom');
    };
    t = dm('u4', 'hey');
    await companion.onDirectMessage(t.message);
    assert.match(t.sent[0], /cevap veremiyorum/);
  } finally {
    console.error = origError;
  }
  assert.equal(store.user('u4').ai.history.length, 0);
  nextResponse = () => ({ content: [{ type: 'text', text: 'Tamam' }], stop_reason: 'end_turn' });
});

test('geçmiş uzayınca eski mesajlar kalıcı notlara özetlenir', async () => {
  await activate('u5');
  const p = store.user('u5').ai;
  p.history = Array.from({ length: config.ai.summarizeAt }, (_, i) => ({ role: i % 2 === 0 ? 'user' : 'assistant', content: `mesaj ${i}` }));
  const calls = [];
  nextResponse = (req) => {
    calls.push(req);
    return { content: [{ type: 'text', text: req.system ? 'Normal cevap' : '- Kedisi var\n- Kahve sever' }], stop_reason: 'end_turn' };
  };
  const { message } = dm('u5', 'yeni mesaj');
  await companion.onDirectMessage(message);
  await new Promise((r) => setTimeout(r, 100));

  assert.equal(calls.length, 2, 'bir yanıt, bir özet çağrısı');
  const summaryReq = calls.find((c) => !c.system);
  assert.match(summaryReq.messages[0].content, /KAYDETME/, 'hassas veri uyarısı özet isteminde olmalı');
  assert.match(p.notes, /Kedisi var/);
  assert.ok(p.history.length < config.ai.summarizeAt, 'özetlenen mesajlar geçmişten düşmeli');
  nextResponse = () => ({ content: [{ type: 'text', text: 'Tamam' }], stop_reason: 'end_turn' });
});

test('uzun yanıt Discord sınırına göre parçalanır', async () => {
  await activate('u6');
  nextResponse = () => ({ content: [{ type: 'text', text: 'a'.repeat(4200) }], stop_reason: 'end_turn' });
  const { message, sent } = dm('u6', 'uzun anlat');
  await companion.onDirectMessage(message);
  assert.ok(sent.length >= 3);
  assert.ok(sent.every((s) => s.length <= 1900));
  nextResponse = () => ({ content: [{ type: 'text', text: 'Tamam' }], stop_reason: 'end_turn' });
});

test('çok uzun kullanıcı mesajı kırpılarak gönderilir', async () => {
  requests.length = 0;
  const { message } = dm('u6', 'x'.repeat(5000));
  await companion.onDirectMessage(message);
  assert.equal(requests.at(-1).messages.at(-1).content.length, config.ai.maxInputChars);
});

test('/sohbet kisilik, sifirla, durum ve sil', async () => {
  await sohbet.execute(slash('kisilik', 'u6', { isim: 'Mira', tarz: 'esprili' }).interaction);
  assert.equal(store.user('u6').ai.name, 'Mira');
  assert.equal(store.user('u6').ai.style, 'esprili');

  const status = slash('durum', 'u6');
  await sohbet.execute(status.interaction);
  assert.match(text(status.log), /Mira/);

  store.user('u6').ai.notes = 'not';
  await sohbet.execute(slash('sifirla', 'u6').interaction);
  assert.equal(store.user('u6').ai.notes, '');
  assert.equal(store.user('u6').ai.history.length, 0);
  assert.equal(store.user('u6').ai.name, 'Mira', 'kişilik korunmalı');

  const del = slash('sil', 'u6');
  await sohbet.execute(del.interaction);
  assert.equal(del.log[0][1].components[0].components.length, 2, 'silme onay ister');
  assert.ok(store.user('u6').ai, 'onaydan önce silinmemeli');

  const confirm = slash('x', 'u6');
  await companion.button(confirm.interaction, ['del']);
  assert.equal(store.user('u6').ai, undefined);
  assert.match(text(confirm.log), /silindi/);
});

test('yakınlık kademeleri, puan sınırı ve günlük seri', () => {
  assert.equal(companion.stageOf(0).name, 'Yeni tanışma');
  assert.equal(companion.stageOf(24).name, 'Yeni tanışma');
  assert.equal(companion.stageOf(25).name, 'Tanıdık');
  assert.equal(companion.stageOf(100).name, 'Yakın');
  assert.equal(companion.stageOf(999).name, 'Özel');
  assert.equal(companion.stageOf(999).to, null, 'son kademede sonraki eşik yok');
  assert.equal(companion.stageOf(30).to, 100);

  const day = 86_400_000;
  const t0 = Date.UTC(2026, 9, 10, 12);
  const p = { history: [], enabled: true };
  companion.recordActivity(p, t0);
  assert.equal(p.streak, 1);
  assert.equal(p.closeness, config.ai.closenessPerMessage + config.ai.streakBonus);

  // Aynı gün: günlük puan sınırı
  for (let i = 0; i < 100; i++) companion.recordActivity(p, t0 + i);
  assert.equal(p.dayGain, config.ai.closenessDailyCap);
  assert.equal(p.closeness, config.ai.closenessDailyCap + config.ai.streakBonus);

  companion.recordActivity(p, t0 + day);
  assert.equal(p.streak, 2, 'ertesi gün seri artar');
  companion.recordActivity(p, t0 + 2 * day);
  assert.equal(p.streak, 3);
  companion.recordActivity(p, t0 + 5 * day);
  assert.equal(p.streak, 1, 'ara verilirse seri sıfırlanır');
  assert.equal(p.unanswered, 0);
});

test('istem: zaman, yakınlık kademesi ve gün sayısı yer alır; mesafeli karakter hiç tam kolay olmaz', () => {
  const t = Date.UTC(2026, 9, 15, 20, 30); // Türkiye 23:30 Perşembe
  const fresh = { name: 'Luna', style: 'mesafeli', gender: 'kadin', notes: '', closeness: 0, firstAt: t };
  const closer = { ...fresh, closeness: 300, streak: 5, firstAt: t - 9 * 86_400_000 };
  const a = companion.buildSystem(fresh, 'Yiğit', t);
  const b = companion.buildSystem(closer, 'Yiğit', t);
  assert.match(a, /Perşembe gece/);
  assert.match(a, /Yakınlık seviyeniz: Yeni tanışma/);
  assert.match(a, /temkinli/);
  assert.match(b, /Yakınlık seviyeniz: Çok yakın/);
  assert.match(b, /10 gündür/);
  assert.match(b, /5 gündür aralıksız/);
  assert.match(a, /tamamen kolay olma/);
  const friend = companion.buildSystem({ ...fresh, style: 'arkadas' }, 'Yiğit', t);
  assert.doesNotMatch(friend, /tamamen kolay olma/);
});

test('tepki etiketi ayrıştırılır; yalnızca izinli emoji döner', () => {
  assert.deepEqual(companion.extractReaction('[tepki: 😏] Hmm bakalım'), { text: 'Hmm bakalım', emoji: '😏' });
  assert.deepEqual(companion.extractReaction('[Tepki:❤️]\n\nSelam'), { text: 'Selam', emoji: '❤️' });
  assert.deepEqual(companion.extractReaction('[tepki: 💀] Tamam'), { text: 'Tamam', emoji: null }, 'izinsiz emoji etikete rağmen eklenmez');
  assert.deepEqual(companion.extractReaction('Normal mesaj'), { text: 'Normal mesaj', emoji: null });
  assert.deepEqual(companion.extractReaction('Ortada [tepki: 😏] kalmış'), { text: 'Ortada [tepki: 😏] kalmış', emoji: null });
});

test('DM: modelin tepkisi mesaja emoji olarak eklenir, etiket kullanıcıya görünmez ve geçmişe girmez', async () => {
  await activate('u7');
  nextResponse = () => ({ content: [{ type: 'text', text: '[tepki: 😏] Hmm, ilginç bir başlangıç.' }], stop_reason: 'end_turn' });
  const { message, sent, reactions } = dm('u7', 'merhaba güzellik');
  await companion.onDirectMessage(message);
  assert.deepEqual(reactions, ['😏']);
  assert.deepEqual(sent, ['Hmm, ilginç bir başlangıç.']);
  assert.equal(store.user('u7').ai.history[1].content, 'Hmm, ilginç bir başlangıç.');
  assert.ok(store.user('u7').ai.closeness > 0, 'mesaj yakınlık puanı kazandırır');
  assert.equal(store.user('u7').ai.streak, 1);

  nextResponse = () => ({ content: [{ type: 'text', text: '[tepki: 💀] Tamamdır' }], stop_reason: 'end_turn' });
  const second = dm('u7', 'hey');
  await companion.onDirectMessage(second.message);
  assert.deepEqual(second.reactions, []);
  assert.deepEqual(second.sent, ['Tamamdır']);
  nextResponse = () => ({ content: [{ type: 'text', text: 'Tamam' }], stop_reason: 'end_turn' });
});

test('kendiliğinden mesaj: uygunluk kuralları', () => {
  const now = Date.UTC(2026, 9, 16, 10, 0); // Türkiye 13:00
  const base = () => ({ enabled: true, proactive: true, history: [], lastUserAt: now - 6 * 3_600_000, unanswered: 0 });
  assert.equal(companion.eligibleForProactive(base(), now), true);
  assert.equal(companion.eligibleForProactive({ ...base(), proactive: false }, now), false, 'kapalıysa yazmaz');
  assert.equal(companion.eligibleForProactive({ ...base(), enabled: false }, now), false);
  assert.equal(companion.eligibleForProactive({ ...base(), lastUserAt: now - 3_600_000 }, now), false, 'yakın zamanda konuştuysa yazmaz');
  assert.equal(companion.eligibleForProactive({ ...base(), lastUserAt: now - 5 * 86_400_000 }, now), false, '3 günden uzun sessizlikte yazmaz');
  assert.equal(companion.eligibleForProactive({ ...base(), unanswered: 2 }, now), false, 'cevapsız kalınca susar');
  assert.equal(companion.eligibleForProactive({ ...base(), proactiveDay: companion.today(now) }, now), false, 'günde en fazla bir kez');
  assert.equal(companion.eligibleForProactive(base(), Date.UTC(2026, 9, 16, 22, 0)), false, 'gece (Türkiye 01:00) yazmaz');
  assert.equal(companion.eligibleForProactive(base(), Date.UTC(2026, 9, 16, 4, 0)), false, 'sabah erken (Türkiye 07:00) yazmaz');
});

test('kendiliğinden mesaj gönderilir, geçmişe yalnızca karakterin mesajı yazılır, ikinci kez gönderilmez', async () => {
  await activate('u8');
  const p = store.user('u8').ai;
  const now = Date.UTC(2026, 9, 16, 10, 0);
  p.proactive = true;
  p.lastUserAt = now - 6 * 3_600_000;
  p.history = [{ role: 'user', content: 'sınavım var' }, { role: 'assistant', content: 'bol şans' }];
  config.ai.proactive.tickChance = 1;

  const sentToUser = [];
  const discordClient = {
    users: { fetch: async () => ({ displayName: 'Yiğit', createDM: async () => ({ sendTyping: async () => {}, send: async (m) => sentToUser.push(m) }) }) },
  };
  requests.length = 0;
  nextResponse = () => ({ content: [{ type: 'text', text: 'Sınav nasıl geçti bakalım?' }], stop_reason: 'end_turn' });
  await companion.proactiveTick(discordClient, now);

  assert.deepEqual(sentToUser, ['Sınav nasıl geçti bakalım?']);
  assert.equal(requests.length, 1);
  assert.match(requests[0].messages.at(-1).content, /Kullanıcı bir süredir yazmadı/);
  assert.equal(p.history.at(-1).role, 'assistant');
  assert.equal(p.history.length, 3, 'sistem notu geçmişe yazılmamalı');
  assert.equal(p.unanswered, 1);
  assert.equal(p.proactiveDay, companion.today(now));

  await companion.proactiveTick(discordClient, now);
  assert.equal(sentToUser.length, 1, 'aynı gün ikinci mesaj yok');
  nextResponse = () => ({ content: [{ type: 'text', text: 'Tamam' }], stop_reason: 'end_turn' });
});

test('özel mesajlar kapalıysa kendiliğinden mesaj özelliği kapanır', async () => {
  await activate('u9');
  const p = store.user('u9').ai;
  const now = Date.UTC(2026, 9, 16, 10, 0);
  p.proactive = true;
  p.lastUserAt = now - 6 * 3_600_000;
  config.ai.proactive.tickChance = 1;
  const discordClient = { users: { fetch: async () => ({ displayName: 'x', createDM: async () => ({ sendTyping: async () => {}, send: async () => { throw Object.assign(new Error('Cannot send messages to this user'), { code: 50007 }); } }) }) } };
  const origError = console.error;
  console.error = () => {};
  try {
    await companion.proactiveTick(discordClient, now);
  } finally {
    console.error = origError;
  }
  assert.equal(p.proactive, false);
});

test('/sohbet bildirim ve durum kartı', async () => {
  await activate('u10');
  const on = slash('bildirim', 'u10', { durum: 'acik' });
  await sohbet.execute(on.interaction);
  assert.equal(store.user('u10').ai.proactive, true);
  assert.match(text(on.log), /günde en fazla bir kez/);
  const off = slash('bildirim', 'u10', { durum: 'kapali' });
  await sohbet.execute(off.interaction);
  assert.equal(store.user('u10').ai.proactive, false);

  const status = slash('durum', 'u10');
  await sohbet.execute(status.interaction);
  const [, payload] = status.log.at(-1);
  assert.equal(payload.files[0].name, 'sohbet.png');
  assert.match(payload.content, /Kendiliğinden mesaj: kapalı/);
  assert.ok(Buffer.isBuffer(payload.files[0].attachment));
  const info = companion.statusOf(store.user('u10').ai);
  assert.equal(info.stage, 'Yeni tanışma');
  assert.equal(info.days, 1);

  const none = slash('bildirim', 'u-hic', { durum: 'acik' });
  await sohbet.execute(none.interaction);
  assert.match(text(none.log), /Önce/);
});

test('eski profiller yeni alanlarla tamamlanır', () => {
  const old = { enabled: true, name: 'Luna', history: [{ role: 'user', content: 'a' }, { role: 'assistant', content: 'b' }], consentAt: 1000 };
  companion.normalize(old);
  assert.equal(old.closeness, 0);
  assert.equal(old.proactive, false);
  assert.equal(old.firstAt, 1000);
  assert.equal(old.totalMessages, 1);
});

test('sohbet komutu hem sunucuda hem özel mesajda kullanılabilir', () => {
  const json = sohbet.data.toJSON();
  assert.equal(sohbet.dm, true);
  assert.equal(json.name, 'sohbet');
  assert.ok(json.options.some((o) => o.name === 'baslat'));
});

test('sağlayıcı değişince DM ve kendiliğinden mesaj onay bekler; hafıza silinmez', async () => {
  await activate('u-provider');
  const p = store.user('u-provider').ai;
  p.notes = '- Kahveyi sever';
  p.history = [{ role: 'user', content: 'kahve' }, { role: 'assistant', content: 'tamam' }];
  p.proactive = true;
  const now = Date.UTC(2026, 9, 16, 10);
  p.lastUserAt = now - 6 * 3_600_000;
  config.ai.provider = 'openai';
  try {
    requests.length = 0;
    const t = dm('u-provider', 'selam');
    await companion.onDirectMessage(t.message);
    assert.equal(requests.length, 0, 'onaydan önce geçmiş gönderilmez');
    assert.match(t.sent[0].embeds[0].toJSON().description, /OpenAI/);
    assert.equal(t.sent[0].flags, undefined, 'normal DM ephemeral olamaz');
    assert.equal(companion.eligibleForProactive(p, now), false);
    const { interaction } = slash('x', 'u-provider');
    await companion.button(interaction, ['ok']);
    assert.equal(store.user('u-provider').ai, p);
    assert.equal(p.consentProvider, 'openai');
    assert.equal(p.notes, '- Kahveyi sever');
    assert.equal(p.history.length, 2);
    await companion.onDirectMessage(dm('u-provider', 'tekrar selam').message);
    assert.equal(requests.length, 1);
  } finally { config.ai.provider = 'anthropic'; }
});

test('eski onay butonu sağlayıcı değiştiğinde kullanılamaz; /sohbet baslat yeni onay açar', async () => {
  await activate('u-reconsent');
  companion.startPending('u-stale', { name: 'Luna' });
  config.ai.provider = 'openai';
  try {
    const old = slash('x', 'u-stale');
    await companion.button(old.interaction, ['ok']);
    assert.equal(store.user('u-stale').ai, undefined);
    assert.match(text(old.log), /süresi dolmuş/);
    const fresh = slash('baslat', 'u-reconsent');
    await sohbet.execute(fresh.interaction);
    assert.match(text(fresh.log), /OpenAI/);
    assert.equal(store.user('u-reconsent').aiPending.resume, true);
  } finally { config.ai.provider = 'anthropic'; }
});

test.after(() => {
  try {
    store.flush();
    require('node:fs').rmSync(process.env.BOT_DB_FILE, { force: true });
  } catch {}
  setImmediate(() => process.exit(0));
});
