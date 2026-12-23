const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
process.env.BOT_DB_FILE = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'missions-')), 'db.json');
const { Collection } = require('discord.js');
const missions = require('../src/features/missions');
const commands = require('../src/commands/missions');
const store = require('../src/utils/store');
let serial = 0;
function fixture(count = 3) {
  const replies = [], dms = [];
  const members = new Collection(Array.from({ length: count }, (_, n) => [`u${n}`, { id: `u${n}`, user: { bot: false }, send: async (p) => dms.push(p) }]));
  const voice = { id: 'voice', members };
  for (const m of members.values()) m.voice = { channel: voice };
  const i = { guildId: `g${++serial}`, channelId: 'text', user: { id: 'u0' }, memberPermissions: { has: () => false },
    guild: { members: { me: {}, fetch: async (id) => members.get(id) } },
    channel: { permissionsFor: () => ({ has: () => true }) },
    options: { getInteger: () => null, getSubcommand: () => 'durum' },
    client: { users: { fetch: async (id) => members.get(id) } },
    deferReply: async () => {}, deferUpdate: async () => {},
    reply: async (p) => replies.push(p), update: async (p) => replies.push(p), editReply: async (p) => replies.push(p),
  };
  return { i, voice, members, replies, dms, round: () => store.guild(i.guildId).missionRounds?.voice };
}
const args = (payload, index = 0) => payload.components[0].toJSON().components[index].custom_id.split(':').slice(1);
test('Tur dağıtımı: herkes farklı görev alır, kendini hedeflemez, sırlar ortak mesaja çıkmaz', async () => {
  const f = fixture(20);
  await missions.start(f.i);
  const r = f.round(), players = Object.entries(r.players);
  assert.equal(players.length, 20);
  assert.equal(new Set(players.map(([, p]) => p.task)).size, 20);
  assert.equal(new Set(players.map(([, p]) => p.targetId)).size, 20);
  for (const [id, p] of players) { assert.notEqual(id, p.targetId); assert.ok(r.players[p.targetId]); }
  assert.equal(f.dms.length, 20);
  const publicText = JSON.stringify(f.replies);
  for (const [, p] of players) assert.ok(!publicText.includes(p.task));
  for (const c of commands) c.data.toJSON();
  for (const payload of f.dms) { payload.embeds.forEach((e) => e.toJSON()); payload.components.forEach((c) => c.toJSON()); }
  store.flush();
  assert.equal(JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds[f.i.guildId].missionRounds.voice.id, r.id);
});
test('Seste olma şartı, botların dışlanması, eşzamanlı ve çakışan turlar', async () => {
  const f = fixture();
  f.members.get('u0').voice.channel = null;
  await missions.start(f.i); assert.equal(f.round(), undefined);
  f.members.get('u0').voice.channel = f.voice;
  f.members.get('u2').user.bot = true;
  await Promise.all([missions.start(f.i), missions.start(f.i)]);
  assert.equal(f.dms.length, 2);
  const first = f.round();
  f.members.get('u0').voice.channel = { ...f.voice, id: 'another' };
  await missions.start(f.i);
  assert.equal(f.round(), first);
  assert.equal(store.guild(f.i.guildId).missionRounds.another, undefined);
});
test('DM kapalıyken görev özel yanıtla alınır; pas geçme görev sahibine özeldir', async () => {
  const f = fixture();
  f.members.get('u0').send = async () => { throw Error('DM closed'); };
  await missions.start(f.i);
  await missions.command(f.i);
  const p = f.replies.at(-1);
  assert.equal(p.flags, 64);
  assert.ok(JSON.stringify(p).includes(f.round().players.u0.task));
  f.i.user.id = 'stranger'; await missions.button(f.i, args(p, 1));
  assert.equal(f.round().players.u0.status, 'active');
  f.i.user.id = 'u0'; await missions.button(f.i, args(p, 1));
  assert.equal(f.round().players.u0.status, 'skipped');
});
test('Onay: yalnız hedef, tek sefer puan, eski/yanlış sunucu butonu geçersiz', async () => {
  const f = fixture(); await missions.start(f.i);
  const r = f.round(), p = r.players.u0;
  const claim = args(missions.card(r, 'u0'));
  await Promise.all([missions.button(f.i, claim), missions.button(f.i, claim)]);
  assert.equal(p.status, 'pending');
  const approval = args(missions.approval(r, 'u0'));
  await missions.button(f.i, approval); assert.equal(p.status, 'pending');
  f.i.user.id = p.targetId;
  const guildId = f.i.guildId; f.i.guildId = 'elsewhere';
  await missions.button(f.i, approval); assert.equal(p.status, 'pending');
  f.i.guildId = guildId;
  await missions.button(f.i, approval); assert.equal(p.status, 'done');
  approval[0] = 'no'; await missions.button(f.i, approval); assert.equal(p.status, 'done');
});
test('DM onayı başarısızsa /görev onaylar üzerinden reddedilebilir', async () => {
  const f = fixture(); await missions.start(f.i);
  const r = f.round(), p = r.players.u0;
  f.i.client.users.fetch = async () => { throw Error('offline'); };
  await missions.button(f.i, args(missions.card(r, 'u0')));
  f.i.user.id = p.targetId; f.i.options.getSubcommand = () => 'onaylar';
  await missions.command(f.i);
  const payload = f.replies.at(-1); assert.equal(payload.flags, 64);
  // Guild ID'siz DM etkileşimleri de aynı doğrulamadan geçer.
  f.i.guildId = null;
  await missions.button(f.i, args(payload, 1)); assert.equal(p.status, 'failed');
});
test('Tur sonu yetki/kanal kontrolü, süre dolması ve yeniden başlatma', async () => {
  const f = fixture(20); await missions.start(f.i);
  const r = f.round(); f.i.options.getSubcommand = () => 'bitir';
  f.i.user.id = 'u1'; await missions.command(f.i); assert.equal(r.ended, undefined);
  f.i.user.id = 'u0';
  f.i.channelId = 'text'; r.endsAt = Date.now() - 1;
  await missions.button(f.i, ['claim', r.guildId, r.id, 'u0']); assert.equal(r.players.u0.status, 'active');
  await missions.command(f.i); assert.equal(r.ended, true);
  const embeds = f.replies.at(-1).embeds.map((e) => e.toJSON());
  assert.ok(embeds.reduce((sum, e) => sum + e.description.length + e.title.length, 0) <= 6000);
  await missions.start(f.i); assert.equal(f.round().id, r.id); // cooldown
  r.createdAt = Date.now() - 61_000;
  await missions.start(f.i); assert.notEqual(f.round().id, r.id);
  await missions.button(f.i, ['claim', r.guildId, r.id, 'u0']);
  assert.equal(f.round().players.u0.status, 'active');
});

