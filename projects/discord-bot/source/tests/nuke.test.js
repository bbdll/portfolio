const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');
const fs = require('node:fs');
const { Collection, GuildChannel, ChannelType } = require('discord.js');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'nuke-test-'));
process.env.BOT_DB_FILE = path.join(dir, 'db.json');
const store = require('../src/utils/store');
const command = require('../src/commands/nuke');
let serial = 0;
function setup(options = {}) {
  const calls = [];
  const id = `guild-${++serial}`;
  const g = store.guild(id);
  Object.assign(g.settings, { logChannel: 'old', nested: { target: 'old' }, otherChannel: 'other' });
  g.reminders = [{ channelId: 'old' }];
  g.missionRounds = { one: { channelId: 'old' } };
  g.history = [{ channelId: 'old', messageId: 'historic' }];
  const replacement = {
    id: `new-${serial}`,
    async setPosition(position) { calls.push(['position', position]); if (options.positionFail) throw Error('position'); },
    async send(payload) { calls.push(['send', payload]); if (options.sendFail) throw Error('send'); },
  };
  let deleted = false;
  const guild = { id, ownerId: 'owner' };
  const member = { id: options.nonFounder ? 'admin' : 'owner', guild, roles: { cache: new Collection() } };
  guild.roles = { cache: new Collection() };
  guild.members = { fetch: async () => member, fetchMe: async () => ({}), me: { id: 'bot' } };
  const channel = {
    id: 'old', guild, type: ChannelType.GuildText, name: 'general', topic: 'topic', parent: { id: 'category' },
    rawPosition: 3, nsfw: true, rateLimitPerUser: 7, defaultAutoArchiveDuration: 1440, defaultThreadRateLimitPerUser: 9,
    deletable: true, permissionsFor: () => ({ has: () => !options.noPermissions }),
    permissionOverwrites: { cache: new Collection([['role', { id: 'role', allow: 0n, deny: 1024n }]]) },
    clone: GuildChannel.prototype.clone,
    async delete() {
      calls.push(['delete']);
      assert.equal(g.settings.logChannel, replacement.id, 'references must persist before deletion');
      if (!options.deleteFail || options.lostResponse) deleted = true;
      if (options.deleteFail) throw Error('delete');
    },
  };
  guild.channels = {
    async fetch() {
      if (options.deleteFail && calls.some(c => c[0] === 'delete') && options.verifyFail) throw Error('network');
      return deleted ? null : channel;
    },
    async create(settings) {
      calls.push(['clone', settings]);
      if (options.cloneWait) await options.cloneWait;
      if (options.cloneFail) throw Error('clone');
      if (options.newMatch) g.matches.x = { channelId: 'old', status: 'lobby' };
      return replacement;
    },
  };
  const i = {
    channelId: channel.id, guildId: id, guild, user: { id: member.id },
    options: { getString: () => options.confirmation ?? 'SİL' },
    deferReply: async () => {},
    editReply: async text => { calls.push(['reply', text]); if (deleted && options.replyFail) throw Error('gone'); },
  };
  return { i, calls, g, channel, replacement };
}

test('nuke preserves channel settings and moves live references without bulk deletion', async () => {
  const { i, calls, g, channel, replacement } = setup();
  await command.execute(i);
  const settings = calls.find(c => c[0] === 'clone')[1];
  for (const key of ['name', 'topic', 'parent', 'nsfw', 'rateLimitPerUser', 'defaultAutoArchiveDuration', 'defaultThreadRateLimitPerUser']) {
    assert.equal(settings[key], channel[key]);
  }
  assert.equal(settings.permissionOverwrites, channel.permissionOverwrites.cache);
  assert.ok(calls.findIndex(c => c[0] === 'position') < calls.findIndex(c => c[0] === 'delete'));
  assert.equal(g.settings.logChannel, replacement.id);
  assert.equal(g.settings.nested.target, replacement.id);
  assert.equal(g.settings.otherChannel, 'other');
  assert.equal(g.reminders[0].channelId, replacement.id);
  assert.equal(g.missionRounds.one.channelId, replacement.id);
  assert.equal(g.history[0].channelId, 'old');
  const persisted = JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE));
  assert.equal(persisted.guilds[i.guildId].settings.logChannel, replacement.id);
  assert.deepEqual(calls.find(c => c[0] === 'send')[1].allowedMentions, { parse: [] });
});

test('nuke requires founder, explicit confirmation, text channel and bot permissions', async () => {
  for (const options of [{ nonFounder: true }, { confirmation: 'hayır' }, { noPermissions: true }, { voice: true }]) {
    const { i, calls, channel } = setup(options);
    if (options.voice) channel.type = ChannelType.GuildVoice;
    await command.execute(i);
    assert.ok(!calls.some(c => c[0] === 'clone' || c[0] === 'delete'));
  }
});

test('active match, giveaway, ticket and poro records prevent channel loss', async () => {
  for (const mutate of [g => { g.matches.x = { channelId: 'old', status: 'playing' }; },
    g => { g.giveaways.x = { channelId: 'old', ended: false }; },
    g => { g.tickets.old = {}; }, g => { g.poro = { channelId: 'old' }; }]) {
    const { i, calls, g } = setup();
    mutate(g);
    await command.execute(i);
    assert.ok(!calls.some(c => c[0] === 'clone'));
  }
});

test('clone/position/new activity errors leave original intact; delete failure restores references', async () => {
  for (const options of [{ cloneFail: true }, { positionFail: true }, { newMatch: true }, { deleteFail: true }]) {
    const { i, calls, g } = setup(options);
    await command.execute(i);
    assert.equal(g.settings.logChannel, 'old');
    assert.ok(!calls.some(c => c[0] === 'send'));
    if (!options.deleteFail) assert.ok(!calls.some(c => c[0] === 'delete'));
  }
});

test('ambiguous deletion keeps replacement; confirmed deletion and notification errors do not undo it', async () => {
  for (const options of [{ deleteFail: true, lostResponse: true }, { deleteFail: true, verifyFail: true }, { sendFail: true, replyFail: true }]) {
    const { i, calls, g, replacement } = setup(options);
    await command.execute(i);
    assert.equal(g.settings.logChannel, replacement.id);
    if (options.verifyFail) assert.match(calls.at(-1)[1], /doğrulanamadı/);
  }
});

test('same-channel concurrency is rejected and lock releases after failure', async () => {
  let release;
  const cloneWait = new Promise(resolve => { release = resolve; });
  const { i, calls } = setup({ cloneWait, cloneFail: true });
  const first = command.execute(i);
  for (let n = 0; n < 20 && !calls.some(c => c[0] === 'clone'); n++) await new Promise(resolve => setImmediate(resolve));
  await command.execute(i);
  assert.match(calls.at(-1)[1], /zaten/);
  release();
  await first;
  await command.execute(i);
  assert.equal(calls.filter(c => c[0] === 'clone').length, 2);
});

test.after(() => { store.flush(); fs.rmSync(dir, { recursive: true, force: true }); });
