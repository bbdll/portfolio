const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { Collection, PermissionFlagsBits: P, PermissionsBitField: Bits } = require('discord.js');
process.env.BOT_DB_FILE = path.join(os.tmpdir(), `access-policy-${process.pid}.json`);
const store = require('../src/utils/store');
require('../src/utils/helpers').sleep = async () => {};
const access = require('../src/features/access-policy');
let fixtureSerial = 0;

function fixture() {
  const guild = { id: `guild-${++fixtureSerial}`, ownerId: 'owner', roles: { cache: new Collection() }, members: { cache: new Collection() }, channels: { cache: new Collection() } };
  const role = (id, permissions, position, managed = false) => {
    const r = { id, name: id, guild, managed, position, editable: !managed && position < 10, permissions: new Bits(permissions), comparePositionTo: (other) => r.position - other.position, async setPermissions(bits) { r.permissions = new Bits(bits); } };
    guild.roles.cache.set(id, r);
    return r;
  };
  const everyone = role(guild.id, P.Connect | P.MentionEveryone, 0);
  const admin = role('admin', P.Administrator, 5);
  const founder = role('founder', P.Administrator, 11);
  const botRole = role('bot-role', P.Administrator, 10, true);
  const member = (id, roles = [], bot = false) => {
    const all = [everyone, ...roles];
    const m = { id, guild, user: { id, bot }, roles: { cache: new Collection(all.map(r => [r.id, r])), highest: roles.at(-1) ?? everyone }, permissions: new Bits(all.map(r => r.permissions)), voice: { channelId: 'voice', disconnects: 0, async disconnect() { this.disconnects++; this.channelId = null; } } };
    guild.members.cache.set(id, m);
    return m;
  };
  guild.members.me = member('bot', [botRole], true);
  guild.members.fetch = async id => guild.members.cache.get(id);
  const user = member('user', [admin]);
  const channel = { id: 'voice', guild, isThread: () => false, permissionOverwrites: { cache: new Collection(), edits: [], async edit(id, patch) {
    this.edits.push([id, patch]);
    const o = this.cache.get(id) ?? { id, allow: new Bits(), deny: new Bits() };
    for (const [key, value] of Object.entries(patch)) {
      o.allow.remove(P[key]); o.deny.remove(P[key]);
      if (value === true) o.allow.add(P[key]);
      if (value === false) o.deny.add(P[key]);
    }
    this.cache.set(id, o);
  } } };
  guild.channels.cache.set(channel.id, channel);
  const overwrite = (id, allow = 0n, deny = 0n) => { if (id === 'guild') id = guild.id; channel.permissionOverwrites.cache.set(id, { id, allow: new Bits(allow), deny: new Bits(deny) }); };
  const g = store.guild(guild.id);
  g.settings.accessPolicy = { founderRoleId: founder.id, lockedVoice: true, massMentions: true };
  g.j2cRooms = {};
  g.guard.whitelistRoles = ['admin'];
  return { guild, everyone, admin, founder, botRole, user, member, role, channel, overwrite, g };
}

test('Administrator ve guard beyaz listesi kilitli sese giriş sağlamaz', async () => {
  const { user, channel, overwrite } = fixture();
  overwrite('guild', 0n, P.Connect);
  assert.equal(access.voiceDenied(user, channel), true);
  assert.equal(await access.enforceVoice({ member: user, channel }), true);
  assert.equal(user.voice.disconnects, 1);
});

test('en yüksek rolü botun üstündeki üye kilitli sesten çıkarılmaz', async () => {
  const { guild, channel, member, role, overwrite } = fixture();
  const shared = role('shared', 0n, 12);
  const user = member('above-bot', [shared]);
  overwrite('guild', 0n, P.Connect);

  assert.equal(await access.enforceVoice({ member: user, channel }), false);
  assert.equal(user.voice.disconnects, 0);

  guild.members.me.roles.highest = shared;
  assert.equal(await access.enforceVoice({ member: user, channel }), true);
  assert.equal(user.voice.disconnects, 1);
});

test('yalnız Administrator biti olan üye açık sesten yanlışlıkla atılmaz', () => {
  const { user, channel, everyone } = fixture();
  everyone.permissions = new Bits(0n);
  user.permissions = new Bits(P.Administrator);
  assert.equal(access.voiceDenied(user, channel), false);
});