test('Görev logu bütün dağıtımı içerir, DM işlemlerinde güncellenir ve aynı turu çoğaltmaz', async () => {
 const log = require('../src/features/mission-log'), f = fixture(20), sent = [], edits = [];
 store.guild(f.i.guildId).settings.missionLogChannel = 'private-log';
 const channel = {guildId:f.i.guildId,send:async p=>{sent.push(p);return{id:'log1'};},messages:{edit:async(id,p)=>edits.push({id,p})}};
 f.i.client.channels={fetch:async()=>channel};
 await missions.start(f.i);assert.equal(sent.length,1);assert.equal(f.round().logMessageId,'log1');
 const encoded=sent[0].embeds.map(e=>e.toJSON());assert.ok(encoded.reduce((n,e)=>n+e.title.length+e.description.length,0)<=6000);
 for(const [id,p] of Object.entries(f.round().players)){assert.ok(JSON.stringify(encoded).includes(p.task));assert.ok(JSON.stringify(encoded).includes(id));}
 assert.deepEqual(sent[0].allowedMentions,{parse:[]});
 await missions.button(f.i,args(missions.card(f.round(),'u0'),1));assert.match(JSON.stringify(edits.at(-1)),/Pas geçti/);
 await Promise.all([log.sync(f.i.client,f.round()),log.sync(f.i.client,f.round())]);assert.equal(sent.length,1);
 channel.messages.edit=async()=>{throw Object.assign(Error('gone'),{code:10008});};await log.sync(f.i.client,f.round());assert.equal(sent.length,2);
});
test('Görev log kanalı herkese kapalı, sunucu sahibi ve bot için açıktır', async () => {
 const log=require('../src/features/mission-log');let created;
 const guild={id:'private',ownerId:'owner',client:{user:{id:'bot'}},channels:{create:async p=>{created=p;return{id:'new-log'};}}};
 await log.install(guild);const {PermissionFlagsBits:P}=require('discord.js');
 assert.ok(created.permissionOverwrites.find(x=>x.id==='private').deny.includes(P.ViewChannel));
 assert.ok(created.permissionOverwrites.find(x=>x.id==='owner').allow.includes(P.ViewChannel));
 assert.equal(store.guild('private').settings.missionLogChannel,'new-log');
});

