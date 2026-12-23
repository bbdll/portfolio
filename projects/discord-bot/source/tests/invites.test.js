const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'invite-test-'));
process.env.BOT_DB_FILE = path.join(dir, 'db.json');
const invites = require('../src/features/invites');
const store = require('../src/utils/store');
const snapshot = (uses) => new Map([['code', { uses, inviterId: 'owner' }]]);
test('attributes only a single unambiguous increment', () => {
  assert.equal(invites.identify(snapshot(1), snapshot(2)), 'owner');
  assert.equal(invites.identify(snapshot(1), snapshot(3)), null);
  assert.equal(invites.identify(null, snapshot(2)), null);
  assert.equal(invites.identify(snapshot(2), new Map()), null);
  const after = snapshot(2); after.set('other', { uses: 1, inviterId: 'other' });
  assert.equal(invites.identify(snapshot(1), after), null);
});
test('rejoins remain unique, leaves update state, unknown and self invites get no credit', () => {
  invites.recordJoin('guild', 'member', 'owner', 100);
  invites.left({ guild: { id: 'guild' }, id: 'member' });
  assert.equal(invites.list('guild', 'owner')[0].active, false);
  invites.recordJoin('guild', 'member', 'owner', 200);
  assert.equal(invites.list('guild', 'owner').length, 1);
  assert.equal(invites.list('guild', 'owner')[0].active, true);
  invites.recordJoin('guild', 'unknown', null);
  invites.recordJoin('guild', 'self', 'self');
  assert.equal(invites.list('guild', 'self').length, 0);
  store.flush();
  assert.equal(JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds.guild.inviteCounter.members.member.inviterId, 'owner');
});
test('join and leave operations execute in order', async () => {
  const order = [];
  await Promise.all([invites.enqueue('queue', async () => { await new Promise((r) => setTimeout(r, 5)); order.push(1); }), invites.enqueue('queue', () => order.push(2))]);
  assert.deepEqual(order, [1, 2]);
});
test('/sil denies missing user or bot permissions without deleting messages', async () => {
  const sil = require('../src/commands/moderation').find((c) => c.data.name === 'sil');
  let deleted = false, replies = 0;
  const i = { memberPermissions: { has: () => false }, channel: { bulkDelete: () => { deleted = true; } }, reply: async () => { replies++; } };
  await sil.execute(i);
  i.memberPermissions.has = () => true;
  i.appPermissions = { has: () => false };
  await sil.execute(i);
  assert.equal(deleted, false);
  assert.equal(replies, 2);
});