test('kurucu, sunucu sahibi, oda sahibi ve botlar ses kilidinden muaftır', () => {
  const { channel, member, founder, overwrite, g } = fixture();
  overwrite('guild', 0n, P.Connect);
  g.j2cRooms.voice = { ownerId: 'room-owner' };
  for (const m of [member('founder-user', [founder]), member('owner'), member('room-owner'), member('music-bot', [], true)]) {
    assert.equal(access.voiceDenied(m, channel), false, m.id);
  }
});

test('İzin Ver üye izni kilidi açar; kişisel yasak rol izninden üstündür', () => {
  const { user, channel, overwrite } = fixture();
  overwrite('guild', 0n, P.Connect);
  overwrite('user', P.Connect);
  assert.equal(access.voiceDenied(user, channel), false);
  overwrite('admin', P.Connect);
  overwrite('user', 0n, P.Connect);
  assert.equal(access.voiceDenied(user, channel), true);
});

test('rol Connect izni korunur; sıradan rol yasağı da uygulanır', () => {
  const { user, channel, overwrite } = fixture();
  overwrite('admin', 0n, P.Connect);
  assert.equal(access.voiceDenied(user, channel), true);
  overwrite('guild', 0n, P.Connect);
  overwrite('admin', P.Connect);
  assert.equal(access.voiceDenied(user, channel), false);
});

test('üye başka sese geçtiyse eski olay nedeniyle yeni odasından atılmaz', async () => {
  const { user, channel, overwrite } = fixture();
  overwrite('guild', 0n, P.Connect);
  user.voice.channelId = 'other';
  assert.equal(await access.enforceVoice({ member: user, channel }), false);
  assert.equal(user.voice.disconnects, 0);
});

test('ManageChannels oda panelinin sahibini aşamaz; kurucu kullanabilir', () => {
  const { guild, user, member, founder } = fixture();
  const interaction = { guild, user, member: user, memberPermissions: new Bits(P.Administrator) };
  assert.equal(access.canManageRoom(interaction, { ownerId: 'other' }), false);
  assert.equal(access.canManageRoom(interaction, { ownerId: user.id }), true);
  interaction.user = member('boss', [founder]);
  assert.equal(access.canManageRoom(interaction, { ownerId: 'other' }), true);
});

test('kapalı politika eski davranışı korur', () => {
  const { guild, user, channel, overwrite, g } = fixture();
  g.settings.accessPolicy = {};
  overwrite('guild', 0n, P.Connect);
  assert.equal(access.voiceDenied(user, channel), false);
  assert.equal(access.canManageRoom({ guild, user, memberPermissions: new Bits(P.ManageChannels) }, { ownerId: 'other' }), true);
});

test('alt yönetici tüm normal izinleri korur, Administrator ve toplu etiket kalkar', async () => {
  const { admin, founder, botRole, everyone } = fixture();
  assert.equal(await access.enforceRole(admin), true);
  assert.equal(admin.permissions.bitfield, Bits.All & ~(P.Administrator | P.MentionEveryone));
  assert.equal(await access.enforceRole(admin), false);
  assert.equal(await access.enforceRole(founder), false);
  assert.equal(await access.enforceRole(botRole), false);
  await access.enforceRole(everyone);
  assert.equal(everyone.permissions.bitfield, P.Connect);
});

test('kurucu rolü botun altına indirilirse istisna sona erer', async () => {
  const { member, founder, channel, overwrite } = fixture();
  founder.position = 8; founder.editable = true;
  overwrite('guild', 0n, P.Connect);
  assert.equal(access.voiceDenied(member('former-founder', [founder]), channel), true);
  assert.equal(await access.enforceRole(founder), true);
});

test('kanal rol/üye mention allow temizlenir, diğer izinler ve kurucu korunur', async () => {
  const { channel, overwrite } = fixture();
  overwrite('guild', P.Speak, P.Connect);
  overwrite('admin', P.MentionEveryone | P.Connect);
  overwrite('user', P.MentionEveryone | P.ViewChannel);
  overwrite('founder', P.MentionEveryone);
  assert.equal(await access.enforceChannel(channel), 3);
  const cache = channel.permissionOverwrites.cache;
  assert.equal(cache.get(channel.guild.id).deny.has([P.Connect, P.MentionEveryone], false), true);
  assert.equal(cache.get(channel.guild.id).allow.has(P.Speak, false), true);
  assert.equal(cache.get('admin').allow.bitfield, P.Connect);
  assert.equal(cache.get('user').allow.bitfield, P.ViewChannel);
  assert.equal(cache.get('founder').allow.has(P.MentionEveryone, false), true);
  assert.equal(await access.enforceChannel(channel), 0);
});