test('Görev havuzu benzersizdir ve yeni tur önceki turun görevlerini tekrarlamaz', async () => {
 const rules=require('../src/features/mission-rules');assert.equal(missions.TASKS.length,322);
 assert.equal(new Set(missions.TASKS.map(rules.key)).size,322);
 const f=fixture(20);await missions.start(f.i);const first=f.round();const old=new Set(Object.values(first.players).map(p=>p.task));
 first.ended=true;first.createdAt=Date.now()-61000;await missions.start(f.i);
 for(const p of Object.values(f.round().players))assert.ok(!old.has(p.task));
});
test('İfşa hakları tur başına iki; geçersiz ve yinelenen tahmin hak tüketmez', async () => {
 const rules=require('../src/features/mission-rules'),f=fixture();await missions.start(f.i);const r=f.round();
 assert.ok(rules.accuse(r,'u0','u0','Görevini kendim biliyorum').error);assert.equal(r.players.u0.guesses,0);
 const a=rules.accuse(r,'u0','u1','Bana bir şarkı söyletmeye çalışıyor.').accusation;assert.ok(a);
 assert.ok(rules.accuse(r,'u0','u1','Bana başka bir şarkı söyletmeye çalışıyor.').error);assert.equal(r.players.u0.guesses,1);
 assert.equal(rules.resolve(r,a.id,false),null);
 assert.ok(rules.accuse(r,'u0','u2','Bana oyun karakteri seçtirmeye çalışıyor.').accusation);
 assert.ok(rules.accuse(r,'u0','u1','Bana eski bir anımı anlattıracak.').error);assert.equal(r.players.u0.guesses,2);
 rules.change(r,'u0');assert.equal(r.players.u0.guesses,2);store.flush();
 assert.equal(JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds[f.i.guildId].missionRounds.voice.players.u0.guesses,2);
});
test('Görev değişimi benzersizliği korur, eski görev butonunu ve onayını geçersizleştirir', async () => {
 const rules=require('../src/features/mission-rules'),f=fixture();await missions.start(f.i);const r=f.round(),oldButton=args(missions.card(r,'u0'));
 assert.match(rules.change(r,'u0',r.players.u1.task),/zaten/);assert.equal(r.players.u0.version,0);
 await missions.button(f.i,oldButton);const approvalArgs=args(missions.approval(r,'u0'));
 assert.equal(rules.change(r,'u0'),null);assert.equal(r.players.u0.status,'active');
 await missions.button(f.i,oldButton);assert.equal(r.players.u0.status,'active');
 f.i.user.id=r.players.u0.targetId;await missions.button(f.i,approvalArgs);assert.equal(r.players.u0.status,'active');
});
test('İfşa kararı yetkiliye özeldir, doğru tahmin görevi kapatır ve tekrar puan verilemez', async () => {
 const rules=require('../src/features/mission-rules'),log=require('../src/features/mission-log'),f=fixture();await missions.start(f.i);const r=f.round();
 const a=rules.accuse(r,'u1','u0','Bana bir anı anlattırmaya çalışıyor.').accusation,review=args(log.accusationCard(r,a));
 await missions.button(f.i,review);assert.equal(a.status,'pending');assert.equal(r.players.u0.status,'active');
 f.i.guild.ownerId='u0';await missions.button(f.i,review);assert.equal(a.status,'correct');assert.equal(r.players.u0.status,'exposed');
 await missions.button(f.i,review);assert.equal(a.status,'correct');
 await missions.button(f.i,['claim',r.guildId,r.id,'u0','v0']);assert.equal(r.players.u0.status,'exposed');
});
test('Eski tahmin yeni görevi ifşa edemez; yönetici komutları diğer oyunculara görev sızdırmaz', async () => {
 const rules=require('../src/features/mission-rules'),f=fixture();await missions.start(f.i);const r=f.round();
 const a=rules.accuse(r,'u0','u1','Bana şarkı söyletmeye çalışıyor.').accusation;rules.change(r,'u1');assert.match(rules.resolve(r,a.id,true),/değişmiş/);assert.equal(r.players.u1.status,'active');
 f.i.options.getSubcommand=()=> 'liste';f.replies.length=0;await missions.command(f.i);assert.ok(!JSON.stringify(f.replies).includes(r.players.u1.task));
 f.i.guild.ownerId='u0';await missions.command(f.i);assert.ok(JSON.stringify(f.replies.at(-1)).includes(r.players.u1.task));assert.equal(f.replies.at(-1).flags,64);
 f.i.options.getSubcommand=()=> 'ayarla';f.i.options.getUser=()=>({id:'u1'});f.i.options.getString=()=>null;
 const before=r.players.u1.task;await missions.command(f.i);assert.notEqual(r.players.u1.task,before);
 f.i.options.getSubcommand=()=> 'islem';f.i.options.getString=()=> 'ifsa';await missions.command(f.i);assert.equal(r.players.u1.status,'exposed');
});

