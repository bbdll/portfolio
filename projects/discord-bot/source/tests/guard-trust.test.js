/** Guard güvenli liste: Yönetici yetkili insan rolleri eklenir; bot (managed) rolleri, @everyone ve yetkisiz roller eklenmez. */
const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');
const { Collection, PermissionFlagsBits: P, PermissionsBitField } = require('discord.js');

process.env.BOT_DB_FILE = path.join(os.tmpdir(), `bot-guard-trust-${process.pid}-${Date.now()}.json`);

const store = require('../src/utils/store');
const guard = require('../src/features/guard');

const role = (id, perms, extra = {}) => ({ id, name: id, managed: false, permissions: new PermissionsBitField(perms), ...extra });
const guild = {
  id: 'gt',
  roles: {
    cache: new Collection(
      [
        role('gt', P.Administrator), // @everyone (yanlış ayarlanmış olsa bile eklenmemeli)
        role('admin', P.Administrator),
        role('owner-team', P.Administrator | P.ManageGuild),
        role('mod', P.ManageMessages | P.KickMembers),
        role('music-bot', P.Administrator, { managed: true }),
      ].map((r) => [r.id, r]),
    ),
  },
};

test('trustAdminRoles yalnızca Yönetici yetkili insan rollerini ekler, tekrar çağrılınca çoğaltmaz', () => {
  const added = guard.trustAdminRoles(guild);
  assert.deepEqual(added.map((r) => r.id).sort(), ['admin', 'owner-team']);
  assert.deepEqual(guard.config('gt').whitelistRoles.sort(), ['admin', 'owner-team']);
  assert.equal(guard.trustAdminRoles(guild).length, 0);
  assert.equal(guard.config('gt').whitelistRoles.length, 2);
});

test('güvenli rolü olan üye guard için güvenilir sayılır, olmayan sayılmaz', () => {
  const cfg = guard.config('gt');
  const member = (id, roles) => [id, { id, roles: { cache: new Collection(roles.map((r) => [r, { id: r }])) } }];
  const g = { ...guild, ownerId: 'owner', client: { user: { id: 'bot' } }, members: { cache: new Collection([member('a1', ['admin']), member('m1', ['mod'])]) } };
  assert.equal(guard.isTrusted(g, cfg, 'a1'), true);
  assert.equal(guard.isTrusted(g, cfg, 'm1'), false);
  assert.equal(guard.isTrusted(g, cfg, 'owner'), true);
});

test('untrustedRolesAbove: bot rolünün üstündeki güvenli rol (kurucu) uyarı vermez, güvenli olmayan verir', () => {
  const at = (id, position) => ({ id, name: id, position });
  const roles = new Collection([at('founder', 19), at('botrole', 18), at('random', 17)].map((r) => [r.id, r]));
  const g = { id: 'gt2', roles: { cache: roles }, members: { me: { roles: { highest: roles.get('botrole') } } } };
  guard.config('gt2').whitelistRoles = ['founder'];
  assert.deepEqual(guard.untrustedRolesAbove(g), []);
  guard.config('gt2').whitelistRoles = [];
  assert.deepEqual(guard.untrustedRolesAbove(g).map((r) => r.id), ['founder']);
});

test.after(() => {
  try {
    store.flush();
    require('node:fs').rmSync(process.env.BOT_DB_FILE, { force: true });
  } catch {}
  setImmediate(() => process.exit(0));
});