test('yeni kanallar da korunur, thread izinleri ebeveynden gelir', async () => {
  const { channel } = fixture();
  assert.equal(await access.enforceChannel(channel), 1);
  channel.isThread = () => true;
  assert.equal(await access.enforceChannel(channel), 0);
});

test('izinler yeniden açılırsa tekrar kapanır; normal tekrar değişiklik yapmaz', async () => {
  const { guild, admin, channel } = fixture();
  const first = await access.enforceGuild(guild);
  assert.equal(first.roles, 2);
  assert.equal(first.overwrites, 1);
  assert.deepEqual(await access.enforceGuild(guild), { roles: 0, overwrites: 0 });
  admin.permissions = new Bits(P.Administrator);
  await channel.permissionOverwrites.edit(guild.id, { MentionEveryone: true });
  assert.deepEqual(await access.enforceGuild(guild), { roles: 1, overwrites: 1 });
});

test('gerçek yetkisiz toplu etiket silinir, kurucu ve düz metin korunur', async () => {
  const { guild, user, member, founder } = fixture();
  const msg = { guild, author: user.user, member: user, mentions: { everyone: true }, deletes: 0, async delete() { this.deletes++; } };
  assert.equal(await access.onMessage(msg), true);
  assert.equal(msg.deletes, 1);
  msg.member = member('boss', [founder]); msg.author = msg.member.user;
  assert.equal(await access.onMessage(msg), false);
  msg.member = user; msg.author = user.user; msg.mentions.everyone = false;
  assert.equal(await access.onMessage(msg), false);
});

let moveSerial = 0n;
function moveEntry(memberId, actor = 'boss', options = {}) {
  return { id: (((BigInt(Date.now()) - 1420070400000n) << 22n) + ++moveSerial).toString(), action_type: 26, user_id: actor, target_id: null, options: { channel_id: 'voice', count: '1', member_id: memberId, unique_count: '1', ...options } };
}

test('kurucunun hedef üyesi belli taşıması sadece o üyeyi korur ve tek kullanımlıktır', async () => {
  const { guild, founder, member, user, channel } = fixture();
  member('boss', [founder]);
  const now = Date.now();
  access.recordMoves(guild, [moveEntry('user')]);
  assert.equal(await access.consumeFounderMove(member('other'), channel, now), false);
  assert.equal(await access.consumeFounderMove(user, { id: 'elsewhere' }, now), false);
  assert.equal(await access.consumeFounderMove(user, channel, now), true);
  assert.equal(await access.consumeFounderMove(user, channel, now), false);
});

test('normal yönetici taşıması ve hedefi belirsiz toplu taşıma kilidi aşamaz', async () => {
  const { guild, founder, member, user, channel } = fixture();
  member('boss', [founder]);
  access.recordMoves(guild, [moveEntry('user', 'user')]);
  assert.equal(await access.consumeFounderMove(user, channel, Date.now()), false);
  access.recordMoves(guild, [moveEntry(undefined, 'boss', { unique_count: '2', count: '2' })]);
  assert.equal(await access.consumeFounderMove(user, channel, Date.now()), false);
});

test('açılışta eski kayıt izin vermez, artan birleşik taşıma sayısı yeni taşıma sayılır', async () => {
  const { guild, founder, member, user, channel } = fixture();
  member('boss', [founder]);
  const entry = moveEntry('user');
  entry.id = ((BigInt(Date.now() - 60000) - 1420070400000n) << 22n).toString();
  access.recordMoves(guild, [entry], { baseline: true });
  assert.equal(await access.consumeFounderMove(user, channel, Date.now()), false);
  entry.options.count = '2';
  access.recordMoves(guild, [entry]);
  assert.equal(await access.consumeFounderMove(user, channel, Date.now()), true);
  access.recordMoves(guild, [entry]);
  assert.equal(await access.consumeFounderMove(user, channel, Date.now()), false);
});

test('geçmişteki taşıma kaydı yeni bir oda girişini yetkilendirmez', async () => {
  const { guild, founder, member, user, channel } = fixture();
  member('boss', [founder]);
  const now = Date.now();
  access.recordMoves(guild, [moveEntry('user')]);
  assert.equal(await access.consumeFounderMove(user, channel, now + 2000), false);
});