test('memberA receives mission summaries and events by DM; old log channel is unused', async () => {
 const log = require('../src/features/mission-log');
 const guildId = '100000000000000010', sent = [], edits = [], recipients = [];
 const channel = {id:'dm-log',send:async p=>{sent.push(p);return{id:'dm-summary'};},messages:{edit:async(id,p)=>edits.push({id,p})}};
 const client = {users:{fetch:async id=>{recipients.push(id);return{createDM:async()=>channel};}},channels:{fetch:async()=>{throw Error('Must not access old log channel');}}};
 store.guild(guildId).settings.missionLogChannel='old-log';
 const r={id:'dm-test',guildId,hostId:'host',voiceId:'voice',createdAt:Date.now(),endsAt:Date.now()+60000,players:{u:{targetId:'v',task:'Test task',status:'active'}},logMessageId:'old-summary',logChannelId:'old-log'};
 await log.sync(client,r);await log.sync(client,r);
 await log.event(client,r,'Task changed');await log.report(client,r,{id:'a',accuserId:'u',targetId:'v',guess:'Guess',task:'Test task',status:'pending',at:Date.now()});
 assert.equal(sent.length,3);assert.equal(edits.length,1);assert.equal(r.logChannelId,'dm-log');
 assert.ok(recipients.every(id=>id==='100000000000000011'));
});

test('only memberA can resolve mission exposure requests from DM in the configured guild', async () => {
 const log=require('../src/features/mission-log'),rules=require('../src/features/mission-rules');
 const guildId='100000000000000010';
 const r={id:'dm-auth',guildId,createdAt:Date.now(),endsAt:Date.now()+60000,players:{a:{targetId:'b',task:'Task a',status:'active'},b:{targetId:'a',task:'Task b',status:'active'}}};
 store.guild(guildId).missionRounds={voice:r};
 const a=rules.accuse(r,'a','b','A valid task guess').accusation, replies=[];
 const channel={id:'dm-auth-channel',send:async()=>({id:'dm-summary'}),messages:{edit:async()=>{}}};
 const i={user:{id:'stranger'},guildId:null,guild:null,reply:async p=>replies.push(p),update:async()=>{},client:{users:{fetch:async()=>({createDM:async()=>channel})}}};
 const buttonArgs=args(log.accusationCard(r,a));
 await missions.button(i,buttonArgs);assert.equal(a.status,'pending');assert.equal(replies.length,1);
 i.user.id='100000000000000011';await missions.button(i,buttonArgs);assert.equal(a.status,'correct');assert.equal(r.players.b.status,'exposed');
 assert.equal(log.recipient('other-guild'),null);
});


test('bitir works from another channel for the host and owner, without exposing tasks publicly', async () => {
 for (const owner of [false,true]) {
  const f=fixture();await missions.start(f.i);const r=f.round();
  f.i.channelId='other';f.i.options.getSubcommand=()=> 'bitir';
  if(owner){f.i.user.id='owner';f.i.guild.ownerId='owner';}
  await missions.command(f.i);assert.equal(r.ended,true);assert.equal(f.replies.at(-1).flags,64);
 }
});
test('bitir requires an unambiguous round and uses the current voice channel', async () => {
 const f=fixture();await missions.start(f.i);const first=f.round();
 const second={...first,id:'second',voiceId:'voice2',players:{...first.players}};
 store.guild(f.i.guildId).missionRounds.voice2=second;
 f.i.options.getSubcommand=()=> 'bitir';
 await missions.command(f.i);assert.ok(!first.ended);assert.ok(!second.ended);
 f.i.member={voice:{channelId:'voice2'}};
 await missions.command(f.i);assert.equal(second.ended,true);assert.ok(!first.ended);
});
