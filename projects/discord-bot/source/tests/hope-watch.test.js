const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ChannelType } = require('discord.js');

process.env.BOT_DB_FILE = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'hope-watch-')), 'db.json');
const watcher = require('../src/events/hope-watch');
const store = require('../src/utils/store');

test('Davet takibi doğrulanmış kayboluşta iki hesaba beşer DM gönderir ve davet geri gelince durur', async (t) => {
  const guildId = '100000000000000010';
  const memberB = '100000000000000012';
  const memberA = '100000000000000011';
  const { settings } = store.guild(guildId);
  settings.guardLogChannel = 'public';
  settings.logChannel = 'private';
  const alerts = [];
  const everyone = {};
  const channels = new Map([
    ['public', { type: ChannelType.GuildText, permissionsFor: () => ({ has: () => true }), send: async () => assert.fail('Herkese açık loga gönderdi') }],
    ['private', { id: 'private', type: ChannelType.GuildText, permissionsFor: member => ({ has: () => member !== everyone }), send: async message => alerts.push(message) }],
  ]);
  const guild = { id: guildId, ownerId: 'owner', features: [], channels: { cache: channels }, roles: { everyone }, members: { me: {} } };
  let response = { code: 'hope', guild: { id: 'current-holder' } };
  let closed;
  const dms = [];
  const attempts = [];
  let now = Date.now();
  t.mock.method(Date, 'now', () => now);
  const client = {
    guilds: { cache: new Map([[guildId, guild]]) },
    users: { send: async (id, message) => {
      attempts.push(id);
      if (id === closed) throw Object.assign(new Error('DM kapalı'), { code: 50007 });
      dms.push({ id, message });
    } },
    rest: { get: async route => {
      assert.equal(route, '/invites/hope');
      if (response instanceof Error) throw response;
      return response;
    } },
  };
  let poll;
  t.mock.method(globalThis, 'setInterval', (callback, ms) => {
    assert.equal(ms, 30_000);
    poll = callback;
    return { unref() {} };
  });
  await watcher.execute(client);
  const missing = Object.assign(new Error('Unknown Invite'), { status: 404, code: 10006 });
  response = missing;
  await poll();
  response = Object.assign(new Error('Reset'), { code: 'ECONNRESET' });
  await poll();
  response = missing;
  await poll();
  assert.equal(alerts.length, 0);
  assert.equal(dms.length, 0);
  await poll();
  assert.equal(alerts.length, 1);
  assert.deepEqual(dms.map(m => m.id), [memberB, memberA]);
  assert.deepEqual(alerts[0].allowedMentions, { parse: [], users: ['owner'] });
  const saved = JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds[guildId].hopeWatch;
  assert.equal(saved.alerted, true);
  assert.equal(saved.dm[memberA].attempts, 1);

  store.guild(guildId).hopeWatch = saved;
  await watcher.execute(client);
  await poll();
  now += 5 * 60_000 - 1;
  await poll();
  assert.equal(dms.length, 2);
  now++;
  await poll();
  assert.equal(dms.length, 4);
  for (let n = 0; n < 4; n++) {
    now += 5 * 60_000;
    await poll();
  }
  assert.deepEqual(Object.fromEntries([memberB, memberA].map(id => [id, dms.filter(m => m.id === id).length])), { [memberB]: 5, [memberA]: 5 });
  assert.equal(alerts.length, 1);

  response = { code: 'hope', guild: { id: 'another-holder' } };
  await poll();
  assert.equal(store.guild(guildId).hopeWatch.dm, undefined);
  now += 5 * 60_000;
  await poll();
  assert.equal(dms.length, 10);

  closed = memberB;
  response = missing;
  await poll();
  await poll();
  now += 5 * 60_000;
  await poll();
  assert.equal(alerts.length, 2);
  assert.equal(attempts.filter(id => id === memberB).length, 6);
  assert.equal(dms.filter(m => m.id === memberA).length, 7);
});