test('ses olayından sonra gelen kurucu taşıması kullanıcıyı düşürmez; tekrar giriş çıkarılır', async () => {
  const { guild, founder, member, user, channel, overwrite, g } = fixture();
  member('boss', [founder]); overwrite('guild', 0n, P.Connect);
  g.settings.accessPolicy.founderMoves = true;
  const entry = moveEntry('user');
  guild.client = { rest: { get: async () => ({ audit_log_entries: [entry] }) } };
  const state = { guild, member: user, channel };
  assert.equal(await access.enforceVoice(state, { channelId: 'other-voice' }), false);
  assert.equal(user.voice.disconnects, 0);
  assert.equal(await access.enforceVoice(state, { channelId: 'other-voice' }), true);
  assert.equal(user.voice.disconnects, 1);
});

test('kurucu hareketi beklenirken başka kanala geçen üye yanlış odadan çıkarılmaz', async () => {
  const { guild, user, channel, overwrite, g } = fixture();
  overwrite('guild', 0n, P.Connect); g.settings.accessPolicy.founderMoves = true;
  guild.client = { rest: { get: async () => { user.voice.channelId = 'safe'; return { audit_log_entries: [] }; } } };
  assert.equal(await access.enforceVoice({ guild, member: user, channel }, { channelId: 'old' }), false);
  assert.equal(user.voice.disconnects, 0);
});

test('dmall, benzer toplu komutlar ve eski buton/modal yolları kurucuya sınırlanır', async () => {
  const { guild, user, member, founder, g } = fixture();
  g.settings.accessPolicy.founderCommands = true;
  const i = { guildId: guild.id, guild, user, member: user, commandName: 'dmall' };
  assert.equal(access.requiresFounder(i), true);
  assert.equal(access.founderAllowed(i), false);
  for (const commandName of ['5v5dm', 'duyuru', 'embed', 'kurulum', 'ayarlar', 'ekonomi', 'cekilis']) assert.equal(access.requiresFounder({ commandName }), true);
  for (const commandName of ['register', 'unregister', 'profil', 'dmdisable', 'ban']) assert.equal(access.requiresFounder({ commandName }), false);
  for (const customId of ['b:send:old', 'b:stop:old', 'u:embed:channel']) assert.equal(access.requiresFounder({ customId }), true);
  assert.equal(access.requiresFounder({ customId: 'g:join' }), false);
  i.user = member('boss', [founder]);
  assert.equal(access.founderAllowed(i), true);
  i.user.roles.cache.delete(founder.id);
  assert.equal(access.founderAllowed(i), false);
});

test('etkileşim yönlendiricisi yetkisiz komutu çalıştırmadan reddeder', async () => {
  const { guild, user, member, founder, g } = fixture();
  g.settings.accessPolicy.founderCommands = true;
  let calls = 0;
  const replies = [];
  const client = { commands: new Collection([['dmall', { execute: async () => calls++ }]]) };
  const i = { guild, guildId: guild.id, user, member: user, commandName: 'dmall', inGuild: () => true, isAutocomplete: () => false, isChatInputCommand: () => true, reply: async p => replies.push(p) };
  const event = require('../src/events/interactionCreate');
  await event.execute(client, i);
  assert.equal(calls, 0);
  assert.equal(replies[0].flags, 64);
  i.user = member('boss', [founder]);
  await event.execute(client, i);
  assert.equal(calls, 1);
});

test('toplu DM önizlemesi ve önceden hazırlanmış buton doğrudan çağrılsa da kurucu ister', async () => {
  const { guild, user, g } = fixture();
  g.settings.accessPolicy.founderCommands = true;
  const replies = [];
  const i = { guild, guildId: guild.id, user, member: user, memberPermissions: new Bits(P.Administrator), reply: async p => replies.push(p) };
  const broadcast = require('../src/features/broadcast');
  await broadcast.preview(i);
  await broadcast.button(i, ['send', 'old']);
  assert.equal(replies.length, 2);
  assert.match(replies[0].embeds[0].toJSON().description, /kurucu/);
});

test('kurucu komutları Discord görünürlüğünde de Administrator ister', () => {
  const commands = require('../src/handler').loadCommands(new Collection());
  for (const name of access.FOUNDER_COMMANDS) assert.equal(commands.get(name).data.toJSON().default_member_permissions, String(P.Administrator), name);
  assert.equal(commands.get('register').data.toJSON().default_member_permissions, undefined);
});

test.after(() => { store.flush(); fs.rmSync(process.env.BOT_DB_FILE, { force: true }); });
