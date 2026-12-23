const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
process.env.BOT_DB_FILE = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'broadcast-')), 'db.json');
const { Collection } = require('discord.js');
require('../src/utils/helpers').sleep = async () => {};
const broadcast = require('../src/features/broadcast');
const store = require('../src/utils/store');
let serial = 0;
function fixture() {
  const sent = [], replies = [];
  const members = new Collection(['a', 'b', 'c', 'bot'].map((id) => [id, { id, user: { bot: id === 'bot' }, send: async (p) => sent.push({ id, p }) }]));
  const i = { guildId: `g${++serial}`, user: { id: 'a', username: 'owner' }, memberPermissions: { has: () => true },
    guild: { name: 'Priv', members: { fetch: async (id) => id ? members.get(id) : members } },
    options: { getString: () => 'LoL flex 5 lazım @everyone' }, deferReply: async () => {},
    reply: async (p) => replies.push(p), editReply: async (p) => replies.push(p), update: async (p) => replies.push(p),
  };
  return { i, sent, replies, members };
}
const action = (p, index = 0) => p.components[0].toJSON().components[index].custom_id.split(':').slice(1);
test('Önizleme özel, botlar hariç; yetkisiz/başka kullanıcı gönderemez; iptal DM göndermez', async () => {
  const f = fixture(); f.i.memberPermissions.has = () => false;
  await broadcast.preview(f.i); assert.equal(f.sent.length, 0);
  assert.equal(f.replies[0].flags, 64);
  f.i.memberPermissions.has = () => true;
  await broadcast.preview(f.i); const p = f.replies.at(-1);
  assert.match(JSON.stringify(p), /3 kişiye/);
  f.i.user.id = 'b'; await broadcast.button(f.i, action(p)); assert.equal(f.sent.length, 0);
  f.i.user.id = 'a'; await broadcast.button(f.i, action(p, 1));
  await broadcast.button(f.i, action(p)); assert.equal(f.sent.length, 0);
});
test('Kapalı DM atlanır, diğerleri devam eder; çift tıklama tek gönderim; cooldown kalıcı', async () => {
  const f = fixture();
  f.members.get('b').send = async () => { throw Object.assign(Error('closed'), { code: 50007 }); };
  await broadcast.preview(f.i); const a = action(f.replies.at(-1));
  await Promise.all([broadcast.button(f.i, a), broadcast.button(f.i, a)]);
  assert.deepEqual(f.sent.map((x) => x.id), ['a', 'c']);
  for (const { p } of f.sent) { assert.deepEqual(p.allowedMentions, { parse: [] }); assert.equal(p.embeds[0].toJSON().footer.text, 'Gönderen: owner'); }
  const result = JSON.stringify(f.replies.at(-1));
  assert.match(result, /Ulaştı: \*\*2/); assert.match(result, /engelli: \*\*1/); assert.match(result, /Kalan: \*\*0/);
  store.flush(); assert.ok(JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds[f.i.guildId].lastBroadcastAt);
  await broadcast.preview(f.i); assert.match(JSON.stringify(f.replies.at(-1)), /10 dakika/);
});
test('Gönderim sırasında durdurma kalan alıcılara göndermez', async () => {
  const f = fixture(); await broadcast.preview(f.i); const a = action(f.replies.at(-1));
  f.members.get('a').send = async (p) => { f.sent.push({ id: 'a', p }); await broadcast.button(f.i, ['stop', a[1]]); };
  await broadcast.button(f.i, a);
  assert.equal(f.sent.length, 1);
  assert.match(JSON.stringify(f.replies.at(-1)), /durduruldu/);
});
test('Süresi geçmiş önizleme ve ağ hatası; hiçbir DM onaydan önce gitmez', async () => {
  const f = fixture(); await broadcast.preview(f.i); const a = action(f.replies.at(-1));
  assert.equal(f.sent.length, 0);
  const now = Date.now; Date.now = () => now() + 121_000;
  try { await broadcast.button(f.i, a); } finally { Date.now = now; }
  assert.equal(f.sent.length, 0);
  const g = fixture(); g.members.get('b').send = async () => { throw Error('network'); };
  await broadcast.preview(g.i); await broadcast.button(g.i, action(g.replies.at(-1)));
  assert.equal(g.sent.length, 2); assert.match(JSON.stringify(g.replies.at(-1)), /ayrılmış üye: \*\*1/);
});
test('5v5 DM reaches every registered current member, not only queue; excludes unregistered/bots/departed', async () => {
  const f = fixture();
  store.guild(f.i.guildId).lolProfiles = { a: {role:'Top'}, c: {role:'Mid'}, bot:{role:'Fill'}, departed:{role:'ADC'}, b:{riotId:'OnlyProfile#TR1'} };
  await broadcast.preview(f.i, 'registered');const p=f.replies.at(-1);assert.match(JSON.stringify(p),/2 kişiye/);assert.equal(f.sent.length,0);
  await broadcast.button(f.i,action(p));assert.deepEqual(f.sent.map(s=>s.id),['a','c']);
  const empty=fixture();await broadcast.preview(empty.i,'registered');assert.match(JSON.stringify(empty.replies.at(-1)),/üye yok/);assert.equal(empty.replies.at(-1).components,undefined);
});

test('DM kapatma önizlemede ve gönderim anında uygulanır; mesaj kapatma bilgisini içerir', async()=>{
 const dm=require('../src/utils/dm-preferences'),f=fixture();
 dm.setDisabled('b',true);
 await broadcast.preview(f.i);const p=f.replies.at(-1);assert.match(JSON.stringify(p),/2 kişiye/);
 dm.setDisabled('c',true);
 await broadcast.button(f.i,action(p));assert.deepEqual(f.sent.map(x=>x.id),['a']);assert.match(f.sent[0].p.content,/\/dmdisable/);
 assert.match(JSON.stringify(f.replies.at(-1)),/Bildirim kapalı/);
 dm.setDisabled('b',false);dm.setDisabled('c',false);
});
test('DM tercih komutları DM’de çalışır, kalıcıdır ve yeniden açılabilir',async()=>{
 const [off,on]=require('../src/commands/dm-preferences'),dm=require('../src/utils/dm-preferences'),replies=[];
 const i={user:{id:'preferences-user'},reply:async p=>replies.push(p)};
 assert.equal(off.dm,true);assert.equal(off.global,true);await off.execute(i);
 assert.equal(dm.disabled(i.user.id),true);assert.equal(JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).users[i.user.id].dmDisabled,true);
 let sent=0;await assert.rejects(dm.send({id:i.user.id,send:async()=>sent++},{}),e=>e.code==='DM_DISABLED');assert.equal(sent,0);
 await on.execute(i);assert.equal(dm.disabled(i.user.id),false);assert.equal(replies[0].flags,undefined);
});

test('/dmdisable kullanan kayıtlı üyeler 5v5 çağrılarını almaya devam eder', async () => {
 const dm=require('../src/utils/dm-preferences'),f=fixture();
 store.guild(f.i.guildId).lolProfiles={a:{role:'Top'},b:{role:'Mid'}};
 dm.setDisabled('a',true);
 try {
  await broadcast.preview(f.i,'registered');const p=f.replies.at(-1);
  assert.match(JSON.stringify(p),/2 kişiye/);
  dm.setDisabled('b',true);
  await broadcast.button(f.i,action(p));
  assert.deepEqual(f.sent.map(x=>x.id),['a','b']);
  assert.equal(f.sent[0].p.content,undefined);
 } finally { dm.setDisabled('a',false);dm.setDisabled('b',false); }
});
