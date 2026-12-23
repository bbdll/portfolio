const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
process.env.BOT_DB_FILE = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'archive-test-')), 'db.json');
const { Collection } = require('discord.js');
const [archive, remove] = require('../src/commands/archive');
const store = require('../src/utils/store');
let serial = 0;
function fixture() {
  const replies = [], deleted = [];
  const file = { contentType: 'video/mp4', size: 100, name: 'clip.mp4', url: 'https://cdn.discordapp.com/clip.mp4' };
  const message = { id: '123', url: 'https://discord.com/channels/1/2/123', attachments: new Collection([['a', file]]) };
  const i = {
    guildId: `g${++serial}`, channelId: '2', user: { id: 'owner' }, member: {}, memberPermissions: { has: () => false },
    guild: { members: { me: {} } }, attachmentSizeLimit: 10 * 1024 * 1024,
    options: { getAttachment: () => file, getString: (name) => name === 'mesaj' ? '123' : '@everyone komik an' },
    channel: { permissionsFor: () => ({ has: () => true }), messages: { fetch: async () => message, delete: async (id) => deleted.push(id) } },
    deferReply: async () => {}, editReply: async (p) => { replies.push(p); return message; }, reply: async (p) => replies.push(p),
  };
  return { i, file, message, replies, deleted };
}
test('upload persists a message reference, random uses fresh URL, no mentions', async () => {
  const { i, file, replies } = fixture();
  await archive.execute(i);
  assert.equal(store.guild(i.guildId).archive[0].id, '123');
  assert.deepEqual(replies[0].allowedMentions, { parse: [] });
  assert.equal(replies[0].files[0].attachment, file.url);
  store.flush();
  assert.equal(JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds[i.guildId].archive.length, 1);
  file.url = 'https://cdn.discordapp.com/fresh.mp4';
  i.options.getAttachment = () => null;
  i.options.getString = () => null;
  await archive.execute(i);
  assert.match(replies.at(-1).content, /fresh\.mp4/);
  assert.deepEqual(replies.at(-1).allowedMentions, { parse: [] });
  i.channelId = 'other';
  await archive.execute(i);
  assert.match(JSON.stringify(replies.at(-1)), /arşivi boş/);
});
test('rejects non-media, oversized files and missing permissions', async () => {
  for (const mutate of [({ file }) => { file.contentType = 'application/pdf'; }, ({ file }) => { file.size = 30 * 1024 * 1024; }, ({ i }) => { i.channel.permissionsFor = () => ({ has: () => false }); }]) {
    const f = fixture(); mutate(f);
    await archive.execute(f.i);
    assert.equal(store.guild(f.i.guildId).archive, undefined);
    assert.equal(f.replies.length, 1);
  }
});
test('deleted messages are pruned; transient failures preserve records', async () => {
  const { i } = fixture();
  await archive.execute(i);
  i.options.getAttachment = () => null; i.options.getString = () => null;
  i.channel.messages.fetch = async () => { throw Object.assign(Error('offline'), { code: 50001 }); };
  await assert.rejects(archive.execute(i));
  assert.equal(store.guild(i.guildId).archive.length, 1);
  i.channel.messages.fetch = async () => { throw Object.assign(Error('deleted'), { code: 10008 }); };
  await archive.execute(i);
  assert.equal(store.guild(i.guildId).archive.length, 0);
});
test('only owner or moderator can remove; failed deletion retains record', async () => {
  const { i, deleted } = fixture();
  await archive.execute(i);
  i.user.id = 'stranger';
  await remove.execute(i);
  assert.equal(deleted.length, 0);
  i.user.id = 'owner';
  i.channel.messages.delete = async () => { throw Error('offline'); };
  await assert.rejects(remove.execute(i));
  assert.equal(store.guild(i.guildId).archive.length, 1);
  i.channel.messages.delete = async (id) => deleted.push(id);
  await remove.execute(i);
  assert.equal(store.guild(i.guildId).archive.length, 0);
  assert.deepEqual(deleted, ['123']);
  await archive.execute(i);
  i.user.id = 'mod'; i.memberPermissions.has = () => true;
  await remove.execute(i);
  assert.equal(store.guild(i.guildId).archive.length, 0);
});
